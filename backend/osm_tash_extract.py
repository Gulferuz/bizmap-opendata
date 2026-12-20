"""
Полная выгрузка OSM по Ташкенту: чек-лист A-H.

Установка:  pip install requests pandas osm2geojson shapely numpy
Запуск:     python3 osm_tash_extract.py               # всё
            python3 osm_tash_extract.py --skip-heavy  # без зданий и пешеходной сети
            python3 osm_tash_extract.py --force       # перекачать даже то, что уже есть

Уже скачанные файлы в data/ пропускаются, поэтому после сбоя можно просто
запустить скрипт ещё раз: докачается только недостающее.

Результат в папке data/:
  A  districts.geojson (12 районов), city_boundary.geojson, boundaries_levels.json
  B  comp_food, comp_shops, comp_pharmacy, comp_beauty, comp_clinics, comp_education (.csv)
  C  mag_medical, mag_daytime, mag_anchors (.csv)
  D  tr_bus, tr_metro, tr_parking (.csv), tr_pedestrian.geojson
  E  buildings.csv (с building_class), landuse.geojson
  F  в каждом CSV: osm_type, osm_id, lat, lon, name, brand, opening_hours,
     capacity, beds, building:levels, export_date, source
  G  quality_report.txt, district_counts.csv
  H  ATTRIBUTION.txt
  all_points.csv - все точечные слои в одной таблице (колонка layer)

© OpenStreetMap contributors. Лицензия ODbL: при публикации данных или карт
указывайте атрибуцию.
"""
import argparse
import datetime
import json
import os
import time

import pandas as pd
import requests

# ------------------------------------------------------------------ настройки
CONTACT_EMAIL = "dfgruru@gmail.com"   # <- впишите свою почту
OUT = "data"
TODAY = datetime.date.today().isoformat()
ATTRIBUTION = "© OpenStreetMap contributors (ODbL)"

HEADERS = {
    "User-Agent": f"bizmap-hackathon/1.0 (student project, Tashkent; contact: {CONTACT_EMAIL})",
    "Accept": "application/json",
}
MIRRORS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
    "https://overpass.private.coffee/api/interpreter",
]

# Город Ташкент по ISO-коду (область - UZ-TO). Проверка - пункт G1.
AREA = 'area["ISO3166-2"="UZ-TK"]["boundary"="administrative"]->.a;'

# 12 районов города. Часть названия, чтобы не зависеть от окончаний.
# Бектимир/Бектемир: в OSM встречается написание "Бектимирский".
DISTRICT_STEMS = ["Алмазар", "Бектимир", "Бектемир", "Мирабад", "Мирзо-Улугбек",
                  "Сергел", "Учтеп", "Чиланзар", "Шайхантахур", "Юнусабад",
                  "Яккасарай", "Яшнабад", "Янгихаёт"]

# слой -> список (ключ, регулярка значений); ".*" = любое значение
POINT_LAYERS = {
    # B. Конкуренты
    "comp_food":      [("amenity", "cafe|restaurant|fast_food")],
    "comp_shops":     [("shop", "supermarket|convenience|general"), ("amenity", "marketplace")],
    "comp_pharmacy":  [("amenity", "pharmacy")],
    "comp_beauty":    [("shop", "hairdresser|beauty|cosmetics"), ("amenity", "spa")],
    "comp_clinics":   [("amenity", "clinic|doctors|dentist")],
    "comp_education": [("amenity", "kindergarten|childcare|language_school|music_school")],
    # C. Магниты потока и спроса
    "mag_medical":    [("amenity", "hospital|clinic")],
    "mag_daytime":    [("office", ".*"), ("amenity", "university|college|school")],
    "mag_anchors":    [("shop", "mall|department_store"), ("amenity", "marketplace")],
    # D. Транспорт и доступность
    "tr_bus":         [("highway", "bus_stop"), ("public_transport", "platform")],
    "tr_metro":       [("railway", "subway_entrance"), ("station", "subway")],
    "tr_parking":     [("amenity", "parking")],
}
# E. Здания (тяжёлый слой)
BUILDINGS = [("building", ".*")]
# Контурные слои -> GeoJSON
GEOM_LAYERS = {
    "landuse":       [("landuse", "residential|industrial|commercial|retail"),
                      ("leisure", "park"), ("natural", "water")],
    "tr_pedestrian": [("highway", "pedestrian|footway")],   # тяжёлый
}
HEAVY_GEOM = {"tr_pedestrian"}

