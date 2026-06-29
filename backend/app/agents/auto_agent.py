from __future__ import annotations

from collections import Counter
from datetime import datetime

from sqlalchemy.orm import Session

from app.broker.ibkr import IBKRBroker
from app.core.config import get_settings
from app.models.entities import ControlSettingsEntity, TradeEntity
from app.services import strategy
from app.services.edge import EdgeService
from app.services.market_data import MarketDataService
from app.services.risk_engine import RiskEngine

# Concentration limits — frozen in STRATEGY.md §5.
MAX_PER_THEME = 2
MAX_QUANTUM = 1


class AutoTradingAgent:
    """Decisions are made by the deterministic rules engine (app.services.strategy),
    NOT by an LLM. The strategy is therefore backtestable and reproducible."""

    def __init__(self) -> None:
        self.settings = get_settings()
        self.market = MarketDataService()
        self.edge = EdgeService()
        self.risk = RiskEngine()
        self.broker = IBKRBroker()

    async def run(self, db: Session) -> dict:
        controls = db.get(ControlSettingsEntity, 1)
        if controls is None:
            controls = ControlSettingsEntity(id=1)
            db.add(controls)
            db.commit()
        if controls.agent_paused:
            return {"status": "skipped", "reason": "agent_paused"}

        # --- portfolio-level regime gate (STRATEGY.md §4 layer 1) ---
        regime = self.market.market_regime()
        if regime.get("regime") == "risk_off":
            return {"status": "ok", "opened": 0, "reason": "risk_off regime — no new longs", "regime": regime}

        snapshot = await self.broker.account_snapshot()
        equity = max(snapshot.portfolio_value, 1.0)
        daily_pnl_fraction = self._daily_pnl_fraction(db, equity)
        if daily_pnl_fraction <= -abs(self.settings.max_daily_loss_fraction):
            return {"status": "ok", "opened": 0, "reason": "daily loss circuit breaker", "regime": regime}

        # --- enrich universe + score with the deterministic engine ---
        scored: list[tuple[strategy.Decision, dict]] = []
        for ticker in self.market.get_universe():
            tech = self.market.get_technicals(ticker)
            if not tech or tech["price"] <= 0:
                continue
            # Cheap momentum prefilter keeps expensive EDGAR/news calls to real candidates.
            if not (tech["above_50dma"] and tech["mom_3m_pct"] > 0):
                continue
            edge = self.edge.signals_for(ticker)
            decision = strategy.evaluate(ticker, tech, edge, regime)
            if decision.signal == "BUY":
                scored.append((decision, {"technicals": tech, "edge": edge}))

        scored.sort(key=lambda x: x[0].score, reverse=True)

        open_trades = db.query(TradeEntity).filter(TradeEntity.status == "open").all()
        theme_counts: Counter[str] = Counter(self.market.theme_of(t.ticker) for t in open_trades)
        held = {t.ticker for t in open_trades}
        open_count = len(open_trades)
        target_notional = min(controls.max_position_size, equity * self.settings.max_position_fraction)

        opened = 0
        considered = [d.ticker for d, _ in scored]
        for decision, ctx in scored:
            if open_count + opened >= controls.max_open_positions:
                break
            ticker = decision.ticker
            if ticker in held:
                continue
            theme = self.market.theme_of(ticker)
            if theme_counts[theme] >= (MAX_QUANTUM if theme == "quantum" else MAX_PER_THEME):
                continue

            tech = ctx["technicals"]
            price = float(tech["price"])
            atr = float(tech.get("atr14", 0.0))
            stop_dist = max(1.5 * atr, price * controls.stop_loss_pct / 100)
            stop_loss = round(price - stop_dist, 2)
            take_profit = round(price * (1 + controls.take_profit_pct / 100), 2)
            shares = round(target_notional / price, 4)

            ok = self.risk.validate_order(
                action="BUY", confidence=decision.score, price=price, shares=shares,
                current_open_positions=open_count + opened, daily_pnl_fraction=daily_pnl_fraction,
                controls=controls_to_dto(controls),
            )
            if not ok.allowed:
                continue

            broker_order = await self.broker.place_bracket_order(
                ticker=ticker, action="BUY", shares=shares,
                entry_price=price, stop_loss=stop_loss, take_profit=take_profit,
            )
            db.add(TradeEntity(
                ticker=ticker, company_name=ticker, action="BUY", shares=shares,
                entry_price=price, current_price=price, stop_loss=stop_loss, take_profit=take_profit,
                confidence=decision.score,
                reasoning="; ".join(decision.reasons),
                news_context=" | ".join((ctx["edge"].get("news_headlines") or [])[:3]),
                status="open", sector=theme, entry_at=datetime.utcnow(),
                unrealized_pnl=0.0, source="auto",
                model_metadata={"decision": decision.__dict__, "technicals": tech,
                                "edge_score": ctx["edge"].get("edge_score")},
            ))
            theme_counts[theme] += 1
            opened += 1

        db.commit()
        return {"status": "ok", "opened": opened, "candidates": considered, "regime": regime}

    def _daily_pnl_fraction(self, db: Session, equity: float) -> float:
        today = datetime.utcnow().date()
        realized = sum(
            (t.realized_pnl or 0.0)
            for t in db.query(TradeEntity).filter(TradeEntity.status.in_(["won", "lost", "stopped"])).all()
            if t.exit_at and t.exit_at.date() == today
        )
        unrealized = sum(
            (t.unrealized_pnl or 0.0)
            for t in db.query(TradeEntity).filter(TradeEntity.status == "open").all()
        )
        return (realized + unrealized) / equity if equity else 0.0


def controls_to_dto(c: ControlSettingsEntity):
    from app.schemas.dtos import ControlSettingsDTO

    return ControlSettingsDTO(
        trading_mode=c.trading_mode,
        max_position_size=c.max_position_size,
        max_open_positions=c.max_open_positions,
        min_confidence=c.min_confidence,
        stop_loss_pct=c.stop_loss_pct,
        take_profit_pct=c.take_profit_pct,
        scan_interval_hours=c.scan_interval_hours,
        enabled_sectors=c.enabled_sectors or [],
        agent_paused=c.agent_paused,
    )
