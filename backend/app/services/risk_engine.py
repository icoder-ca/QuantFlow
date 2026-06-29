from __future__ import annotations

from dataclasses import dataclass

from app.core.config import get_settings
from app.schemas.dtos import ControlSettingsDTO


@dataclass
class RiskDecision:
    allowed: bool
    reason: str


class RiskEngine:
    def __init__(self) -> None:
        self.settings = get_settings()

    def validate_order(
        self,
        *,
        action: str,
        confidence: int,
        price: float,
        shares: float,
        current_open_positions: int,
        daily_pnl_fraction: float,
        controls: ControlSettingsDTO,
    ) -> RiskDecision:
        if controls.agent_paused:
            return RiskDecision(False, "Agent paused by settings")
        if action not in {"BUY", "SELL"}:
            return RiskDecision(False, "Only BUY/SELL actions are tradable")
        if confidence < controls.min_confidence:
            return RiskDecision(False, f"Confidence {confidence} below threshold {controls.min_confidence}")
        if current_open_positions >= controls.max_open_positions and action == "BUY":
            return RiskDecision(False, "Max open positions reached")
        notional = price * shares
        if notional > controls.max_position_size:
            return RiskDecision(False, "Order exceeds max position size")
        if daily_pnl_fraction <= -abs(self.settings.max_daily_loss_fraction):
            return RiskDecision(False, "Daily loss circuit breaker triggered")
        return RiskDecision(True, "Risk checks passed")
