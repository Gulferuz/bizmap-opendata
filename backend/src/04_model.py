"""
Этап 2, шаг 4: модель спроса, доли рынка и прибыли (быстрая, онлайн-часть).

Использование (из кода, см. 05_select.py):
    model = get_model()                      # один раз: грузит cell_features и слои
    df = model.evaluate("pharmacy", user)    # на каждый запрос пользователя

Вход:   data/processed/cells_pop.csv, cell_features.csv   (шаги 2 и 3)
        data/comp_*.csv                                    (для суммы A по конкурентам)
        config/categories.yaml                             (радиусы, магниты - из шага 3)
        config/model.yaml                                  (создаётся при первом запуске)
        config/district_stats.csv                          (необязательно: доход и аренда)

Формулы (по спецификации этапа 2):
  визиты   V = pop_r * s * visits_pm * доход_район * магниты * кластер_конкурентов
  доля     A_нов = 1 / d_ref^beta,  A_конк = sum 1 / max(d_i, d_min)^beta
           доля = A_нов / (A_нов + A_конк)   (свои точки считаются конкурентами)
  выручка  R = min(V * доля * k * чек, мощность),  k - поправка на доступность
  прибыль  pi = R - v*R - FC;  BE = FC / (1 - v);  окупаемость = I / pi
  сценарии: пессимист / база / оптимист = доля и чек * (1 -+ delta)

ВАЖНО: все числа в config/model.yaml - стартовые допущения, а не факты.
Размер конкурента неизвестен, поэтому S = 1 для всех (слабое место модели).
"""
import importlib.util
import os
import sys

import numpy as np
import pandas as pd
import yaml

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
CONFIG = os.path.join(ROOT, "config")
PROC = os.path.join(ROOT, "data", "processed")


def _import(fname, modname):
    spec = importlib.util.spec_from_file_location(modname, os.path.join(HERE, fname))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


F3 = _import("03_features.py", "features03")
F3.DATA = os.path.join(ROOT, "data")
F3.PROC = PROC
F3.CONFIG = CONFIG

DEFAULT_MODEL = """\
# Модель этапа 2 (шаг 4). Всё здесь - стартовые ДОПУЩЕНИЯ, а не факты.
common:
  scenario_delta: 0.2        # пессимист/оптимист: +-20% к доле рынка и среднему чеку
  d_min_m: 50                # ближе этого конкурент считается стоящим в 50 м (чтобы 1/d^beta не взрывался)
  max_share: 0.6             # потолок доли рынка в базовом сценарии
  income_elasticity: 0.5     # как сильно доход района двигает спрос (если нет в категории)
  magnet_ref_count: 3        # столько магнитов в радиусе = максимум шкалы
  min_pop_r: 300             # фильтр: меньше жителей в радиусе - ячейка отбрасывается
  min_sep_m: 1000            # минимальное расстояние между зонами топ-5
  own_min_dist_m: 300        # не ближе к своим текущим точкам
categories:
  food:
    target_share: 0.35       # s: доля жителей, которые ходят в такие места
    visits_pm: 3             # визитов на человека в месяц
    beta: 1.5                # чувствительность к расстоянию
    new_ref_frac: 0.33       # типичное расстояние клиента до новой точки = доля от радиуса
    access_gain: 0.6         # насколько доступность двигает выручку (0 = не влияет)
    magnet_gain: 0.5         # максимальная прибавка спроса от магнитов
    income_elasticity: 0.5
    cluster: {type: bell, gain: 0.25, n_opt: 4, drop: 1.5, floor: 0.6}
    capacity_defaults: {seats: 30, turns_per_day: 3, days: 30}
  shops:
    target_share: 0.8
    visits_pm: 8
    beta: 2.0
    new_ref_frac: 0.33
    access_gain: 0.3
    magnet_gain: 0.3
    income_elasticity: 0.3
    cluster: {type: none}
    capacity_defaults: {checks_per_m2_day: 3, days: 30}
  pharmacy:
    target_share: 0.6
    visits_pm: 1.5
    beta: 1.8
    new_ref_frac: 0.33
    access_gain: 0.4
    magnet_gain: 0.6
    income_elasticity: 0.5
    cluster: {type: bell, gain: 0.15, n_opt: 2, drop: 1.5, floor: 0.6}
    capacity_defaults: {tills: 2, checks_per_till_day: 120, days: 30}
  beauty:
    target_share: 0.25       # женщины 18-55 как доля населения
    visits_pm: 0.8
    beta: 1.2
    new_ref_frac: 0.5
    access_gain: 0.4
    magnet_gain: 0.3
    income_elasticity: 0.8
    cluster: {type: bell, gain: 0.15, n_opt: 3, drop: 1.5, floor: 0.6}
    capacity_defaults: {chairs: 4, hours_per_day: 9, utilization: 0.6, days: 30}   # чек = за один час работы кресла
  clinics:
    target_share: 0.5
    visits_pm: 0.3
    beta: 0.8
    new_ref_frac: 0.5
    access_gain: 0.3
    magnet_gain: 0.4
    income_elasticity: 0.8
    cluster: {type: none}
    capacity_defaults: {rooms: 3, visits_per_room_day: 14, days: 26}
  education:
    target_share: 0.15       # дети нужного возраста как доля населения
    visits_pm: 1             # плата раз в месяц, чек = плата в месяц
    beta: 0.8
    new_ref_frac: 0.5
    access_gain: 0.0
    magnet_gain: 0.1
    income_elasticity: 0.5
    cluster: {type: none}
    capacity_defaults: {groups: 6, group_size: 12}
"""

