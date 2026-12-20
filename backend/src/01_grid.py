"""
Этап 2, шаг 1: сетка H3 по городу, привязка к районам, фильтр пригодности.

Запуск из папки проекта (где лежит data/):
    pip install h3 shapely pandas numpy
    python3 src/01_grid.py              # разрешение H3 по умолчанию: 9
    python3 src/01_grid.py --res 8      # крупнее ячейки (быстрее, грубее)

Вход:   data/districts.geojson, data/landuse.geojson, data/buildings.csv
Выход:  data/processed/cells.csv       - таблица ячеек
        data/processed/cells.geojson   - те же ячейки полигонами (для карты и проверки)
        config/districts.csv           - справочник районов (создаётся, если его нет)

Колонки cells.csv:
  cell_id, lat, lon, district_id, district_name, n_buildings, n_residential,
  share_residential, share_commercial, share_industrial, share_green, share_water,
  suitable (1/0), reason (почему не пригодна)

© OpenStreetMap contributors (ODbL)
"""
import argparse
import json
import os

import h3
import numpy as np
import pandas as pd
import shapely
from shapely import STRtree
from shapely.geometry import Polygon, shape
from shapely.ops import unary_union
from shapely.prepared import prep

DATA = "data"
PROC = "data/processed"
CONFIG = "config"

# ---- пороги пригодности ячейки (правятся здесь или потом уйдут в assumptions.yaml)
MIN_BUILDINGS = 5          # меньше зданий - считаем ячейку пустой
MAX_GREEN_WATER = 0.5      # больше половины парк/вода - не подходит
MAX_INDUSTRIAL = 0.5       # больше половины промзона - не подходит

LANDUSE_CLASSES = {
    "residential": lambda t: t.get("landuse") == "residential",
    "commercial":  lambda t: t.get("landuse") in ("commercial", "retail"),
    "industrial":  lambda t: t.get("landuse") == "industrial",
    "green":       lambda t: t.get("leisure") == "park",
    "water":       lambda t: t.get("natural") == "water",
}
RESIDENTIAL_BUILDINGS = {"residential", "apartments", "house", "detached", "dormitory",
                         "terrace", "semidetached_house", "bungalow"}


def feature_name(f):
    p = f["properties"]
    t = p.get("tags", p)
    return t.get("name:ru") or t.get("name") or str(p.get("id"))


def feature_osm_id(f):
    return f["properties"].get("id")


def load_districts():
    gj = json.load(open(f"{DATA}/districts.geojson", encoding="utf-8"))
    items = []
    for f in gj["features"]:
        geom = shape(f["geometry"])
        if not geom.is_valid:
            geom = geom.buffer(0)
        if geom.geom_type in ("Polygon", "MultiPolygon"):
            items.append((feature_osm_id(f), feature_name(f), geom))
    items.sort(key=lambda x: x[1])
    return items


def ensure_district_reference(districts):
    """Справочник районов: единый ID для всей команды. Создаётся один раз."""
    path = f"{CONFIG}/districts.csv"
    if os.path.exists(path):
        ref = pd.read_csv(path, dtype={"osm_id": "Int64"})
        print(f"Справочник районов уже есть: {path}")
        return ref
    os.makedirs(CONFIG, exist_ok=True)
    ref = pd.DataFrame({
        "district_id": [f"D{i + 1:02d}" for i in range(len(districts))],
        "name_ru": [n for _, n, _ in districts],
        "name_lat": "",   # заполните вручную/вместе с сокомандником
        "osm_id": [i for i, _, _ in districts],
    })
    ref.to_csv(path, index=False, encoding="utf-8-sig")
    print(f"Создан справочник районов: {path} (допишите name_lat и сверьте с сокомандником)")
    return ref


def cell_polygon(cell):
    # h3 отдаёт (lat, lng), shapely ждёт (x=lon, y=lat)
    return Polygon([(lng, lat) for lat, lng in h3.cell_to_boundary(cell)])


def fill_cells(districts, res):
    """Ячейки H3, которые пересекают город (а не только те, чей центр внутри).
    Так не теряются здания на краях районов."""
    core = set()
    for _, _, geom in districts:
        parts = geom.geoms if geom.geom_type == "MultiPolygon" else [geom]
        for part in parts:
            core |= set(h3.geo_to_cells(part, res))
    candidates = set(core)
    for c in core:
        candidates.update(h3.grid_disk(c, 1))
    city = prep(unary_union([g for _, _, g in districts]))
    return sorted(c for c in candidates if city.intersects(cell_polygon(c)))


def assign_districts(cells, districts, ref):
    """Район ячейки = район, в который попадает её центр."""
    polys = [g for _, _, g in districts]
    tree = STRtree(polys)
    centers = [h3.cell_to_latlng(c) for c in cells]
    lats = np.array([c[0] for c in centers])
    lons = np.array([c[1] for c in centers])
    pts = shapely.points(lons, lats)
    district_idx = np.full(len(cells), -1)
    pt_idx, poly_idx = tree.query(pts, predicate="within")
    district_idx[pt_idx] = poly_idx   # при пересечении районов берётся последний
    # краевые ячейки: центр вне районов -> ближайший район
    missing = np.where(district_idx < 0)[0]
    if len(missing):
        district_idx[missing] = tree.nearest(pts[missing])
    id_by_osm = dict(zip(ref["osm_id"], ref["district_id"]))
    d_id, d_name = [], []
    for k in district_idx:
        if k < 0:
            d_id.append(None)
            d_name.append(None)
        else:
            osm_id, name, _ = districts[k]
            d_id.append(id_by_osm.get(osm_id))
            d_name.append(name)
    return lats, lons, d_id, d_name


