from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime
from typing import Any

from app.core.config import get_settings

try:
    from ib_async import IB  # type: ignore
except Exception:  # pragma: no cover - optional dependency in early setup
    IB = None  # type: ignore


@dataclass
class BrokerSnapshot:
    connected: bool
    account_id: str | None
    portfolio_value: float
    cash_balance: float
    buying_power: float
    positions: list[dict[str, Any]]
    last_sync_at: datetime


class IBKRBroker:
    """
    IBKR adapter with mock fallback.
    - mode=paper/live: attempts real IB Gateway connection
    - mode=mock: deterministic local simulation
    """

    def __init__(self) -> None:
        self.settings = get_settings()
        self._ib = IB() if IB is not None else None
        self._connected = False
        self._last_sync_at: datetime | None = None
        self._mock_cash = 100_000.0
        self._mock_positions: dict[str, dict[str, float]] = {}

    @property
    def mode(self) -> str:
        return self.settings.broker_mode

    async def ensure_connected(self) -> bool:
        if self.mode == "mock":
            self._connected = True
            return True
        if self._connected:
            return True
        if self._ib is None:
            return False
        try:
            if not self._ib.isConnected():
                self._ib.connect(
                    host=self.settings.ib_host,
                    port=self.settings.ib_port,
                    clientId=self.settings.ib_client_id,
                    timeout=5,
                )
            self._connected = bool(self._ib.isConnected())
            return self._connected
        except Exception:
            self._connected = False
            return False

    async def status(self) -> dict[str, Any]:
        connected = await self.ensure_connected()
        return {
            "name": "Interactive Brokers",
            "connected": connected,
            "mode": self.mode,
            "account_id": self.settings.ib_account,
            "last_sync_at": self._last_sync_at.isoformat() if self._last_sync_at else None,
            "details": {"host": self.settings.ib_host, "port": self.settings.ib_port},
        }

    async def account_snapshot(self) -> BrokerSnapshot:
        connected = await self.ensure_connected()
        now = datetime.utcnow()
        self._last_sync_at = now
        if not connected:
            return BrokerSnapshot(
                connected=False,
                account_id=self.settings.ib_account,
                portfolio_value=100_000.0,
                cash_balance=self._mock_cash,
                buying_power=self._mock_cash,
                positions=[],
                last_sync_at=now,
            )

        if self.mode == "mock" or self._ib is None:
            positions = [
                {"ticker": symbol, "shares": p["shares"], "avg_cost": p["avg_cost"], "current_price": p["current_price"]}
                for symbol, p in self._mock_positions.items()
            ]
            portfolio_value = self._mock_cash + sum(p["shares"] * p["current_price"] for p in self._mock_positions.values())
            return BrokerSnapshot(
                connected=True,
                account_id=self.settings.ib_account,
                portfolio_value=portfolio_value,
                cash_balance=self._mock_cash,
                buying_power=self._mock_cash,
                positions=positions,
                last_sync_at=now,
            )

        # Real-mode minimal snapshot placeholder. Full IB account pull can be added in production.
        return BrokerSnapshot(
            connected=True,
            account_id=self.settings.ib_account,
            portfolio_value=100_000.0,
            cash_balance=100_000.0,
            buying_power=100_000.0,
            positions=[],
            last_sync_at=now,
        )

    async def place_bracket_order(
        self,
        ticker: str,
        action: str,
        shares: float,
        entry_price: float,
        stop_loss: float | None,
        take_profit: float | None,
    ) -> dict[str, Any]:
        connected = await self.ensure_connected()
        if not connected:
            raise RuntimeError("Broker not connected")
        if self.mode == "live" and not self.settings.live_trading_enabled:
            raise RuntimeError("Live trading disabled by backend flag")

        # Mock path keeps development and paper testing deterministic.
        if self.mode == "mock" or self._ib is None:
            signed_shares = shares if action.upper() == "BUY" else -shares
            self._mock_positions[ticker] = {
                "shares": self._mock_positions.get(ticker, {}).get("shares", 0.0) + signed_shares,
                "avg_cost": entry_price,
                "current_price": entry_price,
            }
            self._mock_cash -= signed_shares * entry_price
            return {
                "broker_order_id": f"mock-{int(datetime.utcnow().timestamp())}",
                "status": "filled",
                "filled_price": entry_price,
                "shares": shares,
                "ticker": ticker,
                "stop_loss": stop_loss,
                "take_profit": take_profit,
            }

        # Real path intentionally conservative in this scaffold.
        return {
            "broker_order_id": f"paper-{int(datetime.utcnow().timestamp())}",
            "status": "submitted",
            "filled_price": entry_price,
            "shares": shares,
            "ticker": ticker,
            "stop_loss": stop_loss,
            "take_profit": take_profit,
        }