INCOME_COLS = ["income", "income_proxy", "avg_income", "salary", "avg_salary"]
RENT_COLS = ["rent_m2", "rent_per_m2", "rent"]
REQUIRED_USER = ["avg_check"]


# ------------------------------------------------------------------ утилиты
def _merge(base, over):
    out = dict(base)
    for k, v in (over or {}).items():
        out[k] = _merge(out[k], v) if isinstance(v, dict) and isinstance(out.get(k), dict) else v
    return out


def load_model_config():
    path = os.path.join(CONFIG, "model.yaml")
    default = yaml.safe_load(DEFAULT_MODEL)
    if not os.path.exists(path):
        os.makedirs(CONFIG, exist_ok=True)
        with open(path, "w", encoding="utf-8") as f:
            f.write(DEFAULT_MODEL)
        print(f"Создан конфиг модели: {path} (допущения, правьте под себя)", file=sys.stderr)
        return default
    with open(path, encoding="utf-8") as f:
        return _merge(default, yaml.safe_load(f))


def cluster_mult(n, cl):
    """Колоколообразный эффект конкурентов: сначала кластер помогает, потом перенасыщение."""
    if cl.get("type", "none") == "none":
        return np.ones(len(n))
    g, nopt = cl["gain"], cl["n_opt"]
    up = 1 + g * np.minimum(n, nopt) / nopt
    down = cl["drop"] * g * np.maximum(n - nopt, 0) / nopt
    return np.maximum(up - down, cl.get("floor", 0.5))


def capacity_money(category, u, check):
    """Максимальная выручка в месяц при данной мощности точки."""
    try:
        if category == "food":
            return u["seats"] * u["turns_per_day"] * u["days"] * check
        if category == "shops":
            return u["area_m2"] * u["checks_per_m2_day"] * u["days"] * check
        if category == "pharmacy":
            return u["tills"] * u["checks_per_till_day"] * u["days"] * check
        if category == "beauty":
            return u["chairs"] * u["hours_per_day"] * u["days"] * u["utilization"] * check
        if category == "clinics":
            return u["rooms"] * u["visits_per_room_day"] * u["days"] * check
        if category == "education":
            return u["groups"] * u["group_size"] * check
    except KeyError as e:
        raise ValueError(f"Для категории {category} не хватает поля {e}") from None
    raise ValueError(f"Неизвестная категория: {category}")


def _log_contrib(x, mask):
    """Отклонение фактора от медианы по пригодным ячейкам (log). >0 - лучше типичной ячейки."""
    x = np.asarray(x, float)
    ref = x[mask] if mask.any() else x
    med = max(np.median(ref), 1e-9)
    return np.log(np.maximum(x, 1e-9) / med)