def landuse_shares(cell_polys):
    """Доля площади ячейки под каждым классом землепользования."""
    path = f"{DATA}/landuse.geojson"
    shares = {k: np.zeros(len(cell_polys)) for k in LANDUSE_CLASSES}
    if not os.path.exists(path):
        print("landuse.geojson не найден: доли землепользования будут нулевыми")
        return shares
    gj = json.load(open(path, encoding="utf-8"))
    by_class = {k: [] for k in LANDUSE_CLASSES}
    for f in gj["features"]:
        if f["geometry"]["type"] not in ("Polygon", "MultiPolygon"):
            continue
        p = f["properties"]
        t = p.get("tags", p)
        geom = shape(f["geometry"])
        if not geom.is_valid:
            geom = geom.buffer(0)
        for k, test in LANDUSE_CLASSES.items():
            if test(t):
                by_class[k].append(geom)
    for k, geoms in by_class.items():
        if not geoms:
            continue
        union = unary_union(geoms)
        tree = STRtree([union])
        for i, cp in enumerate(cell_polys):
            if tree.query(cp, predicate="intersects").size:
                shares[k][i] = union.intersection(cp).area / cp.area
    return shares


def building_counts(cells_set, res):
    path = f"{DATA}/buildings.csv"
    if not os.path.exists(path):
        print("buildings.csv не найден: счётчики зданий будут нулевыми")
        return {}, {}, 0
    b = pd.read_csv(path, usecols=["lat", "lon", "building"]).dropna(subset=["lat", "lon"])
    ids = [h3.latlng_to_cell(la, lo, res) for la, lo in zip(b["lat"], b["lon"])]
    b["cell_id"] = ids
    total = b.groupby("cell_id").size().to_dict()
    resid = b[b["building"].isin(RESIDENTIAL_BUILDINGS)].groupby("cell_id").size().to_dict()
    return total, resid, len(b)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--res", type=int, default=9, help="разрешение H3 (9 ~ шаг сетки 350 м)")
    args = ap.parse_args()
    res = args.res
    os.makedirs(PROC, exist_ok=True)

    districts = load_districts()
    print(f"Районов в границах: {len(districts)}")
    ref = ensure_district_reference(districts)

    cells = fill_cells(districts, res)
    print(f"Ячеек H3 (res {res}): {len(cells)}")
    lats, lons, d_id, d_name = assign_districts(cells, districts, ref)

    polys = [cell_polygon(c) for c in cells]
    shares = landuse_shares(polys)
    total_b, resid_b, n_all = building_counts(set(cells), res)

    df = pd.DataFrame({"cell_id": cells, "lat": lats, "lon": lons,
                       "district_id": d_id, "district_name": d_name})
    df["n_buildings"] = df["cell_id"].map(total_b).fillna(0).astype(int)
    df["n_residential"] = df["cell_id"].map(resid_b).fillna(0).astype(int)
    for k in LANDUSE_CLASSES:
        df[f"share_{k}"] = shares[k].round(3)
    df["share_green_water"] = (df["share_green"] + df["share_water"]).clip(upper=1)

    # фильтр пригодности (этап 2, шаг 4)
    reason = np.full(len(df), "", dtype=object)
    reason[df["n_buildings"] < MIN_BUILDINGS] = "мало зданий"
    reason[(df["share_green_water"] > MAX_GREEN_WATER).to_numpy()] = "парк/вода"
    reason[(df["share_industrial"] > MAX_INDUSTRIAL).to_numpy()] = "промзона"
    df["reason"] = reason
    df["suitable"] = (df["reason"] == "").astype(int)
    df.drop(columns=["share_green_water"], inplace=True)

    df.to_csv(f"{PROC}/cells.csv", index=False, encoding="utf-8-sig")

    feats = []
    for row, poly in zip(df.to_dict("records"), polys):
        feats.append({"type": "Feature", "geometry": poly.__geo_interface__,
                      "properties": {k: (None if pd.isna(v) else v) for k, v in row.items()}})
    with open(f"{PROC}/cells.geojson", "w", encoding="utf-8") as f:
        json.dump({"type": "FeatureCollection", "features": feats}, f, ensure_ascii=False)

    print("\nИтог:")
    in_cells = sum(total_b.values())
    print(f"  зданий в выгрузке: {n_all}, попало в ячейки: {in_cells} "
          f"({(in_cells / n_all * 100 if n_all else 0):.1f}%)")
    print(f"  ячеек всего: {len(df)}, пригодных: {int(df['suitable'].sum())}")
    print(f"  без района: {int(df['district_id'].isna().sum())}")
    print("  причины отсева:", df.loc[df['suitable'] == 0, 'reason'].value_counts().to_dict())
    per = df.groupby("district_name").agg(cells=("cell_id", "size"),
                                         suitable=("suitable", "sum"),
                                         buildings=("n_buildings", "sum"))
    print("\nПо районам:\n", per.to_string())
    print("\nСохранено: data/processed/cells.csv, cells.geojson")


if __name__ == "__main__":
    main()
