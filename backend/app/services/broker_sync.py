from __future__ import annotations

from datetime import datetime

from sqlalchemy.orm import Session

from app.broker.ibkr import IBKRBroker
from app.models.entities import TradeEntity


class BrokerSyncService:
    def __init__(self) -> None:
        self.broker = IBKRBroker()

    async def sync_positions(self, db: Session) -> dict:
        snapshot = await self.broker.account_snapshot()
        if not snapshot.connected:
            return {"connected": False, "synced": 0}

        synced = 0
        for pos in snapshot.positions:
            ticker = str(pos.get("ticker", "")).upper()
            shares = float(pos.get("shares", 0))
            if not ticker or shares == 0:
                continue

            existing = (
                db.query(TradeEntity)
                .filter(TradeEntity.ticker == ticker)
                .filter(TradeEntity.status == "open")
                .order_by(TradeEntity.entry_at.desc())
                .first()
            )
            current_price = float(pos.get("current_price", pos.get("avg_cost", 0)))
            avg_cost = float(pos.get("avg_cost", current_price))
            unrealized = (current_price - avg_cost) * shares
            if existing:
                existing.current_price = current_price
                existing.unrealized_pnl = unrealized
                existing.updated_at = datetime.utcnow()
            else:
                db.add(
                    TradeEntity(
                        ticker=ticker,
                        company_name=ticker,
                        action="BUY",
                        shares=shares,
                        entry_price=avg_cost,
                        current_price=current_price,
                        confidence=75,
                        reasoning="Synced from IBKR account position",
                        news_context=None,
                        status="open",
                        sector=None,
                        entry_at=datetime.utcnow(),
                        unrealized_pnl=unrealized,
                        source="broker_sync",
                        model_metadata={"synced": True},
                    )
                )
            synced += 1

        db.commit()
        return {"connected": True, "synced": synced, "cash_balance": snapshot.cash_balance}