# Поля пункта F + теги для классификации
KEEP = ["name", "brand", "opening_hours", "capacity", "beds", "building:levels",
        "amenity", "shop", "office", "highway", "railway", "station",
        "public_transport", "landuse", "leisure", "natural", "building", "cuisine"]

RESIDENTIAL = {"residential", "apartments", "house", "detached", "dormitory",
               "terrace", "semidetached_house", "bungalow"}

try:
    import osm2geojson
except ImportError:
    osm2geojson = None


# ------------------------------------------------------------------ Overpass
def overpass(query, timeout=900, retries=3):
    """POST-запрос с User-Agent, пробует зеркала и повторяет при сбоях."""
    for attempt in range(retries):
        for url in MIRRORS:
            try:
                r = requests.post(url, data={"data": query},
                                  headers=HEADERS, timeout=timeout)
                if r.status_code == 200:
                    j = r.json()
                    # сервер иногда отвечает 200 с пустым результатом и remark
                    if j.get("remark") and not j.get("elements"):
                        print(f"  {url}: пустой ответ ({j['remark'][:80]})")
                        time.sleep(10)
                        continue
                    return j
                print(f"  {url}: HTTP {r.status_code}")
            except (requests.RequestException, ValueError) as e:
                print(f"  {url}: {e}")
            time.sleep(10)
        print(f"  повтор {attempt + 1}/{retries} ...")
        time.sleep(60)
    raise RuntimeError("Overpass недоступен или запрос слишком тяжёлый. "
                       "Запустите скрипт позже: готовые слои пропустятся.")


def nwr_block(filters):
    parts = []
    for k, v in filters:
        if v == ".*":
            parts.append(f'nwr["{k}"](area.a);')
        else:
            parts.append(f'nwr["{k}"~"^({v})$"](area.a);')
    return "".join(parts)


def query_points(filters):
    # nwr + out center tags (пункт F): иначе теряются объекты-контуры
    return f'[out:json][timeout:900];{AREA}({nwr_block(filters)});out center tags;'


def query_geom(filters):
    return f'[out:json][timeout:900];{AREA}({nwr_block(filters)});out geom;'


def to_df(data):
    rows = []
    for el in data.get("elements", []):
        lat = el.get("lat") or el.get("center", {}).get("lat")
        lon = el.get("lon") or el.get("center", {}).get("lon")
        tags = el.get("tags", {})
        row = {"osm_type": el["type"], "osm_id": el["id"], "lat": lat, "lon": lon}
        for k in KEEP:
            row[k] = tags.get(k)
        row["export_date"] = TODAY
        row["source"] = ATTRIBUTION
        rows.append(row)
    return pd.DataFrame(rows)


def save_json(obj, path):
    with open(path, "w", encoding="utf-8") as f:
        json.dump(obj, f, ensure_ascii=False)


