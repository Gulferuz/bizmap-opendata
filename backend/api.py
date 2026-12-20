"""
Бэкенд bizmap (этапы 2 и 3). Лежит в корне папки bizmap, рядом с src, data, config.

Запуск:  uvicorn api:app --reload --host 0.0.0.0 --port 8000
Проверка: http://localhost:8000/docs

POST /api/recommend   этап 2: топ-5 зон
POST /api/financing   этап 3: подбор финансирования под выбранную зону

Что изменено по сравнению с первой версией:
  - avg_check и investment теперь обязательные: если фронт их не прислал (или
    прислал под другим названием), будет ошибка 422, а не молчаливая подстановка
    значений по умолчанию (из-за неё результат всегда был одинаковым);
  - названия полей приводятся к каноническим (averageCheck, rent, payroll ... ),
    см. _ALIASES;
  - числа в виде строк ("60 000") и проценты (65 вместо 0.65) разбираются;
  - всё, что пришло, печатается в консоль сервера, а лишние поля возвращаются
    в ответе в ключе ignored_fields.
"""
import importlib.util
import json
import os
import re
from typing import Optional

from fastapi import Body, FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, ValidationError

app = FastAPI()
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

HERE = os.path.dirname(os.path.abspath(__file__))


def _load(path, name):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, "src", path))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


sel05 = _load("05_select.py", "sel05")
fin06 = _load("06_financing.py", "fin06")


# ---------------------------------------------------------------- этап 2
class RecommendRequest(BaseModel):
    category: str = "pharmacy"
    avg_check: float                      # обязательное: без значений по умолчанию
    investment: float                     # обязательное
    area_m2: Optional[float] = None
    rent_month: Optional[float] = None
    fot_month: Optional[float] = None
    other_fixed_month: Optional[float] = None
    var_share: Optional[float] = None
    top_n: int = 5
    # необязательно: свои текущие точки [[lat, lon], ...] (считаются конкурентами)
    own_points: Optional[list[list[float]]] = None
    # поля по категории; что не передано, берётся из config/model.yaml
    seats: Optional[float] = None                 # food
    turns_per_day: Optional[float] = None         # food
    checks_per_m2_day: Optional[float] = None     # shops
    tills: Optional[float] = None                 # pharmacy
    checks_per_till_day: Optional[float] = None   # pharmacy
    chairs: Optional[float] = None                # beauty
    hours_per_day: Optional[float] = None         # beauty
    utilization: Optional[float] = None           # beauty
    rooms: Optional[float] = None                 # clinics
    visits_per_room_day: Optional[float] = None   # clinics
    groups: Optional[float] = None                # education
    group_size: Optional[float] = None            # education


def _norm(s):
    return re.sub(r"[^a-z0-9]", "", str(s).lower())


# вариант названия (без регистра, без _ и -) -> каноническое поле
_ALIASES = {
    "check": "avg_check", "averagecheck": "avg_check", "avgbill": "avg_check",
    "averagebill": "avg_check", "bill": "avg_check", "ticket": "avg_check",
    "averageticket": "avg_check",
    "area": "area_m2", "areasqm": "area_m2", "squaremeters": "area_m2", "sqm": "area_m2",
    "rent": "rent_month", "monthlyrent": "rent_month",
    "fot": "fot_month", "payroll": "fot_month", "salaries": "fot_month",
    "payrollmonth": "fot_month", "staffcost": "fot_month", "staffcosts": "fot_month",
    "otherfixed": "other_fixed_month", "otherexpenses": "other_fixed_month",
    "variableshare": "var_share", "variablecosts": "var_share",
    "variablecostshare": "var_share", "varcosts": "var_share",
    "invest": "investment", "investments": "investment", "capital": "investment",
    "capex": "investment", "startupcost": "investment", "startupcosts": "investment",
    "budget": "investment",
    "topn": "top_n", "ownpoints": "own_points", "currentpoints": "own_points",
}
_CANON = list(RecommendRequest.model_fields)
_FIELD_BY_KEY = {_norm(c): c for c in _CANON}
_FIELD_BY_KEY.update(_ALIASES)
# доли: если пришло 65, а не 0.65, считаем, что это проценты
_SHARE_FIELDS = {"var_share", "utilization"}


def _to_number(v):
    if isinstance(v, str):
        t = v.replace("\u00a0", "").replace(" ", "")
        try:
            return float(t)
        except ValueError:
            return v
    return v


def _normalize_payload(raw):
    """Приводит тело запроса к каноническим названиям. Возвращает (данные, проигнорированные)."""
    clean, ignored = {}, []
    for key, value in (raw or {}).items():
        field = _FIELD_BY_KEY.get(_norm(key))
        if field is None:
            ignored.append(key)
            continue
        if field not in ("category", "own_points"):
            value = _to_number(value)
        if field in _SHARE_FIELDS and isinstance(value, (int, float)) and 1 < value <= 100:
            value = value / 100
        clean[field] = value
    return clean, ignored


@app.post("/api/recommend")
def get_recommendations(payload: dict = Body(...)):
    clean, ignored = _normalize_payload(payload)
    print("ПРИШЛО С ФРОНТА:", payload, "\n  -> приведено:", clean,
          "\n  -> проигнорировано:", ignored, flush=True)
    try:
        req = RecommendRequest(**clean)
    except ValidationError as e:
        raise HTTPException(status_code=422, detail={
            "error": "неверный или неполный ввод",
            "problems": json.loads(e.json()),
            "ignored_fields": ignored,
            "hint": "обязательные поля: avg_check, investment",
        })
    user_input = req.model_dump(exclude={"category", "top_n", "own_points"}, exclude_none=True)
    own = [tuple(p) for p in req.own_points] if req.own_points else None
    try:
        result = sel05.recommend(req.category, user_input, own_points=own, top_n=req.top_n)
    except (ValueError, KeyError) as e:
        raise HTTPException(status_code=400, detail=str(e))
    if isinstance(result, dict):
        result["ignored_fields"] = ignored
    return result


# ---------------------------------------------------------------- этап 3
class FinancingRequest(BaseModel):
    # из этапа 2 (поля выбранной зоны: investment и profit_month)
    investment: float
    profit_pess: float
    profit_base: float
    profit_opt: float
    # о предпринимателе (всё необязательное)
    own_funds: float = 0
    term_months: Optional[int] = None
    months_in_business: int = 0
    has_overdue: bool = False
    has_collateral: bool = False
    used_microcredit_before: bool = False
    islamic_only: bool = False
    compensation_pp: float = 0.0


@app.post("/api/financing")
def get_financing(req: FinancingRequest):
    stage2 = {"investment": req.investment,
              "profit_month": {"pessimistic": req.profit_pess, "base": req.profit_base,
                               "optimistic": req.profit_opt}}
    applicant = req.model_dump(exclude={"investment", "profit_pess", "profit_base", "profit_opt"})
    try:
        return fin06.recommend_financing(stage2, applicant)
    except FileNotFoundError as e:
        raise HTTPException(status_code=500, detail=str(e))
