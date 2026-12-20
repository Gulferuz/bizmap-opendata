"""
Этап 3: подбор финансирования (калькулятор-ориентир, без подачи заявок).

Использование:
    from 06_financing import recommend_financing   # (имя с цифрой: грузится через importlib, см. api.py)
    res = recommend_financing(stage2, applicant)

stage2 (из ответа этапа 2, одна выбранная зона):
    {"investment": 300_000_000,
     "profit_month": {"pessimistic": ..., "base": ..., "optimistic": ...}}
applicant (все поля необязательные):
    own_funds, term_months, months_in_business, has_overdue (просрочки по кредитам или налогам),
    has_collateral, used_microcredit_before, islamic_only, compensation_pp (компенсация в п.п. годовых)

Таблица программ: config/programs.csv (ручная, редактируется в Excel/Sheets).
Строки с computable=1 считаются (платёж, покрытие), остальные показываются как справка.

ВАЖНО: ставки и сроки в таблице - допущения, а не условия банков; у каждой строки есть
status, дата проверки и ссылка. Результат - ориентир, а не оферта и не одобрение заявки.

Формулы:
    платёж     P = S * r / (1 - (1 + r)^-n),  r = (ставка - компенсация) / 12,  S = вложения - свои средства
    покрытие   прибыль / P  (три сценария этапа 2) и стресс: прибыль base * (1 - 0.2) / P
    окупаемость с процентами = (вложения + проценты) / прибыль base
"""
import os

import pandas as pd

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
PROGRAMS = os.path.join(ROOT, "config", "programs.csv")

COVERAGE_OK = 1.3      # ориентир "покрытие не ниже 1,3" - эвристика, а не норма
STRESS_DROP = 0.2      # стресс-тест: прибыль base минус 20%
DISCLAIMER = ("Ориентир на основе допущений, не оферта и не одобрение заявки. "
              "Условия меняются: сверяйте с первоисточником по ссылке.")
VERDICT_ORDER = {"тянет": 0, "впритык": 1, "не тянет": 2}


def monthly_payment(amount, annual_rate, months):
    r = annual_rate / 12
    if r <= 0:
        return amount / months
    return amount * r / (1 - (1 + r) ** -months)


def _f(x, default=0.0):
    return default if x is None or pd.isna(x) else float(x)


def _round(x, nd=0):
    return None if x is None or pd.isna(x) else round(float(x), nd)


def load_programs(path=PROGRAMS):
    if not os.path.exists(path):
        raise FileNotFoundError(f"Нет таблицы программ: {path}")
    return pd.read_csv(path, encoding="utf-8-sig")


def _eligibility(p, S, a):
    """Список причин, по которым программа не подходит (пустой список = подходит)."""
    why = []
    if S > _f(p["max_amount"], float("inf")):
        s_txt, m_txt = (f"{v:,.0f}".replace(",", " ") for v in (S, p["max_amount"]))
        why.append(f"сумма {s_txt} выше лимита программы {m_txt}")
    if S < _f(p["min_amount"]):
        why.append("сумма ниже минимальной")
    if a["months_in_business"] < _f(p["min_months_business"]):
        why.append(f"нужен срок работы от {int(p['min_months_business'])} мес.")
    if int(_f(p["requires_clean_history"])) and a["has_overdue"]:
        why.append("есть просрочки по кредитам или налогам")
    unsec = _f(p["unsecured_max"])
    if a["used_microcredit_before"] and not a["has_overdue"] and not pd.isna(p["unsecured_max_repeat"]):
        unsec = _f(p["unsecured_max_repeat"])
    if S > unsec and not a["has_collateral"]:
        if unsec > 0:
            unsec_txt = f"{unsec:,.0f}".replace(",", " ")
            why.append(f"без залога доступно до {unsec_txt} сумов, на остальное нужен залог")
        else:
            why.append(f"нужен залог около {_f(p['collateral_share']):.0%} суммы")
    return why


def _evaluate(p, S, investment, profit, a):
    term = int(min(a["term_months"], p["term_months"])) if a["term_months"] else int(p["term_months"])
    rate = _f(p["rate_annual"])
    rate_eff = max(rate - a["compensation_pp"] / 100, 0)
    P = monthly_payment(S, rate_eff, term)
    interest = P * term - S
    cov = {k: (profit[k] / P if P else None) for k in ("pessimistic", "base", "optimistic")}
    stress = profit["base"] * (1 - STRESS_DROP) / P if P else None
    if profit["base"] > 0 and stress is not None and min(cov["pessimistic"], stress) >= COVERAGE_OK:
        verdict = "тянет"
    elif cov["base"] is not None and cov["base"] >= 1.0:
        verdict = "впритык"
    else:
        verdict = "не тянет"
    return {
        "amount": _round(S), "term_months": term,
        "rate_nominal": _round(rate, 4), "rate_effective": _round(rate_eff, 4),
        "monthly_payment": _round(P), "total_interest": _round(interest),
        "coverage": {**{k: _round(v, 2) for k, v in cov.items()}, "stress": _round(stress, 2)},
        "left_after_payment": {k: _round(profit[k] - P) for k in profit},
        "payback_with_interest_months": _round((investment + interest) / profit["base"], 1) if profit["base"] > 0 else None,
        "verdict": verdict,
    }


def recommend_financing(stage2, applicant=None, programs=None):
    ap = {"own_funds": 0, "term_months": None, "months_in_business": 0, "has_overdue": False,
          "has_collateral": False, "used_microcredit_before": False, "islamic_only": False,
          "compensation_pp": 0.0, **(applicant or {})}
    investment = float(stage2["investment"])
    profit = {k: float(stage2["profit_month"][k]) for k in ("pessimistic", "base", "optimistic")}
    S = max(investment - float(ap["own_funds"] or 0), 0)
    df = programs if programs is not None else load_programs()
    notes = []

    if S == 0:
        notes.append("Собственных средств хватает на все вложения: заём не нужен.")
    if profit["base"] <= 0:
        notes.append("Прибыль в базовом сценарии не положительна: платёж не покрывается ни одним вариантом.")
    if ap["compensation_pp"] == 0:
        notes.append("Компенсация процентов в расчёт не включена: порядок выплаты не найден. "
                     "Можно передать compensation_pp (в п.п. годовых).")
    if ap["islamic_only"]:
        notes.append("Расчёт по продуктам без процентов пока не поддерживается: условия уточняйте в банке (см. справку).")

    options, info = [], []
    for _, p in df.iterrows():
        base = {"id": p["id"], "name": p["name"], "authority": p["authority"], "type": p["type"],
                "description": p["description"], "status": p["status"],
                "checked_date": p["checked_date"], "source_url": p["source_url"]}
        if not int(p["computable"]):
            info.append(base)
            continue
        if ap["islamic_only"] or S == 0:
            continue
        reasons = _eligibility(p, S, ap)
        if reasons:
            options.append({**base, "eligible": False, "reasons": reasons})
        else:
            options.append({**base, "eligible": True, "reasons": [], **_evaluate(p, S, investment, profit, ap)})

    options.sort(key=lambda o: (not o["eligible"],
                                VERDICT_ORDER.get(o.get("verdict"), 3),
                                o.get("monthly_payment", 0) * o.get("term_months", 0)))
    if options and not any(o["eligible"] for o in options):
        notes.append("Ни одна программа из таблицы не подходит при введённых данных (причины у каждой).")

    return {"need_amount": _round(S), "options": options, "also_available": info,
            "notes": notes, "coverage_threshold": COVERAGE_OK, "disclaimer": DISCLAIMER}