# ------------------------------------------------------------------ A. Границы
def extract_boundaries(report, force):
    print("A. Границы ...")
    d_path = f"{OUT}/districts.geojson"
    c_path = f"{OUT}/city_boundary.geojson"

    if os.path.exists(d_path) and not force:
        print("  districts.geojson уже есть, пропускаю")
        gj = json.load(open(d_path, encoding="utf-8"))
        report.append(f"A. districts.geojson уже скачан: {len(gj['features'])} районов")
        return gj

    data = overpass(f'[out:json][timeout:300];{AREA}'
                    'rel["boundary"="administrative"]["admin_level"="6"](area.a);out tags;',
                    timeout=300)
    found = []
    for el in data["elements"]:
        t = el.get("tags", {})
        found.append((el["id"], t.get("name:ru") or t.get("name") or ""))
    save_json(found, f"{OUT}/boundaries_levels.json")

    districts = [(i, n) for i, n in found if any(s in n for s in DISTRICT_STEMS)]
    skipped = [n for i, n in found if (i, n) not in districts]
    report.append(f"A. admin_level=6: найдено {len(found)}, районов города {len(districts)} из 12")
    if skipped:
        report.append(f"A. Отброшены как не районы города: {skipped}")
    if len(districts) != 12:
        report.append("A. ВНИМАНИЕ: районов не 12. Проверьте DISTRICT_STEMS и boundaries_levels.json")
    if not districts:
        return None

    if osm2geojson is None:
        report.append("A. pip install osm2geojson, чтобы получить GeoJSON границ")
        return None

    city = overpass('[out:json][timeout:300];rel["ISO3166-2"="UZ-TK"];out geom;', timeout=300)
    save_json(osm2geojson.json2geojson(city), c_path)

    ids = ",".join(str(i) for i, _ in districts)
    raw = overpass(f'[out:json][timeout:300];rel(id:{ids});out geom;', timeout=300)
    gj = osm2geojson.json2geojson(raw)
    for f in gj["features"]:
        f["properties"]["source"] = ATTRIBUTION
        f["properties"]["export_date"] = TODAY
    save_json(gj, d_path)
    time.sleep(3)
    return gj


# ------------------------------------------------------------------ G. Качество
def quality(name, df, report):
    n = len(df)
    if n == 0:
        report.append(f"{name}: 0 объектов (проверьте теги!)")
        return
    no_name = df["name"].isna().mean() * 100
    named = df.dropna(subset=["name"]).copy()
    named["_la"] = named["lat"].round(4)
    named["_lo"] = named["lon"].round(4)
    dups = named.duplicated(subset=["name", "_la", "_lo"]).sum()
    report.append(f"{name}: {n} объектов, без name {no_name:.0f}%, дублей ~{dups}")


def district_counts(layers_data, districts_gj, report):
    """G4: объекты по районам, чтобы увидеть районы с малым числом данных."""
    try:
        import numpy as np
        import shapely
        from shapely import STRtree
        from shapely.geometry import shape
    except ImportError:
        report.append("G4. pip install shapely numpy для подсчёта по районам")
        return
    polys, names = [], []
    for f in districts_gj["features"]:
        polys.append(shape(f["geometry"]))
        p = f["properties"].get("tags", f["properties"])
        names.append(p.get("name:ru") or p.get("name") or str(f["properties"].get("id")))
    tree = STRtree(polys)
    table = pd.DataFrame(0, index=names, columns=list(layers_data))
    for layer, df in layers_data.items():
        d = df.dropna(subset=["lat", "lon"])
        if d.empty:
            continue
        pts = shapely.points(d["lon"].to_numpy(), d["lat"].to_numpy())
        _, poly_idx = tree.query(pts, predicate="within")
        for i, c in zip(*np.unique(poly_idx, return_counts=True)):
            table.loc[names[i], layer] = c
    table.to_csv(f"{OUT}/district_counts.csv", encoding="utf-8-sig")
    report.append("G4. Районы с наименьшим числом объектов (сумма по слоям):")
    for k, v in table.sum(axis=1).sort_values().head(4).items():
        report.append(f"   {k}: {v}")
    report.append("   -> передайте на этап 2: нужна поправка или ручное дополнение.")


# ------------------------------------------------------------------ загрузка слоёв
def load_or_fetch_points(name, filters, force, timeout=900):
    path = f"{OUT}/{name}.csv"
    if os.path.exists(path) and not force:
        print(f"{name}: уже есть, пропускаю")
        return pd.read_csv(path)
    print(f"Качаю {name} ...")
    df = to_df(overpass(query_points(filters), timeout=timeout))
    df.to_csv(path, index=False, encoding="utf-8-sig")
    time.sleep(3)
    return df


def classify_building(v):
    if v in RESIDENTIAL:
        return "residential"
    if v == "yes":
        return "unknown"
    return "non_residential"


