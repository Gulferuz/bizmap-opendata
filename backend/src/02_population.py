"""
Этап 2, шаг 2: население по ячейкам.

Население района делится между его пригодными ячейками пропорционально
числу зданий в ячейке (чем больше зданий, тем больше жителей).

Запуск:
    python3 src/02_population.py

Вход:   data/processed/cells.csv            (из 01_grid.py)
        config/districts.csv                (справочник районов)
        config/district_stats.csv           (население по районам, от сокомандника)
Выход:  data/processed/cells_pop.csv        (cells.csv + колонки pop, pop_weight)

Если config/district_stats.csv нет, скрипт создаст его с ЗАГЛУШКОЙ
(по 250 000 на район, source=PLACEHOLDER). Когда сокомандник пришлёт реальные
цифры, замените население в этом файле и запустите скрипт заново.

Допущения (правятся ниже):
  - вес ячейки = число зданий (жилые и неопределённые "building=yes" равноправны);
  - непригодные ячейки (промзона, парк, пустые) получают население 0.
"""
import os

import pandas as pd

PROC = "data/processed"
CONFIG = "config"
PLACEHOLDER_POP = 250_000

# множитель веса для ячеек с явно жилым землепользованием (1.0 = без поправки)
RESIDENTIAL_LAND_BOOST = 1.0


def ensure_stats_template(ref):
    path = f"{CONFIG}/district_stats.csv"
    if os.path.exists(path):
        return pd.read_csv(path)
    stats = pd.DataFrame({
        "district_id": ref["district_id"],
        "name_ru": ref["name_ru"],
        "population": PLACEHOLDER_POP,
        "area_km2": "",
        "income_proxy": "",
        "year": "",
        "source": "PLACEHOLDER",
    })
    stats.to_csv(path, index=False, encoding="utf-8-sig")
    print(f"Создана заглушка: {path} (население условное, замените реальным)")
    return stats


def main():
    cells = pd.read_csv(f"{PROC}/cells.csv")
    ref = pd.read_csv(f"{CONFIG}/districts.csv")
    stats = ensure_stats_template(ref)

    pop = stats.set_index("district_id")["population"].astype(float)

    weight = cells["n_buildings"].astype(float)
    weight = weight * (1 + (RESIDENTIAL_LAND_BOOST - 1) * cells["share_residential"])
    weight[cells["suitable"] == 0] = 0.0
    cells["pop_weight"] = weight

    totals = weight.groupby(cells["district_id"]).transform("sum")
    cells["pop"] = 0.0
    ok = totals > 0
    cells.loc[ok, "pop"] = (weight[ok] / totals[ok]
                            * cells.loc[ok, "district_id"].map(pop))
    cells["pop"] = cells["pop"].fillna(0).round(1)

    # проверки
    by_d = cells.groupby("district_id")["pop"].sum()
    print("\nПроверка: население по районам до и после распределения")
    check = pd.DataFrame({"заявлено": pop, "в ячейках": by_d.round(0)})
    check["разница"] = (check["в ячейках"] - check["заявлено"]).round(0)
    print(check.to_string())

    empty = totals[~ok].index
    if len(empty):
        print(f"\nВНИМАНИЕ: у {cells.loc[empty, 'district_id'].nunique()} районов нет пригодных "
              "ячеек со зданиями, их население не распределено")

    dens = cells[cells["pop"] > 0]
    print(f"\nЯчеек с населением: {len(dens)}. Население в ячейке: "
          f"медиана {dens['pop'].median():.0f}, максимум {dens['pop'].max():.0f}")
    if (stats["source"] == "PLACEHOLDER").any():
        print("\nНапоминание: население районов - ЗАГЛУШКА (source=PLACEHOLDER).")

    cells.to_csv(f"{PROC}/cells_pop.csv", index=False, encoding="utf-8-sig")
    print(f"\nСохранено: {PROC}/cells_pop.csv")


if __name__ == "__main__":
    main()
