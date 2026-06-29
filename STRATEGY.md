# QuantFlow — Locked Strategy

> **READ THIS BEFORE CHANGING ANY TRADING PARAMETER, PROMPT, OR FILTER.**
>
> The #1 failure mode of past sessions is reacting to a few bad trades by
> retuning knobs, which resets the experiment every time. **Do not do this.**
> The strategy below is frozen for a fixed evaluation window. Evaluate on
> resolved-trade data (15+ closed trades), not on vibes or a 2-day dip.

Last frozen: 2026-05-31.

---

## 1. The edge (state it in one sentence)

**QuantFlow's edge is not speed or exotic data — it is the systematic, machine-scale
reading of free *primary sources* (SEC Form 4 insider cluster-buys, 8-K material
events) combined with thematic momentum in the AI/compute build-out, a regime
filter, and unemotional risk discipline — held over days-to-weeks, a horizon that
neither HFT speed nor fund redemption pressure can compete on.**

Why each leg is real and retail-accessible:
- **Insider cluster-buying (Form 4, code "P")** is one of the best-documented public
  anomalies. It is free on EDGAR and underexploited because most retail watches
  headlines, not filings. Multiple insiders buying open-market is a high-signal event.
- **8-K velocity**: reading the full filing within minutes of posting, before the
  CNBC narrative forms.
- **Thematic momentum**: the AI/compute capex cycle is a multi-year secular trend;
  we ride relative strength inside it rather than predicting tops.
- **Time-horizon arbitrage**: we have no quarterly redemption pressure, so we can
  hold through volatility that forces funds out.

If a proposed change does not strengthen one of these legs, it is scope creep.

---

## 2. Mandate (frozen)

| Parameter | Value | Reason |
|---|---|---|
| Starting capital | $10,000 (paper first) | Realistic paper sizing; scale only after validation |
| Risk mandate | Controlled growth | Explicit drawdown limits and circuit breakers |
| Holding horizon | 3–20 trading days (swing) | Speed-irrelevant zone; where the edge works |
| Mode | **PAPER** until live gate passes | Non-negotiable |

---

## 3. Universe (frozen)

Concentrated thematic book — AI compute build-out and adjacent. Defined in
`app/services/market_data.py::THEMATIC_UNIVERSE`. Sub-themes:
`ai_compute`, `semicap`, `memory_storage`, `ai_platforms`, `ai_infra_power`, `quantum`.

**Quantum is capped** (see §5) — pure-play quantum names (IONQ, RGTI, QBTS, QUBT)
are speculative story stocks. They are allowed for asymmetric upside but hard-capped
so a blowup cannot sink the book.

Do not trade outside this universe. Adding/removing names is a strategy change —
log it here with a date and reason.

---

## 4. Signal stack — trade only when layers align

A long candidate must clear, in order:

1. **Regime gate** (portfolio-level): new longs allowed only when regime is
   `risk_on` or `neutral`. In `risk_off`, no new longs; manage existing only.
   Regime = SPY vs its 200-day MA + SMH (semis ETF) trend. See `market_data.py::market_regime`.
2. **Thematic momentum**: name must show positive relative strength
   (price > 50-day MA, positive 3-month momentum) OR a fresh hard catalyst.
3. **Primary-source catalyst / confirmation**: insider net-buying (Form 4 "P"
   cluster) within 90 days, and/or a recent 8-K, and/or material news. This is the
   differentiating layer — a momentum name *with* insider buying ranks above one without.
4. **Risk profile**: clear ATR-based invalidation, liquidity (avg dollar volume
   sufficient for fractional entry), not already over-concentrated by sub-theme.

If fewer than 3 of layers 1–4 align, **default to no-trade.**

---

## 5. Position & portfolio limits (frozen)

| Limit | Value |
|---|---|
| Max concurrent positions | 4 |
| Target position size | ~22% of equity (equal-weight, fractional shares) |
| Hard max per position | 25% of equity |
| Cash buffer (target) | ~10% |
| Max positions in `quantum` sub-theme | **1** (speculative cap) |
| Max positions in any single sub-theme | 2 |
| Per-position stop | max(1.5 × ATR below entry, −12%) |
| Per-position take-profit | +25% or trailing after +15% |
| Daily-loss circuit breaker | −8% portfolio in a day → halt new entries |
| Min model confidence to trade | 72 (Opus adjudication) |
| Manual-researcher alert threshold | 85 |

Fractional shares are used at the $10k paper scale — a single share of some names exceeds 22%
of equity. Sizing is by **dollar notional**, not share count.

---

## 6. Decision engine (frozen) — RULES, not an LLM

**The trade decision is made by a deterministic rules engine** (`app/services/strategy.py`),
not by a language model. This is deliberate: rules are reproducible and therefore
**backtestable**, which is the only honest way to know whether the strategy beats SPY
before risking money. An LLM is *optional* and only narrates decisions in plain English
(iMessage briefs) — it never overrides the rules.

- `strategy.evaluate()` scores each name 0–100 from momentum + insider Form-4 buying +
  catalyst + risk filters, applies hard gates (regime, trend, liquidity, overbought),
  and emits BUY/HOLD with reasons.
- **Composite score IS the confidence.** 50 = momentum-only setup; ~75+ = insider-confirmed
  conviction. Raise `MIN_CONFIDENCE` to trade only insider-confirmed names.
- **LLM for narration only**: drop Anthropic (cost). Use a free local model (Ollama /
  Qwen on the Mac Mini) or DeepSeek (cheap, OpenAI-compatible) purely for writeups.
  Never wire the LLM back into the BUY/HOLD decision.

## 6b. Validate before risking money (the actual job)

Before any real capital: **backtest the rules engine over 3–5 years** with realistic
costs and compare to SPY (beta-adjusted, §7). If it doesn't beat SPY in backtest, it
won't live — fix or kill it for free. Backtest → paper (§8 gate) → tiny real money.

---

## 7. Benchmark — judge honestly

Beating SPY on *raw return* in a bull market is just beta, not skill. Track:
- **Beta-adjusted alpha**: regress portfolio returns on SPY; only positive α counts.
- **Sharpe** (risk-adjusted), **max drawdown**, **expectancy** (not just win-rate).
- **Net of costs**: this book trades; SPY buy-and-hold does not. The bar is
  "beat SPY *net of commissions, slippage, and short-term-gains tax drag*."

---

## 8. Live-readiness gate (frozen)

Stay paper until ALL hold over the evaluation window:
1. Beta-adjusted alpha positive and durable.
2. Max drawdown within mandate.
3. Win/loss behavior stable (not one lucky trade).
4. **≥ 15 closed trades** (enough sample to mean something).

If any criterion degrades materially after going live → revert to paper.

---

## 9. Change log

- 2026-05-31 — Initial freeze. Repositioned from generic S&P-500 rotation to a
  concentrated AI/compute thematic book with a primary-source (EDGAR) data edge,
  sized for $10k paper / swing horizon.