class Model:
    def __init__(self):
        self.cfg3 = F3.load_config()
        self.mcfg = load_model_config()
        cells = pd.read_csv(os.path.join(PROC, "cells_pop.csv"))
        self.proj = F3.Projector(cells["lat"].mean())
        xy = self.proj(cells["lat"], cells["lon"])
        cells["x"], cells["y"] = xy[:, 0], xy[:, 1]
        feats = pd.read_csv(os.path.join(PROC, "cell_features.csv"))
        geo = cells[["cell_id", "lat", "lon", "x", "y"]]
        self.feats = {
            cat: g.merge(geo, on="cell_id", how="left").reset_index(drop=True)
            for cat, g in feats.groupby("category")
        }
        self._layers, self._dists = {}, {}
        self._load_stats()

    # ---- данные районов (необязательные)
    def _load_stats(self):
        self.income, self.rent, self.static_notes = None, None, []
        path = os.path.join(CONFIG, "district_stats.csv")
        if not os.path.exists(path):
            self.static_notes.append("Нет config/district_stats.csv: доход и аренда районов не учитываются.")
            return
        df = pd.read_csv(path)
        if "district_id" not in df.columns:
            self.static_notes.append("В district_stats.csv нет колонки district_id: доход и аренда не учитываются.")
            return
        df = df.drop_duplicates("district_id").set_index("district_id")
        if "source" in df.columns and df["source"].astype(str).str.contains("PLACEHOLDER", case=False).any():
            self.static_notes.append("district_stats.csv содержит заглушки (PLACEHOLDER): данные районов условные.")
        for col in INCOME_COLS:
            if col in df.columns:
                s = df[col].astype(float)
                if s.notna().any():
                    self.income = s
                else:
                    self.static_notes.append(f"Колонка '{col}' в district_stats.csv пуста: коэффициент дохода = 1.")
                break
        else:
            self.static_notes.append("В district_stats.csv нет колонки дохода: коэффициент дохода = 1.")
        for col in RENT_COLS:
            if col in df.columns:
                s = df[col].astype(float)
                if s.notna().any():
                    self.rent = s
                    self.static_notes.append(f"Рыночная аренда взята из колонки '{col}' (считаем: за 1 м2 в месяц).")
                break

    def _comp_dists(self, category):
        if category not in self._dists:
            name = self.cfg3["categories"][category]["competitor_layer"]
            if not os.path.exists(os.path.join(F3.DATA, f"{name}.csv")):
                raise FileNotFoundError(f"Нет файла конкурентов data/{name}.csv: без него прибыль будет завышена")
            layer = F3.load_layer(name, self.proj, self.cfg3)
            f = self.feats[category]
            R = self.cfg3["categories"][category]["radius_m"]
            self._dists[category] = layer.distances_within(f[["x", "y"]].to_numpy(), R)
        return self._dists[category]

    # ---- основной расчёт
    def evaluate(self, category, user, own_points=None):
        """own_points - список (lat, lon) своих текущих точек (считаются конкурентами)."""
        if category not in self.feats:
            raise ValueError(f"Нет признаков для категории {category}")
        for k in REQUIRED_USER:
            if not user.get(k):
                raise ValueError(f"Не указано обязательное поле: {k}")
        com = self.mcfg["common"]
        m = self.mcfg["categories"][category]
        c3 = self.cfg3["categories"][category]
        R = c3["radius_m"]
        notes = list(self.static_notes)

        u = {**m["capacity_defaults"], **{k: v for k, v in user.items() if v is not None}}
        check = float(u["avg_check"])
        v = float(u.get("var_share", 0.3))
        if not 0 <= v < 1:
            raise ValueError("var_share должна быть в диапазоне [0, 1)")
        area = float(u.get("area_m2", 0) or 0)
        inv = float(u.get("investment", 0) or 0)

        f = self.feats[category].copy()
        xy = f[["x", "y"]].to_numpy()
        mask = (f["suitable"] == 1).to_numpy()

        # доход района -> коэффициент спроса
        income_f = np.ones(len(f))
        if self.income is not None:
            inc = f["district_id"].map(self.income)
            if inc.notna().any():
                inc = inc.fillna(self.income.median())
                income_f = np.clip((inc / self.income.median()) ** m["income_elasticity"], 0.5, 2.0).to_numpy()
            else:
                notes.append("district_id ячеек не совпал с district_stats.csv: коэффициент дохода = 1.")

        # магниты
        w = c3["magnets"]
        ref = com["magnet_ref_count"]
        score = sum(wt * np.minimum(f[f"{name}_n_r"].to_numpy() / ref, 1) for name, wt in w.items())
        mag_mult = 1 + m["magnet_gain"] * score / sum(w.values())

        # конкуренты: кластер и доля рынка
        n = f["comp_n_r"].to_numpy(float)
        cl_mult = cluster_mult(n, m["cluster"])
        beta, dmin = m["beta"], com["d_min_m"]
        a_comp = np.array([(np.maximum(d, dmin) ** -beta).sum() for d in self._comp_dists(category)])
        if own_points:
            own_xy = self.proj([p[0] for p in own_points], [p[1] for p in own_points])
            own_d = F3.Layer(own_xy).distances_within(xy, R)
            a_comp = a_comp + np.array([(np.maximum(d, dmin) ** -beta).sum() for d in own_d])
        a_new = max(R * m["new_ref_frac"], dmin) ** -beta
        share = np.minimum(a_new / (a_new + a_comp), com["max_share"])

        access_k = np.clip(1 + m["access_gain"] * (f["access_index"].to_numpy() - 0.5), 0.3, None)
        pop = f["pop_r"].to_numpy(float)
        visits = pop * m["target_share"] * m["visits_pm"] * income_f * mag_mult * cl_mult

        # постоянные расходы
        if u.get("rent_month") is not None:
            rent = np.full(len(f), float(u["rent_month"]))
        elif self.rent is not None and area > 0:
            r = f["district_id"].map(self.rent)
            rent = (r.fillna(self.rent.median()) * area).to_numpy()
            notes.append("Аренда не введена: взята рыночная по району.")
        else:
            rent = np.zeros(len(f))
            notes.append("Аренда не введена и рыночной нет: аренда принята за 0.")
        fc = rent + float(u.get("fot_month", 0) or 0) + float(u.get("other_fixed_month", 0) or 0)
        if inv <= 0:
            notes.append("Вложения не указаны: окупаемость не считается.")

        def scenario(sm, cm):
            chk = check * cm
            sh = np.clip(share * sm, 0, 0.95)
            rev = np.minimum(visits * sh * access_k * chk, capacity_money(category, u, chk))
            return rev, rev * (1 - v) - fc

        def payback(profit):
            if inv <= 0:
                return np.full(len(profit), np.nan)
            return np.where(profit > 0, inv / np.maximum(profit, 1e-9), np.nan)

        d = com["scenario_delta"]
        rev_b, pr_b = scenario(1, 1)
        _, pr_p = scenario(1 - d, 1 - d)
        _, pr_o = scenario(1 + d, 1 + d)
        be = fc / (1 - v)
        cap = capacity_money(category, u, check)

        out = f[["cell_id", "district_id", "lat", "lon", "x", "y", "suitable", "pop_r", "comp_n_r", "access_index"]].copy()
        out["revenue"] = rev_b
        out["demand_revenue"] = visits * np.clip(share, 0, 0.95) * access_k * check   # спрос без потолка мощности
        out["profit_pess"], out["profit_base"], out["profit_opt"] = pr_p, pr_b, pr_o
        out["payback_worst"], out["payback_base"], out["payback_best"] = payback(pr_p), payback(pr_b), payback(pr_o)
        out["breakeven_revenue"] = be
        out["margin_of_safety"] = np.where(rev_b > 0, (rev_b - be) / np.maximum(rev_b, 1e-9), np.nan)
        out["capacity_load"] = rev_b / cap if cap > 0 else np.nan
        for key, arr in [("pop", pop), ("income", income_f), ("magnet", mag_mult),
                         ("cluster", cl_mult), ("share", share), ("access", access_k)]:
            out[f"c_{key}"] = _log_contrib(arr, mask)
        out.attrs["notes"] = notes
        return out


_MODEL = None


def get_model():
    global _MODEL
    if _MODEL is None:
        _MODEL = Model()
    return _MODEL
