from __future__ import annotations

from datetime import datetime, timedelta

from sqlalchemy.orm import Session

from app.models.entities import PerformancePointEntity, TradeEntity
from app.schemas.dtos import ValidationGateDTO


class ValidationService:
    def evaluate_live_gate(self, db: Session, window_days: int = 90) -> ValidationGateDTO:
        cutoff = datetime.utcnow() - timedelta(days=window_days)
        points = (
            db.query(PerformancePointEntity)
            .filter(PerformancePointEntity.date >= cutoff)
            .order_by(PerformancePointEntity.date.asc())
            .all()
        )
        closed_trades = (
            db.query(TradeEntity)
            .filter(TradeEntity.entry_at >= cutoff)
            .filter(TradeEntity.status.in_(["won", "lost", "stopped"]))
            .all()
        )

        alpha = 0.0
        drawdown = 0.0
        if len(points) >= 2:
            p0, p1 = points[0].portfolio_value, points[-1].portfolio_value
            s0, s1 = points[0].spy_value, points[-1].spy_value
            pr = ((p1 - p0) / p0 * 100) if p0 else 0
            sr = ((s1 - s0) / s0 * 100) if s0 else 0
            alpha = pr - sr
            peak = points[0].portfolio_value
            max_dd = 0.0
            for p in points:
                peak = max(peak, p.portfolio_value)
                dd = ((p.portfolio_value - peak) / peak * 100) if peak else 0
                max_dd = min(max_dd, dd)
            drawdown = abs(max_dd)

        total = len(closed_trades)
        wins = len([t for t in closed_trades if t.status == "won"])
        win_rate = (wins / total * 100) if total else 0

        paper_alpha_positive = alpha > 0
        max_drawdown_ok = drawdown < 15
        enough_trades = total >= 20
        win_rate_stable = 45 <= win_rate <= 80 if total else False
        eligible = paper_alpha_positive and max_drawdown_ok and enough_trades and win_rate_stable

        return ValidationGateDTO(
            generated_at=datetime.utcnow().isoformat(),
            window_days=window_days,
            paper_alpha_positive=paper_alpha_positive,
            max_drawdown_ok=max_drawdown_ok,
            win_rate_stable=win_rate_stable,
            enough_trades=enough_trades,
            eligible_for_live=eligible,
            details={
                "alpha_pct": alpha,
                "max_drawdown_pct": drawdown,
                "trade_count": total,
                "win_rate_pct": win_rate,
            },
        )