def load_or_fetch_geom(name, filters, force, report):
    path = f"{OUT}/{name}.geojson"
    if os.path.exists(path) and not force:
        print(f"{name}: уже есть, пропускаю")
        gj = json.load(open(path, encoding="utf-8"))
    else:
        if osm2geojson is None:
            report.append(f"{name}: пропущен, pip install osm2geojson")
            return
        print(f"Качаю {name} ...")
        gj = osm2geojson.json2geojson(overpass(query_geom(filters), timeout=1500))
        for f in gj["features"]:
            f["properties"]["export_date"] = TODAY
            f["properties"]["source"] = ATTRIBUTION
        save_json(gj, path)
        time.sleep(3)
    report.append(f"{name}: {len(gj['features'])} объектов (geojson)")


# ------------------------------------------------------------------ main
def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--skip-heavy", action="store_true",
                    help="не качать здания и пешеходную сеть")
    ap.add_argument("--force", action="store_true",
                    help="перекачать слои, даже если файлы уже есть")
    args = ap.parse_args()

    os.makedirs(OUT, exist_ok=True)
    with open(f"{OUT}/ATTRIBUTION.txt", "w", encoding="utf-8") as f:
        f.write(f"Data {ATTRIBUTION}. https://www.openstreetmap.org/copyright\n"
                f"Export date: {TODAY}\n")

    report = [f"Дата выгрузки: {TODAY}",
              f"Атрибуция: {ATTRIBUTION}, см. пункт H",
              "G1. Город выбран по ISO3166-2=UZ-TK (не область UZ-TO). "
              "Проверьте, что число объектов правдоподобно для города.",
              "G2. Сравнение аптек и кафе с Google на 2-3 районах - вручную.",
              ""]
    if osm2geojson is None:
        print("ВНИМАНИЕ: не установлен osm2geojson (pip install osm2geojson). "
              "Границы, landuse и пешеходная сеть не сохранятся.")

    districts = extract_boundaries(report, args.force)
    report.append("")

    # B, C, D: точечные слои
    layers_data = {}
    for name, filters in POINT_LAYERS.items():
        df = load_or_fetch_points(name, filters, args.force)
        layers_data[name] = df
        quality(name, df, report)

    # E. здания
    if not args.skip_heavy:
        path = f"{OUT}/buildings.csv"
        if os.path.exists(path) and not args.force:
            print("buildings: уже есть, пропускаю")
            b = pd.read_csv(path)
        else:
            print("Качаю buildings (долго) ...")
            b = to_df(overpass(query_points(BUILDINGS), timeout=1500))
            b["building_class"] = b["building"].map(classify_building)
            b.to_csv(path, index=False, encoding="utf-8-sig")
            time.sleep(3)
        quality("buildings", b, report)
        shares = b["building_class"].value_counts(normalize=True).mul(100).round(1).to_dict()
        report.append(f"   доли зданий по классам, %: {shares} "
                      "(unknown = building=yes, долю жилых оцените отдельно)")
        report.append(f"   building:levels заполнен у {b['building:levels'].notna().mean() * 100:.0f}% зданий")
        layers_data["buildings"] = b

    # контурные слои
    report.append("")
    for name, filters in GEOM_LAYERS.items():
        if name in HEAVY_GEOM and args.skip_heavy:
            continue
        load_or_fetch_geom(name, filters, args.force, report)

    # единая таблица точек (без зданий)
    parts = []
    for name, df in layers_data.items():
        if name == "buildings":
            continue
        d = df.copy()
        d.insert(0, "layer", name)
        parts.append(d)
    pd.concat(parts).to_csv(f"{OUT}/all_points.csv", index=False, encoding="utf-8-sig")

    # G4
    report.append("")
    if districts:
        district_counts(layers_data, districts, report)
    else:
        report.append("G4. Подсчёт по районам пропущен: нет districts.geojson")

    with open(f"{OUT}/quality_report.txt", "w", encoding="utf-8") as f:
        f.write("\n".join(report))
    print("\n" + "\n".join(report))


if __name__ == "__main__":
    main()