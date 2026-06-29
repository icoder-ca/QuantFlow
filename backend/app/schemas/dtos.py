from __future__ import annotations

from datetime import datetime
from typing import Any

from pydantic import BaseModel, Field


class PortfolioSummaryDTO(BaseModel):
    portfolio_value: float
    unrealized_pnl: float
    todays_pnl: float
    all_time_pnl: float
    win_rate: float
    total_trades: int
    trades_won: int
    trades_lost: int
    trades_stopped: int
    open_positions: int
    buying_power: float
    cash_balance: float
    agent_status: str
    last_scan_at: str | None = None
    next_scan_at: str | None = None
    trading_mode: str
    spy_comparison: float | None = None
    alpha: float | None = None
    sharpe_ratio: float | None = None
    max_drawdown: float | None = None
    broker_connected: bool = False
    broker_name: str = "Interactive Brokers"


class TradeDTO(BaseModel):
    id: int
    ticker: str
    company_name: str | None = None
    action: str
    shares: float
    entry_price: float
    exit_price: float | None = None
    current_price: float | None = None
    stop_loss: float | None = None
    take_profit: float | None = None
    confidence: int
    reasoning: str | None = None
    news_context: str | None = None
    status: str
    sector: str | None = None
    entry_at: str
    exit_at: str | None = None
    realized_pnl: float | None = None
    unrealized_pnl: float | None = None
    source: str = "auto"
    model_metadata: dict[str, Any] | None = None


class WatchlistItemDTO(BaseModel):
    id: int
    ticker: str
    company_name: str
    current_price: float
    fair_value: float | None = None
    signal: str
    signal_strength: int
    reasoning: str | None = None
    sector: str
    source: str = "manual"


class PerformancePointDTO(BaseModel):
    date: str
    portfolio_value: float
    spy_value: float


class NewsItemDTO(BaseModel):
    id: int | None = None
    headline: str
    source: str
    timestamp: str | None = None
    relevant_tickers: list[str] | None = None


class AgentResearchDTO(BaseModel):
    market_regime: str
    regime_reasoning: str | None = None
    last_analysis: str | None = None
    news_headlines: list[NewsItemDTO]
    sector_sentiment: dict[str, str]


class ControlSettingsDTO(BaseModel):
    trading_mode: str = "paper"
    max_position_size: float = 10000
    max_open_positions: int = 5
    min_confidence: int = 70
    stop_loss_pct: float = 10
    take_profit_pct: float = 20
    scan_interval_hours: int = 4
    enabled_sectors: list[str] = Field(default_factory=list)
    agent_paused: bool = False


class HealthStatusDTO(BaseModel):
    status: str
    timestamp: str
    version: str | None = None


class BrokerStatusDTO(BaseModel):
    name: str = "Interactive Brokers"
    connected: bool
    mode: str
    account_id: str | None = None
    last_sync_at: str | None = None
    details: dict[str, Any] | None = None


class AlertDTO(BaseModel):
    id: int
    ticker: str
    action: str
    confidence: int
    reasoning: str
    price: float | None = None
    urgency: str = "normal"
    status: str = "queued"
    channel: str = "imessage"
    created_at: str


class WeeklyReportDTO(BaseModel):
    generated_at: str
    period_days: int
    portfolio_return_pct: float
    spy_return_pct: float
    alpha_pct: float
    max_drawdown_pct: float
    notes: str


class ValidationGateDTO(BaseModel):
    generated_at: str
    window_days: int
    paper_alpha_positive: bool
    max_drawdown_ok: bool
    win_rate_stable: bool
    enough_trades: bool
    eligible_for_live: bool
    details: dict[str, float | int | bool | str]


class APIResponse(BaseModel):
    success: bool = True
    data: Any | None = None
    error: str | None = None


def dt_to_iso(value: datetime | None) -> str | None:
    if value is None:
        return None
    return value.isoformat()
