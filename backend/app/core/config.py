from functools import lru_cache
from typing import Literal

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    app_name: str = "QuantFlow API"
    environment: Literal["dev", "staging", "prod"] = "dev"
    api_secret: str = Field(default="your-secret-key-here", alias="API_SECRET")
    database_url: str = Field(default="sqlite:///./quantflow.db", alias="DATABASE_URL")
    timezone: str = "America/Chicago"

    broker_mode: Literal["paper", "live", "mock"] = "paper"
    ib_host: str = "127.0.0.1"
    ib_port: int = 7497
    ib_client_id: int = 991
    ib_account: str | None = None
    live_trading_enabled: bool = False

    auto_scan_interval_hours: int = 4
    manual_scan_times_utc: str = "13:30,18:00"
    # Sizing/risk frozen in STRATEGY.md for $10k paper / swing horizon.
    max_position_fraction: float = 0.22
    max_daily_loss_fraction: float = 0.08
    max_open_positions_default: int = 4
    # In rules-mode, "confidence" is the strategy engine's composite score (0-100).
    # 50 = momentum-only setup; 75+ = insider-confirmed. See app/services/strategy.py.
    min_confidence_default: int = 50
    manual_confidence_threshold: int = 85

    anthropic_api_key: str | None = None
    openai_api_key: str | None = None
    openai_model: str = "gpt-4o-mini"
    claude_model: str = "claude-opus-4-7"

    n8n_webhook_url: str | None = None


@lru_cache
def get_settings() -> Settings:
    return Settings()
