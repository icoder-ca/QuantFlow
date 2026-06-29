from __future__ import annotations

import asyncio
from datetime import datetime

from apscheduler.schedulers.background import BackgroundScheduler
from apscheduler.triggers.cron import CronTrigger
from apscheduler.triggers.interval import IntervalTrigger

from app.agents.auto_agent import AutoTradingAgent
from app.agents.manual_researcher import ManualResearchAgent
from app.core.config import get_settings
from app.db.session import SessionLocal
from app.services.app_state import AppStateService
from app.services.benchmark import BenchmarkService

settings = get_settings()
state = AppStateService()
auto_agent = AutoTradingAgent()
manual_agent = ManualResearchAgent()
benchmark = BenchmarkService()


def _run_auto() -> None:
    db = SessionLocal()
    try:
        asyncio.run(auto_agent.run(db))
        summary = asyncio.run(state.summary(db))
        benchmark.append_daily_point(db, portfolio_value=summary.portfolio_value)
    finally:
        db.close()


def _run_manual() -> None:
    db = SessionLocal()
    try:
        asyncio.run(manual_agent.run(db))
    finally:
        db.close()


def _daily_benchmark() -> None:
    db = SessionLocal()
    try:
        summary = asyncio.run(state.summary(db))
        benchmark.append_daily_point(db, portfolio_value=summary.portfolio_value)
    finally:
        db.close()


def build_scheduler() -> BackgroundScheduler:
    scheduler = BackgroundScheduler(timezone=settings.timezone)
    scheduler.add_job(_run_auto, IntervalTrigger(hours=settings.auto_scan_interval_hours), id="auto_scan", replace_existing=True)

    for i, time_str in enumerate(settings.manual_scan_times_utc.split(",")):
        hour, minute = [int(p.strip()) for p in time_str.split(":")]
        scheduler.add_job(
            _run_manual,
            CronTrigger(hour=hour, minute=minute),
            id=f"manual_scan_{i}",
            replace_existing=True,
        )

    scheduler.add_job(_daily_benchmark, CronTrigger(hour=22, minute=30), id="daily_benchmark", replace_existing=True)
    return scheduler


def scheduler_status() -> dict:
    now = datetime.utcnow().isoformat()
    return {"running": True, "checked_at": now}
