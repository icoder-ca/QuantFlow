from __future__ import annotations

from datetime import datetime

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from app.agents.auto_agent import AutoTradingAgent
from app.agents.manual_researcher import ManualResearchAgent
from app.api.deps import ApiAuth
from app.db.session import get_db
from app.models.entities import AlertEntity
from app.schemas.dtos import APIResponse, AlertDTO, ControlSettingsDTO
from app.services.app_state import AppStateService
from app.services.benchmark import BenchmarkService
from app.services.validation import ValidationService
from app.services.broker_sync import BrokerSyncService

router = APIRouter()
state = AppStateService()
auto_agent = AutoTradingAgent()
manual_agent = ManualResearchAgent()
benchmark = BenchmarkService()
validation = ValidationService()
broker_sync = BrokerSyncService()


@router.get("/health", response_model=APIResponse)
async def health() -> APIResponse:
    data = await state.health()
    return APIResponse(success=True, data=data.model_dump())


@router.get("/summary", response_model=APIResponse, dependencies=[ApiAuth])
async def summary(db: Session = Depends(get_db)) -> APIResponse:
    data = await state.summary(db)
    return APIResponse(success=True, data=data.model_dump())


@router.get("/trades", response_model=APIResponse, dependencies=[ApiAuth])
async def trades(
    status: str | None = Query(default=None),
    limit: int = Query(default=200, ge=1, le=1000),
    db: Session = Depends(get_db),
) -> APIResponse:
    items = state.list_trades(db, status=status, limit=limit)
    return APIResponse(success=True, data=[i.model_dump() for i in items])


@router.get("/positions", response_model=APIResponse, dependencies=[ApiAuth])
async def positions(db: Session = Depends(get_db)) -> APIResponse:
    items = state.list_positions(db)
    return APIResponse(success=True, data=[i.model_dump() for i in items])


@router.get("/research", response_model=APIResponse, dependencies=[ApiAuth])
async def research(db: Session = Depends(get_db)) -> APIResponse:
    data = state.research(db)
    return APIResponse(success=True, data=data.model_dump())


@router.get("/watchlist", response_model=APIResponse, dependencies=[ApiAuth])
async def watchlist(db: Session = Depends(get_db)) -> APIResponse:
    items = state.list_watchlist(db)
    return APIResponse(success=True, data=[i.model_dump() for i in items])


@router.post("/watchlist", response_model=APIResponse, dependencies=[ApiAuth])
async def add_watchlist_item(payload: dict, db: Session = Depends(get_db)) -> APIResponse:
    ticker = str(payload.get("ticker", "")).upper().strip()
    if not ticker:
        return APIResponse(success=False, error="ticker is required")
    item = state.upsert_watchlist_item(
        db,
        ticker=ticker,
        company_name=payload.get("company_name"),
        sector=payload.get("sector", "Unknown"),
    )
    return APIResponse(success=True, data=item.model_dump())


@router.delete("/watchlist/{ticker}", response_model=APIResponse, dependencies=[ApiAuth])
async def delete_watchlist_item(ticker: str, db: Session = Depends(get_db)) -> APIResponse:
    deleted = state.delete_watchlist_item(db, ticker=ticker)
    return APIResponse(success=True, data={"deleted": deleted})


@router.get("/performance", response_model=APIResponse, dependencies=[ApiAuth])
async def performance(period: str = Query(default="ALL"), db: Session = Depends(get_db)) -> APIResponse:
    items = state.performance(db, period=period)
    return APIResponse(success=True, data=[i.model_dump() for i in items])


@router.get("/control", response_model=APIResponse, dependencies=[ApiAuth])
async def control(db: Session = Depends(get_db)) -> APIResponse:
    controls = state.get_controls(db)
    return APIResponse(success=True, data=controls.model_dump())


@router.patch("/control", response_model=APIResponse, dependencies=[ApiAuth])
async def update_control(settings: ControlSettingsDTO, db: Session = Depends(get_db)) -> APIResponse:
    updated = state.update_controls(db, settings)
    return APIResponse(success=True, data=updated.model_dump())


@router.post("/admin/reset", response_model=APIResponse, dependencies=[ApiAuth])
async def admin_reset(db: Session = Depends(get_db)) -> APIResponse:
    state.reset_paper(db)
    return APIResponse(success=True, data={})


@router.get("/broker/status", response_model=APIResponse, dependencies=[ApiAuth])
async def broker_status() -> APIResponse:
    status = await state.broker_status()
    return APIResponse(success=True, data=status.model_dump())


@router.get("/alerts", response_model=APIResponse, dependencies=[ApiAuth])
async def alerts(db: Session = Depends(get_db), limit: int = Query(default=100, ge=1, le=500)) -> APIResponse:
    items = state.list_alerts(db, limit=limit)
    return APIResponse(success=True, data=[i.model_dump() for i in items])


@router.post("/internal/alerts", response_model=APIResponse, dependencies=[ApiAuth])
async def create_alert(payload: dict, db: Session = Depends(get_db)) -> APIResponse:
    entity = AlertEntity(
        ticker=payload.get("ticker", "UNKNOWN"),
        action=payload.get("action", "HOLD"),
        confidence=int(payload.get("confidence", 0)),
        reasoning=payload.get("reasoning", ""),
        price=payload.get("price"),
        urgency=payload.get("urgency", "normal"),
        status=payload.get("status", "queued"),
        channel=payload.get("channel", "imessage"),
        created_at=datetime.utcnow(),
    )
    db.add(entity)
    db.commit()
    db.refresh(entity)
    dto = AlertDTO(
        id=entity.id,
        ticker=entity.ticker,
        action=entity.action,
        confidence=entity.confidence,
        reasoning=entity.reasoning,
        price=entity.price,
        urgency=entity.urgency,
        status=entity.status,
        channel=entity.channel,
        created_at=entity.created_at.isoformat(),
    )
    return APIResponse(success=True, data=dto.model_dump())


@router.get("/reports/weekly", response_model=APIResponse, dependencies=[ApiAuth])
async def weekly_report(db: Session = Depends(get_db)) -> APIResponse:
    report = state.weekly_report(db)
    return APIResponse(success=True, data=report.model_dump())


@router.get("/reports/validation", response_model=APIResponse, dependencies=[ApiAuth])
async def validation_report(db: Session = Depends(get_db)) -> APIResponse:
    gate = validation.evaluate_live_gate(db, window_days=90)
    return APIResponse(success=True, data=gate.model_dump())


@router.post("/internal/run/auto", response_model=APIResponse, dependencies=[ApiAuth])
async def run_auto(db: Session = Depends(get_db)) -> APIResponse:
    result = await auto_agent.run(db)
    summary = await state.summary(db)
    benchmark.append_daily_point(db, portfolio_value=summary.portfolio_value)
    return APIResponse(success=True, data=result)


@router.post("/internal/run/manual", response_model=APIResponse, dependencies=[ApiAuth])
async def run_manual(db: Session = Depends(get_db)) -> APIResponse:
    result = await manual_agent.run(db)
    return APIResponse(success=True, data=result)


@router.post("/internal/sync/broker", response_model=APIResponse, dependencies=[ApiAuth])
async def run_broker_sync(db: Session = Depends(get_db)) -> APIResponse:
    result = await broker_sync.sync_positions(db)
    return APIResponse(success=True, data=result)
