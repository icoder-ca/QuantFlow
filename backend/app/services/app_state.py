from __future__ import annotations

from datetime import datetime, timedelta
from math import sqrt
from statistics import pstdev

from sqlalchemy import desc, func
from sqlalchemy.orm import Session

from app.broker.ibkr import IBKRBroker
from app.models.entities import (
    AlertEntity,
    ControlSettingsEntity,
    NewsItemEntity,
    PerformancePointEntity,
    ResearchSnapshotEntity,
    TradeEntity,
    WatchlistItemEntity,
)
from app.schemas.dtos import (
    AgentResearchDTO,
    AlertDTO,
    BrokerStatusDTO,
    ControlSettingsDTO,
    HealthStatusDTO,
    NewsItemDTO,
    PerformancePointDTO,
    PortfolioSummaryDTO,
    TradeDTO,
    WeeklyReportDTO,
    WatchlistItemDTO,
    dt_to_iso,
)
from app.services.market_data import MarketDataService


class AppStateService:
    def __init__(self) -> None:
        self.broker = IBKRBroker()
        self.market = MarketDataService()
        self.version = "0.1.0"

    def ensure_defaults(self, db: Session) -> None:
        if db.get(ControlSettingsEntity, 1) is None:
            db.add(ControlSettingsEntity(id=1))
        if db.query(ResearchSnapshotEntity).count() == 0:
            db.add(
                ResearchSnapshotEntity(
                    market_regime="sideways",
                    regime_reasoning="Initial placeholder regime.",
                    last_analysis="Agent bootstrap complete.",
                    sector_sentiment={
                        "Technology": "neutral",
                        "Healthcare": "neutral",
                        "Finance": "neutral",
                        "Energy": "neutral",
                        "Consumer": "neutral",
                    },
                )
            )
        db.commit()

    async def health(self) -> HealthStatusDTO:
        return HealthStatusDTO(status="ok", timestamp=datetime.utcnow().isoformat(), version=self.version)

    def get_controls(self, db: Session) -> ControlSettingsDTO:
        self.ensure_defaults(db)
        c = db.get(ControlSettingsEntity, 1)
        assert c is not None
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

    def update_controls(self, db: Session, controls: ControlSettingsDTO) -> ControlSettingsDTO:
        self.ensure_defaults(db)
        entity = db.get(ControlSettingsEntity, 1)
        assert entity is not None
        entity.trading_mode = controls.trading_mode
        entity.max_position_size = controls.max_position_size
        entity.max_open_positions = controls.max_open_positions
        entity.min_confidence = controls.min_confidence
        entity.stop_loss_pct = controls.stop_loss_pct
        entity.take_profit_pct = controls.take_profit_pct
        entity.scan_interval_hours = controls.scan_interval_hours
        entity.enabled_sectors = controls.enabled_sectors
        entity.agent_paused = controls.agent_paused
        db.commit()
        db.refresh(entity)
        return self.get_controls(db)

    async def broker_status(self) -> BrokerStatusDTO:
        status = await self.broker.status()
        return BrokerStatusDTO(**status)

    async def summary(self, db: Session) -> PortfolioSummaryDTO:
        self.ensure_defaults(db)
        controls = self.get_controls(db)
        snapshot = await self.broker.account_snapshot()

        trades = db.query(TradeEntity).all()
        closed = [t for t in trades if t.status in {"won", "lost", "stopped"}]
        open_positions = [t for t in trades if t.status == "open"]
        won = [t for t in closed if t.status == "won"]
        lost = [t for t in closed if t.status == "lost"]
        stopped = [t for t in closed if t.status == "stopped"]

        realized = sum(t.realized_pnl or 0 for t in closed)
        unrealized = sum(t.unrealized_pnl or 0 for t in open_positions)
        total_trades = len(closed)
        win_rate = (len(won) / total_trades * 100) if total_trades else 0.0

        perf = db.query(PerformancePointEntity).order_by(PerformancePointEntity.date.asc()).all()
        alpha, sharpe, max_dd = self._calc_metrics(perf)
        spy_cmp = alpha

        last_run = db.query(TradeEntity.entry_at).order_by(desc(TradeEntity.entry_at)).first()
        next_scan = datetime.utcnow() + timedelta(hours=controls.scan_interval_hours)
        status_label = "paused" if controls.agent_paused else "running"

        return PortfolioSummaryDTO(
            portfolio_value=snapshot.portfolio_value + unrealized,
            unrealized_pnl=unrealized,
            todays_pnl=0.0,
            all_time_pnl=realized + unrealized,
            win_rate=win_rate,
            total_trades=total_trades,
            trades_won=len(won),
            trades_lost=len(lost),
            trades_stopped=len(stopped),
            open_positions=len(open_positions),
            buying_power=snapshot.buying_power,
            cash_balance=snapshot.cash_balance,
            agent_status=status_label,
            last_scan_at=dt_to_iso(last_run[0] if last_run else None),
            next_scan_at=next_scan.isoformat(),
            trading_mode=controls.trading_mode,
            spy_comparison=spy_cmp,
            alpha=alpha,
            sharpe_ratio=sharpe,
            max_drawdown=max_dd,
            broker_connected=snapshot.connected,
        )

    def list_trades(self, db: Session, status: str | None, limit: int) -> list[TradeDTO]:
        q = db.query(TradeEntity).order_by(desc(TradeEntity.entry_at))
        if status:
            q = q.filter(func.lower(TradeEntity.status) == status.lower())
        rows = q.limit(limit).all()
        return [self._trade_to_dto(t) for t in rows]

    def list_positions(self, db: Session) -> list[TradeDTO]:
        rows = db.query(TradeEntity).filter(TradeEntity.status == "open").order_by(desc(TradeEntity.entry_at)).all()
        return [self._trade_to_dto(t) for t in rows]

    def research(self, db: Session) -> AgentResearchDTO:
        self.ensure_defaults(db)
        snap = db.query(ResearchSnapshotEntity).order_by(desc(ResearchSnapshotEntity.created_at)).first()
        news_rows = db.query(NewsItemEntity).order_by(desc(NewsItemEntity.timestamp)).limit(25).all()
        return AgentResearchDTO(
            market_regime=snap.market_regime if snap else "sideways",
            regime_reasoning=snap.regime_reasoning if snap else None,
            last_analysis=snap.last_analysis if snap else None,
            news_headlines=[
                NewsItemDTO(
                    id=n.id,
                    headline=n.headline,
                    source=n.source,
                    timestamp=dt_to_iso(n.timestamp),
                    relevant_tickers=n.relevant_tickers,
                )
                for n in news_rows
            ],
            sector_sentiment=snap.sector_sentiment if snap else {},
        )

    def list_watchlist(self, db: Session) -> list[WatchlistItemDTO]:
        rows = db.query(WatchlistItemEntity).order_by(desc(WatchlistItemEntity.updated_at)).all()
        return [
            WatchlistItemDTO(
                id=w.id,
                ticker=w.ticker,
                company_name=w.company_name,
                current_price=w.current_price,
                fair_value=w.fair_value,
                signal=w.signal,
                signal_strength=w.signal_strength,
                reasoning=w.reasoning,
                sector=w.sector,
                source=w.source,
            )
            for w in rows
        ]

    def upsert_watchlist_item(
        self,
        db: Session,
        *,
        ticker: str,
        company_name: str | None = None,
        sector: str = "Unknown",
    ) -> WatchlistItemDTO:
        item = db.query(WatchlistItemEntity).filter(WatchlistItemEntity.ticker == ticker.upper()).first()
        price = self.market.latest_price(ticker.upper())
        if item is None:
            item = WatchlistItemEntity(
                ticker=ticker.upper(),
                company_name=company_name or ticker.upper(),
                current_price=price,
                fair_value=None,
                signal="hold",
                signal_strength=1,
                reasoning="Added manually",
                sector=sector,
                source="manual",
            )
            db.add(item)
        else:
            item.current_price = price
            if company_name:
                item.company_name = company_name
            item.sector = sector or item.sector
        db.commit()
        db.refresh(item)
        return WatchlistItemDTO(
            id=item.id,
            ticker=item.ticker,
            company_name=item.company_name,
            current_price=item.current_price,
            fair_value=item.fair_value,
            signal=item.signal,
            signal_strength=item.signal_strength,
            reasoning=item.reasoning,
            sector=item.sector,
            source=item.source,
        )

    def delete_watchlist_item(self, db: Session, ticker: str) -> bool:
        item = db.query(WatchlistItemEntity).filter(WatchlistItemEntity.ticker == ticker.upper()).first()
        if item is None:
            return False
        db.delete(item)
        db.commit()
        return True

    def performance(self, db: Session, period: str) -> list[PerformancePointDTO]:
        days = {"1W": 7, "1M": 30, "3M": 90, "ALL": 3650}.get(period.upper(), 3650)
        cutoff = datetime.utcnow() - timedelta(days=days)
        rows = (
            db.query(PerformancePointEntity)
            .filter(PerformancePointEntity.date >= cutoff)
            .order_by(PerformancePointEntity.date.asc())
            .all()
        )
        return [PerformancePointDTO(date=dt_to_iso(r.date) or "", portfolio_value=r.portfolio_value, spy_value=r.spy_value) for r in rows]

    def reset_paper(self, db: Session) -> None:
        db.query(TradeEntity).delete()
        db.query(PerformancePointEntity).delete()
        db.query(AlertEntity).delete()
        db.commit()

    def list_alerts(self, db: Session, limit: int = 100) -> list[AlertDTO]:
        rows = db.query(AlertEntity).order_by(desc(AlertEntity.created_at)).limit(limit).all()
        return [
            AlertDTO(
                id=a.id,
                ticker=a.ticker,
                action=a.action,
                confidence=a.confidence,
                reasoning=a.reasoning,
                price=a.price,
                urgency=a.urgency,
                status=a.status,
                channel=a.channel,
                created_at=dt_to_iso(a.created_at) or "",
            )
            for a in rows
        ]

    def weekly_report(self, db: Session) -> WeeklyReportDTO:
        points = (
            db.query(PerformancePointEntity)
            .filter(PerformancePointEntity.date >= datetime.utcnow() - timedelta(days=7))
            .order_by(PerformancePointEntity.date.asc())
            .all()
        )
        if len(points) < 2:
            return WeeklyReportDTO(
                generated_at=datetime.utcnow().isoformat(),
                period_days=7,
                portfolio_return_pct=0,
                spy_return_pct=0,
                alpha_pct=0,
                max_drawdown_pct=0,
                notes="Insufficient data for weekly report.",
            )
        p0, p1 = points[0].portfolio_value, points[-1].portfolio_value
        s0, s1 = points[0].spy_value, points[-1].spy_value
        pr = ((p1 - p0) / p0 * 100) if p0 else 0
        sr = ((s1 - s0) / s0 * 100) if s0 else 0
        max_dd = self._calc_drawdown([p.portfolio_value for p in points])
        return WeeklyReportDTO(
            generated_at=datetime.utcnow().isoformat(),
            period_days=7,
            portfolio_return_pct=pr,
            spy_return_pct=sr,
            alpha_pct=pr - sr,
            max_drawdown_pct=max_dd,
            notes="Generated from stored performance points.",
        )

    def _trade_to_dto(self, t: TradeEntity) -> TradeDTO:
        return TradeDTO(
            id=t.id,
            ticker=t.ticker,
            company_name=t.company_name,
            action=t.action,
            shares=t.shares,
            entry_price=t.entry_price,
            exit_price=t.exit_price,
            current_price=t.current_price,
            stop_loss=t.stop_loss,
            take_profit=t.take_profit,
            confidence=t.confidence,
            reasoning=t.reasoning,
            news_context=t.news_context,
            status=t.status,
            sector=t.sector,
            entry_at=dt_to_iso(t.entry_at) or "",
            exit_at=dt_to_iso(t.exit_at),
            realized_pnl=t.realized_pnl,
            unrealized_pnl=t.unrealized_pnl,
            source=t.source,
            model_metadata=t.model_metadata,
        )

    def _calc_metrics(self, points: list[PerformancePointEntity]) -> tuple[float, float, float]:
        if len(points) < 2:
            return (0.0, 0.0, 0.0)
        p_returns = []
        s_returns = []
        for prev, cur in zip(points[:-1], points[1:]):
            if prev.portfolio_value > 0 and prev.spy_value > 0:
                p_returns.append((cur.portfolio_value - prev.portfolio_value) / prev.portfolio_value)
                s_returns.append((cur.spy_value - prev.spy_value) / prev.spy_value)
        if not p_returns:
            return (0.0, 0.0, 0.0)
        p_avg = sum(p_returns) / len(p_returns)
        s_avg = sum(s_returns) / len(s_returns)
        alpha = (p_avg - s_avg) * 252 * 100
        vol = pstdev(p_returns) if len(p_returns) > 1 else 0.0
        sharpe = (p_avg * 252 / (vol * sqrt(252))) if vol > 0 else 0.0
        max_dd = self._calc_drawdown([p.portfolio_value for p in points])
        return (alpha, sharpe, max_dd)

    def _calc_drawdown(self, values: list[float]) -> float:
        if not values:
            return 0.0
        peak = values[0]
        max_drawdown = 0.0
        for v in values:
            peak = max(peak, v)
            dd = ((v - peak) / peak) * 100 if peak else 0.0
            max_drawdown = min(max_drawdown, dd)
        return abs(max_drawdown)
