from __future__ import annotations

from sqlalchemy.orm import Session

from app.models.entities import WatchlistItemEntity
from app.services.alerts import AlertService
from app.services.llm_service import LLMService
from app.services.market_data import MarketDataService


class ManualResearchAgent:
    def __init__(self) -> None:
        self.market = MarketDataService()
        self.llm = LLMService()
        self.alerts = AlertService()

    async def run(self, db: Session) -> dict:
        watchlist = db.query(WatchlistItemEntity).all()
        if not watchlist:
            # Seed from universe when no manual list exists yet.
            for ticker in self.market.get_sp500_universe()[:8]:
                price = self.market.latest_price(ticker)
                db.add(
                    WatchlistItemEntity(
                        ticker=ticker,
                        company_name=ticker,
                        current_price=price,
                        fair_value=None,
                        signal="hold",
                        signal_strength=2,
                        reasoning="Seeded watchlist item",
                        sector="Technology",
                        source="manual",
                    )
                )
            db.commit()
            watchlist = db.query(WatchlistItemEntity).all()

        sent = 0
        for item in watchlist:
            item.current_price = self.market.latest_price(item.ticker)
            analysis = await self.llm.deep_analyze_trade(
                item.ticker,
                {"mode": "manual_researcher", "company": item.company_name, "price": item.current_price},
            )
            confidence = int(float(analysis.get("confidence", 0)))
            action = str(analysis.get("action", "HOLD")).upper()
            item.reasoning = str(analysis.get("reasoning", item.reasoning or ""))
            if action == "HOLD":
                item.signal = "hold"
                item.signal_strength = max(1, confidence // 20)
                continue
            item.signal = action.lower()
            item.signal_strength = min(5, max(1, confidence // 20))
            if confidence >= 85:
                alert = await self.alerts.queue_alert(
                    db,
                    ticker=item.ticker,
                    action=action,
                    confidence=confidence,
                    reasoning=item.reasoning or "",
                    price=item.current_price,
                    urgency="high" if confidence >= 92 else "normal",
                )
                await self.alerts.dispatch_to_n8n(db, alert)
                sent += 1

        db.commit()
        return {"status": "ok", "alerts_sent": sent, "watchlist_size": len(watchlist)}
