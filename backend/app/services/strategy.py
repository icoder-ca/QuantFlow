"""Deterministic strategy engine — QuantFlow's actual decision-maker.

The trade decision comes from explicit, testable rules, NOT from an LLM. This is what
makes the strategy backtestable and honestly validatable (see STRATEGY.md). An LLM, if
configured, only narrates these decisions in English — it never overrides them.

Inputs are the real signals already produced elsewhere:
  - technicals: from MarketDataService.get_technicals()
  - edge:       from EdgeService.signals_for()  (insider Form 4, 8-K, news)
  - regime:     from MarketDataService.market_regime()

Output is a Decision: signal (BUY/HOLD), score (0-100), and human-readable reasons.
"""
from __future__ import annotations

from dataclasses import dataclass, field

# --- frozen thresholds (mirror STRATEGY.md §4/§5) ---
BUY_THRESHOLD = 50          # composite score required to consider a long
MIN_DOLLAR_VOL_M = 5.0      # avg daily $ volume (millions) — liquidity floor
RSI_OVERBOUGHT = 78.0
RSI_OVERSOLD = 35.0


@dataclass
class Decision:
    ticker: str
    signal: str            # "BUY" or "HOLD"
    score: int             # 0-100 composite; also used as confidence
    reasons: list[str] = field(default_factory=list)
    blocks: list[str] = field(default_factory=list)  # why it's NOT a buy


def evaluate(ticker: str, technicals: dict, edge: dict, regime: dict) -> Decision:
    reasons: list[str] = []
    blocks: list[str] = []
    score = 0.0

    t = technicals or {}
    e = edge or {}
    insider = e.get("insider", {}) or {}

    price = float(t.get("price", 0) or 0)
    if price <= 0 or not t:
        return Decision(ticker, "HOLD", 0, blocks=["no price/technicals"])

    # ---- hard gates (any failure => HOLD regardless of score) ----
    if regime.get("regime") == "risk_off":
        blocks.append("regime risk_off")
    if not t.get("above_50dma"):
        blocks.append("below 50DMA (no uptrend)")
    if float(t.get("mom_3m_pct", 0)) <= 0:
        blocks.append("negative 3m momentum")
    if float(t.get("avg_dollar_vol_m", 0)) < MIN_DOLLAR_VOL_M:
        blocks.append("illiquid")
    if float(t.get("rsi14", 50)) >= RSI_OVERBOUGHT:
        blocks.append(f"overbought RSI {t.get('rsi14')}")

    # ---- momentum component ----
    if t.get("above_200dma"):
        score += 15; reasons.append("above 200DMA (long-term uptrend)")
    if t.get("above_50dma"):
        score += 10; reasons.append("above 50DMA")
    mom3 = float(t.get("mom_3m_pct", 0))
    if mom3 > 0:
        score += min(15, mom3); reasons.append(f"+{mom3:.0f}% 3m momentum")
    if float(t.get("mom_1m_pct", 0)) > 0:
        score += 5

    # ---- primary-source edge component (the differentiator) ----
    if insider.get("cluster_buy"):
        score += 25
        reasons.append(f"insider CLUSTER BUY (${insider.get('net_value_usd', 0):,.0f} net)")
    elif insider.get("buy_count", 0) > insider.get("sell_count", 0):
        score += 10; reasons.append("net insider buying")
    elif insider.get("sell_count", 0) > insider.get("buy_count", 0) + 1:
        score -= 20; reasons.append("heavy insider selling (penalty)")

    if e.get("recent_8k"):
        score += 5; reasons.append(f"recent 8-K {e.get('recent_8k')}")
    if e.get("news_headlines"):
        score += 5

    # ---- mild contrarian nudge ----
    rsi = float(t.get("rsi14", 50))
    if rsi <= RSI_OVERSOLD:
        score += 5; reasons.append(f"oversold RSI {rsi:.0f} (not chasing)")

    score = max(0.0, min(100.0, score))
    signal = "BUY" if (score >= BUY_THRESHOLD and not blocks) else "HOLD"
    return Decision(ticker, signal, int(round(score)), reasons=reasons, blocks=blocks)
