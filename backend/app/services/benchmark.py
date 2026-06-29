from __future__ import annotations

from datetime import datetime

from sqlalchemy.orm import Session

from app.models.entities import PerformancePointEntity
from app.services.market_data import MarketDataService


class BenchmarkService:
    def __init__(self) -> None:
        self.market = MarketDataService()

    def append_daily_point(self, db: Session, portfolio_value: float) -> PerformancePointEntity:
        # Normalize SPY baseline to 100 and compound by observed return.
        spy_return = self.market.spy_return_percent(1)
        last_point = db.query(PerformancePointEntity).order_by(PerformancePointEntity.date.desc()).first()
        last_spy = last_point.spy_value if last_point else 100.0
        new_spy = last_spy * (1 + spy_return / 100)
        point = PerformancePointEntity(date=datetime.utcnow(), portfolio_value=portfolio_value, spy_value=new_spy)
        db.add(point)
        db.commit()
        db.refresh(point)
        return point
