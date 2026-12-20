"""
Бэкенд bizmap (этапы 2 и 3). Лежит в корне папки bizmap, рядом с src, data, config.

Запуск:  uvicorn api:app --reload --host 0.0.0.0 --port 8000
Проверка: http://localhost:8000/docs

POST /api/recommend   этап 2: топ-5 зон
POST /api/financing   этап 3: подбор финансирования под выбранную зону
"""
import importlib.util
import os
from typing import Optional

from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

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
    avg_check: float = 60000
    area_m2: Optional[float] = None
    rent_month: Optional[float] = None
    fot_month: Optional[float] = None
    other_fixed_month: Optional[float] = None
    var_share: Optional[float] = None
    investment: float = 300_000_000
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


@app.post("/api/recommend")
def get_recommendations(req: RecommendRequest):
    user_input = req.model_dump(exclude={"category", "top_n", "own_points"}, exclude_none=True)
    own = [tuple(p) for p in req.own_points] if req.own_points else None
    try:
        return sel05.recommend(req.category, user_input, own_points=own, top_n=req.top_n)
    except (ValueError, KeyError) as e:
        raise HTTPException(status_code=400, detail=str(e))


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
