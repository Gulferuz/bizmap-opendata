"""
Проверка корректности расчёта bizmap (этап 2) без сервера и без фронта.

Запуск из корня проекта (рядом с api.py):
    python3 tests/check_pipeline.py

Что проверяется:
  1. Структура ответа для всех 6 категорий (5 зон, поля, порядок, сценарии).
  2. Арифметика: прибыль, безубыточность, окупаемость, запас прочности сходятся с формулами.
  3. Чувствительность: меняем ОДИН параметр и смотрим, что результат движется в нужную сторону.
  4. Пространство: зоны разнесены на 1 км, лежат в пригодных ячейках с населением.
  5. Категории дают разные зоны; своя точка рядом снижает выручку зоны (каннибализация).
  6. Плохой ввод даёт ошибку, а не цифры.

FAIL не всегда значит ошибку модели: смотрите на напечатанные числа. Но каждый FAIL
стоит объяснить до демонстрации.
"""
import math
import os
import sys

sys.path.insert(0, os.getcwd())
import api                      # noqa: E402
import pandas as pd             # noqa: E402
from fastapi import HTTPException  # noqa: E402

CATEGORIES = ["food", "shops", "pharmacy", "beauty", "clinics", "education"]
BASE = dict(category="pharmacy", avg_check=60000, area_m2=60, rent_month=8_000_000,
            fot_month=12_000_000, other_fixed_month=0, var_share=0.65,
            investment=300_000_000)

passed, failed = 0, 0


def check(name, ok, detail=""):
    global passed, failed
    if ok:
        passed += 1
        print(f"  PASS  {name}")
    else:
        failed += 1
        print(f"  FAIL  {name}  {detail}")


def close(a, b, rel=0.02, abs_=1.0):
    return abs(a - b) <= max(abs_, rel * max(abs(a), abs(b)))


def call(**kw):
    return api.get_recommendations(dict(kw))


def zone(res, cell_id):
    return next((z for z in res["zones"] if z["cell_id"] == cell_id), None)


