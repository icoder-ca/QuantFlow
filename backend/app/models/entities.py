from __future__ import annotations

from datetime import datetime
from typing import Any

from sqlalchemy import JSON, Boolean, DateTime, Float, Integer, String, Text
from sqlalchemy.orm import Mapped, mapped_column

from app.db.session import Base


class TimestampMixin:
    created_at: Mapped[datetime] = mapped_column(DateTime, default=datetime.utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)


class ControlSettingsEntity(Base, TimestampMixin):
    __tablename__ = "control_settings"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, default=1)
    trading_mode: Mapped[str] = mapped_column(String(16), default="paper")
    max_position_size: Mapped[float] = mapped_column(Float, default=250.0)
    max_open_positions: Mapped[int] = mapped_column(Integer, default=4)
    min_confidence: Mapped[int] = mapped_column(Integer, default=50)
    stop_loss_pct: Mapped[float] = mapped_column(Float, default=12.0)
    take_profit_pct: Mapped[float] = mapped_column(Float, default=25.0)
    scan_interval_hours: Mapped[int] = mapped_column(Integer, default=4)
    enabled_sectors: Mapped[list[str]] = mapped_column(JSON, default=list)
    agent_paused: Mapped[bool] = mapped_column(Boolean, default=False)


class TradeEntity(Base, TimestampMixin):
    __tablename__ = "trades"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    ticker: Mapped[str] = mapped_column(String(12), index=True)
    company_name: Mapped[str | None] = mapped_column(String(255), nullable=True)
    action: Mapped[str] = mapped_column(String(8))
    shares: Mapped[float] = mapped_column(Float)
    entry_price: Mapped[float] = mapped_column(Float)
    exit_price: Mapped[float | None] = mapped_column(Float, nullable=True)
    current_price: Mapped[float | None] = mapped_column(Float, nullable=True)
    stop_loss: Mapped[float | None] = mapped_column(Float, nullable=True)
    take_profit: Mapped[float | None] = mapped_column(Float, nullable=True)
    confidence: Mapped[int] = mapped_column(Integer, default=70)
    reasoning: Mapped[str | None] = mapped_column(Text, nullable=True)
    news_context: Mapped[str | None] = mapped_column(Text, nullable=True)
    status: Mapped[str] = mapped_column(String(16), default="open", index=True)
    sector: Mapped[str | None] = mapped_column(String(64), nullable=True)
    entry_at: Mapped[datetime] = mapped_column(DateTime, default=datetime.utcnow)
    exit_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    realized_pnl: Mapped[float | None] = mapped_column(Float, nullable=True)
    unrealized_pnl: Mapped[float | None] = mapped_column(Float, nullable=True)
    source: Mapped[str] = mapped_column(String(32), default="auto")
    model_metadata: Mapped[dict[str, Any] | None] = mapped_column(JSON, nullable=True)


class WatchlistItemEntity(Base, TimestampMixin):
    __tablename__ = "watchlist_items"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    ticker: Mapped[str] = mapped_column(String(12), index=True)
    company_name: Mapped[str] = mapped_column(String(255))
    current_price: Mapped[float] = mapped_column(Float)
    fair_value: Mapped[float | None] = mapped_column(Float, nullable=True)
    signal: Mapped[str] = mapped_column(String(16), default="hold")
    signal_strength: Mapped[int] = mapped_column(Integer, default=0)
    reasoning: Mapped[str | None] = mapped_column(Text, nullable=True)
    sector: Mapped[str] = mapped_column(String(64), default="Unknown")
    source: Mapped[str] = mapped_column(String(32), default="manual")


class NewsItemEntity(Base, TimestampMixin):
    __tablename__ = "news_items"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    headline: Mapped[str] = mapped_column(Text)
    source: Mapped[str] = mapped_column(String(100))
    timestamp: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    relevant_tickers: Mapped[list[str] | None] = mapped_column(JSON, nullable=True)


class ResearchSnapshotEntity(Base, TimestampMixin):
    __tablename__ = "research_snapshots"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    market_regime: Mapped[str] = mapped_column(String(16), default="sideways")
    regime_reasoning: Mapped[str | None] = mapped_column(Text, nullable=True)
    last_analysis: Mapped[str | None] = mapped_column(Text, nullable=True)
    sector_sentiment: Mapped[dict[str, str]] = mapped_column(JSON, default=dict)


class PerformancePointEntity(Base):
    __tablename__ = "performance_points"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    date: Mapped[datetime] = mapped_column(DateTime, index=True)
    portfolio_value: Mapped[float] = mapped_column(Float)
    spy_value: Mapped[float] = mapped_column(Float)


class AgentRunEntity(Base):
    __tablename__ = "agent_runs"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    mode: Mapped[str] = mapped_column(String(16), index=True)
    started_at: Mapped[datetime] = mapped_column(DateTime, default=datetime.utcnow)
    completed_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    status: Mapped[str] = mapped_column(String(16), default="running")
    details: Mapped[dict[str, Any] | None] = mapped_column(JSON, nullable=True)


class AlertEntity(Base, TimestampMixin):
    __tablename__ = "alerts"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    ticker: Mapped[str] = mapped_column(String(12), index=True)
    action: Mapped[str] = mapped_column(String(8))
    confidence: Mapped[int] = mapped_column(Integer)
    reasoning: Mapped[str] = mapped_column(Text)
    price: Mapped[float | None] = mapped_column(Float, nullable=True)
    urgency: Mapped[str] = mapped_column(String(16), default="normal")
    status: Mapped[str] = mapped_column(String(16), default="queued")
    channel: Mapped[str] = mapped_column(String(32), default="imessage")
