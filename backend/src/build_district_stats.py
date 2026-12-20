"""
Конвертер: сырая таблица районов от второго разработчика -> config/district_stats.csv

Запуск (из папки bizmap):
    python3 src/build_district_stats.py                 # проверка: пишет config/district_stats.new.csv
    python3 src/build_district_stats.py --apply         # заменяет config/district_stats.csv (старый сохранится)

Вход:  data/external/district_stats_raw.csv  (или путь первым аргументом)
       нужные колонки находятся по названию: "Район", "Площадь", "Население (оценка)",
       "Малых предприятий на 1000 жителей"
Выход: district_id, name_ru, population (людей), area_km2, income_proxy, rent_m2, year, source, smb_per_1000

district_id берётся из текущего config/district_stats.csv (D01...D12), чтобы совпасть с ячейками.
income_proxy и rent_m2 остаются пустыми: по районам таких данных нет (см. пояснения команды).
"""
import difflib
import os
import sys

import pandas as pd

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CONFIG = os.path.join(ROOT, "config")
CUR = os.path.join(CONFIG, "district_stats.csv")
NEW = os.path.join(CONFIG, "district_stats.new.csv")
OLD = os.path.join(CONFIG, "district_stats.placeholder.csv")

SOURCE = ("UzStat (плотность, малые предприятия, 2026) x площадь OSM (20.12.2026); "
          "население - оценка, возможна ошибка ~10%")


def norm(name):
    return str(name).lower().replace(" район", "").replace("ё", "е").strip()


def find_col(df, *parts):
    for c in df.columns:
        low = str(c).lower()
        if all(p in low for p in parts):
            return c
    raise SystemExit(f"Не нашла колонку с {parts} в заголовке: {list(df.columns)}")


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    raw_path = args[0] if args else os.path.join(ROOT, "data", "external", "district_stats_raw.csv")
    raw = pd.read_csv(raw_path, encoding="utf-8-sig")

    c_name = find_col(raw, "район")
    c_area = find_col(raw, "площадь")
    c_pop = find_col(raw, "население", "оценка")
    c_smb = find_col(raw, "малых", "на 1000")

    ids = pd.read_csv(CUR, encoding="utf-8-sig")[["district_id", "name_ru"]]
    ids["key"] = ids["name_ru"].map(norm)
    raw["raw_key"] = raw[c_name].map(norm)

    # точное совпадение, а при опечатке (например, Бектемирский / Бектимирский) - близкое
    id_keys = list(ids["key"])
    mapping = {}
    for k in raw["raw_key"]:
        if k in id_keys:
            mapping[k] = k
            continue
        close = difflib.get_close_matches(k, id_keys, n=1, cutoff=0.85)
        if not close:
            raise SystemExit(f"Не нашла район '{k}' в {CUR}. Доступные: {id_keys}")
        print(f"Приблизительное совпадение: '{k}' -> '{close[0]}' (проверьте написание)")
        mapping[k] = close[0]
    raw["key"] = raw["raw_key"].map(mapping)
    if raw["key"].duplicated().any() or set(raw["key"]) != set(id_keys):
        raise SystemExit("Сопоставление районов неполное или с повторами, проверьте названия в обоих файлах.")
    m = raw.merge(ids, on="key", how="inner")

    out = pd.DataFrame({
        "district_id": m["district_id"],
        "name_ru": m["name_ru"],
        "population": (m[c_pop].astype(float) * 1000).round().astype(int),   # тыс. -> люди
        "area_km2": m[c_area].astype(float),
        "income_proxy": "",
        "rent_m2": "",
        "year": 2026,
        "source": SOURCE,
        "smb_per_1000": m[c_smb].astype(float),
    }).sort_values("district_id")

    out.to_csv(NEW, index=False, encoding="utf-8-sig")
    print(out[["district_id", "name_ru", "population", "area_km2", "smb_per_1000"]].to_string(index=False))
    print(f"\nСуммарное население: {out['population'].sum():,}".replace(",", " "))
    print(f"Записано: {NEW}")

    if "--apply" in sys.argv:
        os.replace(CUR, OLD)
        os.replace(NEW, CUR)
        print(f"Заменено. Старый файл сохранён как {OLD}")
        print("Теперь перезапустите 02_population.py и 03_features.py.")
    else:
        print("Проверьте таблицу и запустите с --apply, чтобы заменить config/district_stats.csv.")


if __name__ == "__main__":
    main()
