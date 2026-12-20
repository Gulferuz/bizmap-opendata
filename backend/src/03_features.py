"""
Этап 2, шаг 3: признаки ячеек для всех шести категорий.

Запуск:
    pip install scipy pyyaml
    python3 src/03_features.py

Вход:   data/processed/cells_pop.csv     (из 02_population.py)
        data/comp_*.csv, mag_*.csv, tr_*.csv   (выгрузка OSM)
        config/categories.yaml           (создаётся при первом запуске)
Выход:  data/processed/cell_features.csv

Формат: одна строка = ячейка x категория (6 категорий x все ячейки).
Колонки:
  cell_id, category, district_id, suitable, radius_m
  pop_r            население в радиусе категории (вес падает линейно с расстоянием)
  comp_n_r         число конкурентов своей категории в радиусе
  comp_w_r         то же с весом по расстоянию (близкий конкурент весит больше)
  comp_nearest_m   расстояние до ближайшего конкурента, м
  near_<слой>_n_r  число объектов других категорий в радиусе (напр. аптек рядом с клиникой)
  mag_<слой>_nearest_m, mag_<слой>_n_r   расстояние до ближайшего магнита и число в радиусе
  bus_n, bus_nearest_m, metro_nearest_m, access_index (0-1), parking_n

Пустое значение (NaN) в *_nearest_m значит, что слой пустой.

ВАЖНО: все числа в config/categories.yaml - стартовые допущения, а не факты.
Расстояния считаются в метрах на плоскости (хватает для масштаба города).
"""
import math
import os

import numpy as np
import pandas as pd
import yaml
from scipy.spatial import cKDTree

DATA = "data"
PROC = "data/processed"
CONFIG = "config"

DEFAULT_CONFIG = """\
# Настройки этапа 2. Всё, что придётся угадывать, живёт здесь.
# Значения - стартовые ДОПУЩЕНИЯ, а не факты. Правьте под вашу задачу.
assumptions:
  # слои, где дубли (остановка = точка + платформа) склеиваются, если ближе N метров
  dedup_m:
    tr_bus: 20
  access:                    # индекс доступности 0-1
    bus_radius_m: 400
    bus_ref_count: 4         # столько остановок в радиусе = максимум шкалы
    metro_max_m: 1500        # дальше этого метро не даёт баллов
    w_bus: 0.6
    w_metro: 0.4
  parking_radius_m: 300

# radius_m и competitor_layer используются шагом 3.
# magnets (веса) используются шагом 4 (модель), здесь только перечень слоёв.
categories:
  food:
    title: Кафе и рестораны
    radius_m: 400
    competitor_layer: comp_food
    magnets: {mag_daytime: 1.0, mag_anchors: 0.5}
  shops:
    title: Магазины
    radius_m: 500
    competitor_layer: comp_shops
    magnets: {mag_anchors: 0.5, mag_daytime: 0.3}
  pharmacy:
    title: Аптеки
    radius_m: 500
    competitor_layer: comp_pharmacy
    magnets: {mag_medical: 1.0, mag_daytime: 0.3}
  beauty:
    title: Салоны красоты
    radius_m: 800
    competitor_layer: comp_beauty
    magnets: {mag_daytime: 0.5, mag_anchors: 0.5}
  clinics:
    title: Частные клиники
    radius_m: 1500
    competitor_layer: comp_clinics
    magnets: {mag_medical: 0.5}
  education:
    title: Образовательные центры
    radius_m: 1500
    competitor_layer: comp_education
    magnets: {mag_daytime: 0.5}
"""

COMP_LAYERS = ["comp_food", "comp_shops", "comp_pharmacy",
               "comp_beauty", "comp_clinics", "comp_education"]
MAG_LAYERS = ["mag_medical", "mag_daytime", "mag_anchors"]


# ------------------------------------------------------------------ утилиты
def load_config():
    path = f"{CONFIG}/categories.yaml"
    if not os.path.exists(path):
        os.makedirs(CONFIG, exist_ok=True)
        with open(path, "w", encoding="utf-8") as f:
            f.write(DEFAULT_CONFIG)
        print(f"Создан конфиг: {path} (допущения, правьте под себя)")
    with open(path, encoding="utf-8") as f:
        return yaml.safe_load(f)


class Projector:
    """lat/lon -> метры (локальная плоскость вокруг центра города)."""
    def __init__(self, lat0):
        self.kx = 111320 * math.cos(math.radians(lat0))
        self.ky = 110574

    def __call__(self, lat, lon):
        return np.column_stack([np.asarray(lon) * self.kx, np.asarray(lat) * self.ky])


def dedup_spatial(xy, r):
    """Оставляет по одной точке на каждые r метров (жадно, в исходном порядке)."""
    tree = cKDTree(xy)
    keep, dropped = [], np.zeros(len(xy), dtype=bool)
    for i in range(len(xy)):
        if dropped[i]:
            continue
        keep.append(i)
        for j in tree.query_ball_point(xy[i], r):
            if j > i:
                dropped[j] = True
    return xy[keep]


class Layer:
    def __init__(self, xy):
        self.xy = xy
        self.tree = cKDTree(xy) if len(xy) else None

    def __len__(self):
        return len(self.xy)

    def nearest(self, pts):
        if self.tree is None:
            return np.full(len(pts), np.nan)
        return self.tree.query(pts, k=1)[0]

    def distances_within(self, pts, r):
        """Для каждой точки: массив расстояний до объектов слоя в радиусе r."""
        if self.tree is None:
            return [np.empty(0)] * len(pts)
        idx = self.tree.query_ball_point(pts, r)
        out = []
        for ids, p in zip(idx, pts):
            if len(ids):
                d = self.xy[ids] - p
                out.append(np.hypot(d[:, 0], d[:, 1]))
            else:
                out.append(np.empty(0))
        return out


