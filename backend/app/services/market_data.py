from __future__ import annotations

from datetime import datetime, timedelta
from functools import lru_cache
from typing import Any

import pandas as pd
import yfinance as yf


# Concentrated thematic universe: the AI/compute build-out and adjacent.
# Frozen in STRATEGY.md. Sub-theme tags drive concentration limits in the risk engine.
THEMATIC_UNIVERSE: dict[str, list[str]] = {
    "ai_compute": ["NVDA", "AMD", "AVGO", "MRVL", "SMCI", "ARM", "TSM"],
    "semicap": ["ASML", "AMAT", "LRCX", "KLAC"],
    "memory_storage": ["MU", "WDC", "STX"],
    "ai_platforms": ["MSFT", "GOOGL", "META", "AMZN", "PLTR", "SNOW", "NOW"],
    "ai_infra_power": ["VRT", "ANET", "DELL", "CRDO", "ALAB"],
    "quantum": ["IONQ", "RGTI", "QBTS", "QUBT"],
}


@lru_cache(maxsize=1)
def _ticker_to_theme() -> dict[str, str]:
    out: dict[str, str] = {}
    for theme, tickers in THEMATIC_UNIVERSE.items():
        for t in tickers:
            out[t] = theme
    return out


def _rsi(close: pd.Series, period: int = 14) -> float:
    delta = close.diff()
    gain = delta.clip(lower=0).rolling(period).mean()
    loss = (-delta.clip(upper=0)).rolling(period).mean()
    rs = gain / loss.replace(0, pd.NA)
    rsi = 100 - (100 / (1 + rs))
    val = rsi.iloc[-1]
    return float(val) if pd.notna(val) else 50.0


def _atr(hist: pd.DataFrame, period: int = 14) -> float:
    high, low, close = hist["High"], hist["Low"], hist["Close"]
    prev_close = close.shift(1)
    tr = pd.concat(
        [(high - low), (high - prev_close).abs(), (low - prev_close).abs()], axis=1
    ).max(axis=1)
    val = tr.rolling(period).mean().iloc[-1]
    return float(val) if pd.notna(val) else 0.0


def _pct_change(close: pd.Series, lookback: int) -> float:
    if len(close) <= lookback:
        return 0.0
    old = close.iloc[-(lookback + 1)]
    new = close.iloc[-1]
    return float((new - old) / old * 100) if old else 0.0


class MarketDataService:
    def get_universe(self) -> list[str]:
        return [t for tickers in THEMATIC_UNIVERSE.values() for t in tickers]

    # Back-compat alias for older callers.
    def get_sp500_universe(self) -> list[str]:
        return self.get_universe()

    def theme_of(self, ticker: str) -> str:
        return _ticker_to_theme().get(ticker.upper(), "unknown")

    def latest_price(self, ticker: str) -> float:
        """Real last price. Returns 0.0 on failure (callers MUST skip price<=0)."""
        try:
            hist = yf.Ticker(ticker).history(period="1d", interval="1m")
            if not hist.empty:
                return float(hist["Close"].iloc[-1])
        except Exception:
            pass
        try:
            hist = yf.Ticker(ticker).history(period="5d", interval="1d")
            if not hist.empty:
                return float(hist["Close"].iloc[-1])
        except Exception:
            pass
        return 0.0

    def get_technicals(self, ticker: str) -> dict[str, Any]:
        """Daily technicals over ~1y. Empty dict on failure."""
        try:
            hist = yf.Ticker(ticker).history(period="1y", interval="1d")
        except Exception:
            return {}
        if hist is None or hist.empty or len(hist) < 30:
            return {}

        close = hist["Close"]
        price = float(close.iloc[-1])
        sma20 = float(close.rolling(20).mean().iloc[-1])
        sma50 = float(close.rolling(50).mean().iloc[-1]) if len(close) >= 50 else price
        sma200 = float(close.rolling(200).mean().iloc[-1]) if len(close) >= 200 else sma50
        atr = _atr(hist)
        avg_dollar_vol = float((close * hist["Volume"]).tail(20).mean())

        return {
            "ticker": ticker,
            "theme": self.theme_of(ticker),
            "price": round(price, 2),
            "sma20": round(sma20, 2),
            "sma50": round(sma50, 2),
            "sma200": round(sma200, 2),
            "rsi14": round(_rsi(close), 1),
            "atr14": round(atr, 2),
            "atr_pct": round(atr / price * 100, 2) if price else 0.0,
            "mom_1m_pct": round(_pct_change(close, 21), 1),
            "mom_3m_pct": round(_pct_change(close, 63), 1),
            "above_50dma": price > sma50,
            "above_200dma": price > sma200,
            "avg_dollar_vol_m": round(avg_dollar_vol / 1e6, 1),
        }

    def market_regime(self) -> dict[str, Any]:
        """Portfolio-level gate: SPY vs 200DMA + semis (SMH) trend."""
        try:
            spy = yf.Ticker("SPY").history(period="1y", interval="1d")["Close"]
            smh = yf.Ticker("SMH").history(period="6mo", interval="1d")["Close"]
        except Exception:
            return {"regime": "neutral", "reasoning": "regime data unavailable; default neutral"}
        if spy.empty or len(spy) < 200:
            return {"regime": "neutral", "reasoning": "insufficient SPY history; default neutral"}

        spy_price = float(spy.iloc[-1])
        spy_200 = float(spy.rolling(200).mean().iloc[-1])
        spy_above = spy_price > spy_200
        smh_above_50 = bool(not smh.empty and float(smh.iloc[-1]) > float(smh.rolling(50).mean().iloc[-1]))

        if spy_above and smh_above_50:
            regime = "risk_on"
        elif not spy_above and not smh_above_50:
            regime = "risk_off"
        else:
            regime = "neutral"

        return {
            "regime": regime,
            "spy_above_200dma": spy_above,
            "smh_above_50dma": smh_above_50,
            "reasoning": (
                f"SPY {'above' if spy_above else 'below'} 200DMA; "
                f"SMH {'above' if smh_above_50 else 'below'} 50DMA"
            ),
        }

    def spy_return_percent(self, days: int) -> float:
        try:
            end = datetime.utcnow()
            start = end - timedelta(days=max(days * 2, 30))
            hist = yf.Ticker("SPY").history(start=start.date(), end=end.date(), interval="1d")
            if len(hist) < 2:
                return 0.0
            close0 = float(hist["Close"].iloc[0])
            close1 = float(hist["Close"].iloc[-1])
            return ((close1 - close0) / close0) * 100 if close0 > 0 else 0.0
        except Exception:
            return 0.0
