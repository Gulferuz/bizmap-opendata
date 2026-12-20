"""
Этап 2, шаг 5: фильтр, топ-5 с разнесением и интерфейс для человека 2.

Главная функция:
    from importlib import import_module   # имя файла начинается с цифры, поэтому так:
    sel = importlib.util.spec_from_file_location(...)  # или просто скопируйте recommend()

    result = recommend("pharmacy", user_input, own_points=[(41.3, 69.2)])
    geojson = to_geojson(result)           # для /recommend

Вход user_input (словарь):
  обязательное: avg_check
  общие:        area_m2, rent_month, fot_month, other_fixed_month, var_share (0-1), investment
  по категории: food: seats, turns_per_day | shops: checks_per_m2_day |
                pharmacy: tills, checks_per_till_day | beauty: chairs, hours_per_day, utilization |
                clinics: rooms, visits_per_room_day | education: groups, group_size
  Что не введено, берётся из config/model.yaml (capacity_defaults).
  Деньги везде в той же валюте, что и avg_check.

Запуск для проверки:  python3 src/05_select.py pharmacy
"""
import importlib.util
import json
import os
import sys

import numpy as np
import pandas as pd

HERE = os.path.dirname(os.path.abspath(__file__))


def _import(fname, modname):
    spec = importlib.util.spec_from_file_location(modname, os.path.join(HERE, fname))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


M4 = _import("04_model.py", "model04")

WHY = {
    "pop": "много жителей в радиусе",
    "income": "доход района выше среднего",
    "magnet": "рядом объекты притяжения",
    "cluster": "соседство конкурентов работает на вас",
    "share": "слабая конкуренция, доля рынка выше типичной",
    "access": "хорошая транспортная доступность",
}
RISK = {
    "pop": "мало жителей в радиусе",
    "income": "доход района ниже среднего",
    "magnet": "мало объектов притяжения рядом",
    "cluster": "перенасыщение конкурентами",
    "share": "высокая конкуренция в радиусе",
    "access": "слабая транспортная доступность",
}


def _num(x, nd=0):
    return None if x is None or not np.isfinite(x) else round(float(x), nd)


def _district_names():
    path = os.path.join(M4.CONFIG, "districts.csv")
    if not os.path.exists(path):
        return {}
    df = pd.read_csv(path)
    for col in ["name_ru", "name", "title"]:
        if col in df.columns and "district_id" in df.columns:
            return dict(zip(df["district_id"], df[col]))
    return {}


def _why(row):
    pos = sorted(((row[f"c_{k}"], k) for k in WHY), reverse=True)
    out = [WHY[k] for v, k in pos[:3] if v > 0.05]
    return out or ["показатели близки к типичным по городу"]


def _main_risk(row):
    if row["profit_pess"] <= 0:
        return "в пессимистичном сценарии точка убыточна"
    if np.isfinite(row["margin_of_safety"]) and row["margin_of_safety"] < 0.15:
        return "низкий запас прочности: выручка близка к безубыточной"
    if np.isfinite(row["payback_base"]) and row["payback_base"] > 36:
        return "окупаемость дольше трёх лет"
    worst = min(((row[f"c_{k}"], k) for k in RISK))
    if worst[0] < -0.3:
        return RISK[worst[1]]
    return "точность допущений: реальных продаж для калибровки пока нет"


def recommend(category, user, own_points=None, top_n=5):
    model = M4.get_model()
    df = model.evaluate(category, user, own_points)
    notes = list(df.attrs.get("notes", []))
    com = model.mcfg["common"]

    ok = (df["suitable"] == 1) & (df["pop_r"] >= com["min_pop_r"])
    if own_points:
        own_xy = model.proj([p[0] for p in own_points], [p[1] for p in own_points])
        xy = df[["x", "y"]].to_numpy()
        dmin = np.min([np.hypot(*(xy - p).T) for p in own_xy], axis=0)
        ok &= dmin >= com["own_min_dist_m"]
    cand = df[ok].sort_values(["profit_base", "demand_revenue"], ascending=False)  # при равной прибыли (упор в мощность) выше та, где спроса больше

    picked, picked_rows = [], []
    for _, row in cand.iterrows():
        p = np.array([row["x"], row["y"]])
        if all(np.hypot(*(p - q)) >= com["min_sep_m"] for q in picked):
            picked.append(p)
            picked_rows.append(row)
        if len(picked) == top_n:
            break

    if len(picked_rows) < top_n:
        notes.append(f"Найдено зон: {len(picked_rows)} из {top_n} (мешают фильтры и разнесение {com['min_sep_m']} м).")
    if picked_rows and all(r["profit_base"] <= 0 for r in picked_rows):
        notes.append("Ни одна зона не прибыльна в базовом сценарии при введённых данных.")

    names = _district_names()
    zones = []
    for i, r in enumerate(picked_rows, 1):
        zones.append({
            "rank": i,
            "cell_id": str(r["cell_id"]),
            "lat": _num(r["lat"], 6),
            "lon": _num(r["lon"], 6),
            "district_id": r["district_id"] if not isinstance(r["district_id"], np.generic) else r["district_id"].item(),
            "district": names.get(r["district_id"], str(r["district_id"])),
            "revenue_month": _num(r["revenue"]),
            "profit_month": {"pessimistic": _num(r["profit_pess"]), "base": _num(r["profit_base"]),
                             "optimistic": _num(r["profit_opt"])},
            "payback_months": {"best": _num(r["payback_best"], 1), "base": _num(r["payback_base"], 1),
                               "worst": _num(r["payback_worst"], 1)},
            "breakeven_revenue": _num(r["breakeven_revenue"]),
            "margin_of_safety": _num(r["margin_of_safety"], 2),
            "capacity_load": _num(r["capacity_load"], 2),
            "capacity_bound": bool(r["capacity_load"] >= 0.99),
            "demand_revenue_month": _num(r["demand_revenue"]),
            "why": _why(r),
            "main_risk": _main_risk(r),
        })

    m = model.mcfg["categories"][category]
    return {
        "category": category,
        "zones": zones,
        "assumptions": {k: m[k] for k in ["target_share", "visits_pm", "beta", "access_gain", "magnet_gain", "cluster"]}
                       | {"scenario_delta": com["scenario_delta"], "min_pop_r": com["min_pop_r"],
                          "min_sep_m": com["min_sep_m"]},
        "notes": notes,
    }


def to_geojson(result):
    feats = []
    for z in result["zones"]:
        props = {k: v for k, v in z.items() if k not in ("lat", "lon")}
        feats.append({"type": "Feature",
                      "geometry": {"type": "Point", "coordinates": [z["lon"], z["lat"]]},
                      "properties": props})
    return {"type": "FeatureCollection", "features": feats,
            "properties": {"category": result["category"], "assumptions": result["assumptions"],
                           "notes": result["notes"]}}


if __name__ == "__main__":
    cat = sys.argv[1] if len(sys.argv) > 1 else "pharmacy"
    demo = {"avg_check": 60000, "area_m2": 60, "rent_month": 8_000_000, "fot_month": 12_000_000,
            "var_share": 0.65, "investment": 300_000_000}   # условные числа для проверки
    res = recommend(cat, demo)
    print(json.dumps(res, ensure_ascii=False, indent=2))