def load_layer(name, proj, cfg):
    path = f"{DATA}/{name}.csv"
    if not os.path.exists(path):
        print(f"  ВНИМАНИЕ: нет файла {path}, слой считается пустым")
        return Layer(np.empty((0, 2)))
    df = pd.read_csv(path).dropna(subset=["lat", "lon"])
    n0 = len(df)
    # точные дубли: одно имя в одной точке
    named = df["name"].notna()
    dup = named & df.assign(la=df["lat"].round(4), lo=df["lon"].round(4)) \
        .duplicated(subset=["name", "la", "lo"])
    df = df[~dup]
    xy = proj(df["lat"], df["lon"])
    r = cfg["assumptions"].get("dedup_m", {}).get(name)
    if r and len(xy):
        xy = dedup_spatial(xy, r)
    if len(xy) != n0:
        print(f"  {name}: {n0} -> {len(xy)} после удаления дублей")
    return Layer(xy)


def decay(d, radius):
    return np.clip(1 - d / radius, 0, 1)


# ------------------------------------------------------------------ расчёт
def pop_in_radius(cell_xy, pop, tree, radius):
    idx = tree.query_ball_point(cell_xy, radius)
    out = np.zeros(len(cell_xy))
    for i, ids in enumerate(idx):
        d = np.hypot(*(cell_xy[ids] - cell_xy[i]).T)
        out[i] = (pop[ids] * decay(d, radius)).sum()
    return out


def access_block(cell_xy, layers, a, parking_r):
    bus, metro, parking = layers["tr_bus"], layers["tr_metro"], layers["tr_parking"]
    bus_d = bus.distances_within(cell_xy, a["bus_radius_m"])
    bus_n = np.array([len(d) for d in bus_d])
    metro_d = metro.nearest(cell_xy)
    bus_score = np.clip(bus_n / a["bus_ref_count"], 0, 1)
    metro_score = np.nan_to_num(np.clip(1 - metro_d / a["metro_max_m"], 0, 1))
    return pd.DataFrame({
        "bus_n": bus_n,
        "bus_nearest_m": bus.nearest(cell_xy).round(0),
        "metro_nearest_m": np.round(metro_d, 0),
        "access_index": (a["w_bus"] * bus_score + a["w_metro"] * metro_score).round(3),
        "parking_n": [len(d) for d in parking.distances_within(cell_xy, parking_r)],
    })


def main():
    cfg = load_config()
    cells = pd.read_csv(f"{PROC}/cells_pop.csv")
    proj = Projector(cells["lat"].mean())
    cell_xy = proj(cells["lat"], cells["lon"])
    pop = cells["pop"].to_numpy()
    cell_tree = cKDTree(cell_xy)

    print("Загружаю слои OSM ...")
    layers = {n: load_layer(n, proj, cfg)
              for n in COMP_LAYERS + MAG_LAYERS + ["tr_bus", "tr_metro", "tr_parking"]}

    acc = access_block(cell_xy, layers, cfg["assumptions"]["access"],
                       cfg["assumptions"]["parking_radius_m"])

    parts = []
    for cat, c in cfg["categories"].items():
        R = c["radius_m"]
        own = layers[c["competitor_layer"]]
        print(f"Считаю: {cat} (радиус {R} м) ...")
        f = pd.DataFrame({
            "cell_id": cells["cell_id"],
            "category": cat,
            "district_id": cells["district_id"],
            "suitable": cells["suitable"],
            "radius_m": R,
            "pop_r": pop_in_radius(cell_xy, pop, cell_tree, R).round(1),
        })
        dists = own.distances_within(cell_xy, R)
        f["comp_n_r"] = [len(d) for d in dists]
        f["comp_w_r"] = [decay(d, R).sum().round(3) for d in dists]
        f["comp_nearest_m"] = own.nearest(cell_xy).round(0)
        for name in COMP_LAYERS:
            if name != c["competitor_layer"]:
                f[f"near_{name}_n_r"] = [len(d) for d in layers[name].distances_within(cell_xy, R)]
        for name in MAG_LAYERS:
            f[f"{name}_nearest_m"] = layers[name].nearest(cell_xy).round(0)
            f[f"{name}_n_r"] = [len(d) for d in layers[name].distances_within(cell_xy, R)]
        parts.append(pd.concat([f, acc], axis=1))

    out = pd.concat(parts, ignore_index=True)
    out.to_csv(f"{PROC}/cell_features.csv", index=False, encoding="utf-8-sig")

    s = out[out["suitable"] == 1]
    print("\nСводка по пригодным ячейкам:")
    summ = s.groupby("category").agg(
        pop_r_median=("pop_r", "median"),
        comp_n_median=("comp_n_r", "median"),
        comp_n_max=("comp_n_r", "max"),
        без_конкурентов_долю=("comp_n_r", lambda x: round((x == 0).mean(), 2)),
    )
    print(summ.to_string())
    print(f"\naccess_index: медиана {s['access_index'].median():.2f}, "
          f"доля ячеек с индексом 0: {(s['access_index'] == 0).mean():.2f}")
    print(f"\nСохранено: {PROC}/cell_features.csv ({len(out)} строк)")


if __name__ == "__main__":
    main()