def dist_m(a, b):
    R = 6371000
    p1, p2 = math.radians(a["lat"]), math.radians(b["lat"])
    dphi, dl = p2 - p1, math.radians(b["lon"] - a["lon"])
    h = math.sin(dphi / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * R * math.asin(math.sqrt(h))


def common_zone(r1, r2):
    ids = [z["cell_id"] for z in r1["zones"] if zone(r2, z["cell_id"])]
    return ids[0] if ids else None


# ---------------------------------------------------------------- 1. структура
print("\n1. Структура ответа по всем категориям")
for cat in CATEGORIES:
    try:
        r = call(**{**BASE, "category": cat})
    except HTTPException as e:
        check(f"{cat}: расчёт выполняется", False, f"ошибка {e.status_code}: {e.detail}")
        continue
    z = r["zones"]
    check(f"{cat}: 5 зон", len(z) == 5, f"получено {len(z)}")
    if not z:
        continue
    profits = [x["profit_month"]["base"] for x in z]
    check(f"{cat}: зоны отсортированы по прибыли", profits == sorted(profits, reverse=True),
          str([round(p / 1e6) for p in profits]))
    check(f"{cat}: сценарии пессимист <= база <= оптимист",
          all(x["profit_month"]["pessimistic"] <= x["profit_month"]["base"] <=
              x["profit_month"]["optimistic"] for x in z))
    check(f"{cat}: ignored_fields пуст", r.get("ignored_fields") == [], str(r.get("ignored_fields")))

# ---------------------------------------------------------------- 2. арифметика
print("\n2. Арифметика (формулы из плана: pi = R - vR - FC, BE = FC/(1-v), окупаемость = I/pi)")
r = call(**BASE)
FC = BASE["rent_month"] + BASE["fot_month"] + BASE["other_fixed_month"]
v, I = BASE["var_share"], BASE["investment"]
for x in r["zones"][:3]:
    R = x["revenue_month"]
    pi_expected = R * (1 - v) - FC
    check(f"зона {x['rank']}: прибыль = R(1-v) - FC", close(x["profit_month"]["base"], pi_expected),
          f"в ответе {x['profit_month']['base']:.0f}, по формуле {pi_expected:.0f}")
    check(f"зона {x['rank']}: безубыточность = FC/(1-v)",
          close(x["breakeven_revenue"], FC / (1 - v)),
          f"в ответе {x['breakeven_revenue']:.0f}, по формуле {FC / (1 - v):.0f}")
    if x["profit_month"]["base"] > 0:
        check(f"зона {x['rank']}: окупаемость = I / прибыль",
              close(x["payback_months"]["base"], I / x["profit_month"]["base"], rel=0.05, abs_=0.1),
              f"в ответе {x['payback_months']['base']}, по формуле {I / x['profit_month']['base']:.1f}")
    check(f"зона {x['rank']}: запас прочности = (R-BE)/R",
          close(x["margin_of_safety"], (R - x["breakeven_revenue"]) / R, abs_=0.02))

# ---------------------------------------------------------------- 3. чувствительность
print("\n3. Чувствительность (меняем один параметр, смотрим на одну и ту же зону)")
top = r["zones"][0]
cid = top["cell_id"]


def variant(**changes):
    rr = call(**{**BASE, **changes})
    return zone(rr, cid) or (rr["zones"][0] if rr["zones"] else None), rr


z, _ = variant(rent_month=BASE["rent_month"] * 2)
if z and z["cell_id"] == cid:
    d = top["profit_month"]["base"] - z["profit_month"]["base"]
    check("аренда x2: прибыль падает ровно на размер аренды", close(d, BASE["rent_month"]),
          f"упала на {d:.0f}, аренда {BASE['rent_month']}")
else:
    check("аренда x2: зона осталась в топе", False, "зона выпала из топ-5, это тоже сигнал")

z, _ = variant(fot_month=BASE["fot_month"] * 2)
if z and z["cell_id"] == cid:
    d = top["profit_month"]["base"] - z["profit_month"]["base"]
    check("ФОТ x2: прибыль падает на размер ФОТ", close(d, BASE["fot_month"]), f"упала на {d:.0f}")

z, _ = variant(var_share=0.80)
if z and z["cell_id"] == cid:
    check("доля переменных затрат 0.65 -> 0.80: прибыль падает",
          z["profit_month"]["base"] < top["profit_month"]["base"])

z, _ = variant(avg_check=BASE["avg_check"] * 2)
if z and z["cell_id"] == cid:
    check("средний чек x2: выручка растёт", z["revenue_month"] > top["revenue_month"],
          f"{top['revenue_month']:.0f} -> {z['revenue_month']:.0f}")

z, _ = variant(investment=I * 2)
if z and z["cell_id"] == cid:
    check("вложения x2: прибыль та же", close(z["profit_month"]["base"], top["profit_month"]["base"]))
    check("вложения x2: окупаемость примерно x2",
          close(z["payback_months"]["base"], top["payback_months"]["base"] * 2, rel=0.1, abs_=0.2),
          f"{top['payback_months']['base']} -> {z['payback_months']['base']}")

# ---------------------------------------------------------------- 4. пространство
print("\n4. Пространство и данные")
zs = r["zones"]
dmin = min((dist_m(a, b) for i, a in enumerate(zs) for b in zs[i + 1:]), default=9e9)
check("зоны разнесены не меньше чем на 1 км", dmin >= 990, f"минимум {dmin:.0f} м")
cells_path = "data/processed/cells_pop.csv"
if os.path.exists(cells_path):
    cells = pd.read_csv(cells_path).set_index("cell_id")
    for x in zs:
        row = cells.loc[x["cell_id"]] if x["cell_id"] in cells.index else None
        check(f"зона {x['rank']}: ячейка пригодна и в ней есть население",
              row is not None and row["suitable"] == 1 and row["pop"] > 0,
              "ячейка не найдена" if row is None else f"suitable={row['suitable']}, pop={row['pop']}")
    ph = pd.read_csv("config/district_stats.csv")
    check("население районов не заглушка", not (ph["source"] == "PLACEHOLDER").any(),
          "в district_stats.csv остался source=PLACEHOLDER: цифры условные")
else:
    print("  (пропущено: нет data/processed/cells_pop.csv)")

# ---------------------------------------------------------------- 5. категории и каннибализация
print("\n5. Разные категории и каннибализация")
sets = {c: {x["cell_id"] for x in call(**{**BASE, "category": c})["zones"]} for c in ("pharmacy", "food")}
check("аптеки и кафе получают разные топ-5", sets["pharmacy"] != sets["food"])
r_own = call(**BASE, own_points=[[top["lat"], top["lon"]]])
z_own = zone(r_own, cid)
check("своя точка в самой зоне: выручка зоны падает или зона уходит из топа",
      z_own is None or z_own["revenue_month"] < top["revenue_month"],
      f"{top['revenue_month']:.0f} -> {z_own['revenue_month']:.0f}" if z_own else "")

# ---------------------------------------------------------------- 6. плохой ввод
print("\n6. Плохой ввод должен давать ошибку")
for label, kw in [("var_share = 1.0 (должна быть меньше 1)", {**BASE, "var_share": 1.0}),
                  ("нет avg_check", {k: v for k, v in BASE.items() if k != "avg_check"}),
                  ("неизвестная категория", {**BASE, "category": "unicorns"})]:
    try:
        call(**kw)
        check(label, False, "ответ получен, а должна быть ошибка")
    except HTTPException:
        check(label, True)

print(f"\nИтог: {passed} PASS, {failed} FAIL")
sys.exit(1 if failed else 0)
