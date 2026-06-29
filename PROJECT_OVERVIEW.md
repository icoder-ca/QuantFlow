# QuantFlow  - Technical Project Overview

QuantFlow is a systematic trading research platform that combines deterministic rules, SEC primary-source intelligence, market-regime filtering, and LLM-assisted adjudication. The system targets IBKR paper trading first and evaluates whether a concentrated thematic swing strategy can outperform the S&P 500 on a risk-adjusted basis before live deployment.

This document is employer-facing and technical. It describes architecture and engineering decisions without personal financial context.

---

## System Architecture

```text
┌─────────────────────────────────────────────────────────────┐
│                     iOS SwiftUI Client                       │
│  Dashboard | Trades | Research | Performance | Settings    │
└───────────────────────────┬─────────────────────────────────┘
                            │ HTTPS + X-API-Secret
┌───────────────────────────▼─────────────────────────────────┐
│                   FastAPI Backend (Python)                   │
│  ┌─────────────┐  ┌──────────────┐  ┌───────────────────┐  │
│  │ APScheduler │  │  REST Routes │  │  SQLAlchemy + DB  │  │
│  └──────┬──────┘  └──────────────┘  └───────────────────┘  │
│         │                                                    │
│  ┌──────▼──────────────────────────────────────────────────┐ │
│  │                   Agent Layer                            │ │
│  │  AutoTradingAgent          ManualResearchAgent           │ │
│  └──────┬───────────────────────────────┬──────────────────┘ │
│         │                               │                    │
│  ┌──────▼──────────┐            ┌───────▼────────┐          │
│  │ Decision Stack  │            │ AlertService   │          │
│  │ strategy.py     │            │ → n8n webhook  │          │
│  │ edge.py         │            └────────────────┘          │
│  │ market_data.py  │                                        │
│  │ risk_engine.py  │                                        │
│  │ llm_service.py  │                                        │
│  └──────┬──────────┘                                        │
│         │                                                    │
│  ┌──────▼──────────┐                                        │
│  │  IBKRBroker     │◄── IB Gateway (paper/live)             │
│  └─────────────────┘                                        │
└─────────────────────────────────────────────────────────────┘
```

---

## Component Responsibilities

| Component | Responsibility |
|---|---|
| `market_data.py` | Thematic universe, yfinance technicals, SPY/SMH regime detection |
| `edge.py` | SEC EDGAR Form 4 parsing, 8-K detection, news RSS, edge score |
| `strategy.py` | Deterministic composite scoring, hard gates, BUY/HOLD signal |
| `risk_engine.py` | Position limits, confidence floor, daily-loss circuit breaker |
| `llm_service.py` | Candidate screening and Claude final adjudication (hybrid path) |
| `auto_agent.py` | Auto trade loop: regime → score → risk → IBKR execute |
| `manual_researcher.py` | Watchlist analysis and high-conviction alert queueing |
| `benchmark.py` | Daily performance points vs SPY |
| `validation.py` | Paper-to-live readiness gate evaluation |
| `TradingSession` (iOS) | Observable state, auto-refresh, API orchestration |

---

## Data Flow

### Auto trade cycle

1. Scheduler triggers `AutoTradingAgent.run()`
2. Fetch market regime (SPY 200DMA + SMH trend)
3. Check portfolio daily P&L against circuit breaker
4. For each ticker in thematic universe:
   - Pull yfinance technicals
   - Pull EDGAR/news edge signals
   - Run `strategy.evaluate()` → composite score + hard gates
5. Rank BUY candidates by score
6. Apply concentration limits (sub-theme, quantum cap)
7. Validate each order through `RiskEngine`
8. Submit bracket order via IBKR adapter
9. Persist trade with reason codes and metadata
10. Append benchmark snapshot

### Manual research cycle

1. Scheduler triggers `ManualResearchAgent.run()`
2. Load manual watchlist
3. Analyze each name (LLM when configured)
4. Queue alert if confidence exceeds threshold
5. Dispatch to n8n webhook for notification transport

### iOS data flow

1. `TradingSession` polls backend endpoints (30s auto-refresh)
2. Views bind to published state (`summary`, `trades`, `research`, etc.)
3. Settings changes PATCH `/control` with Keychain-stored credentials

---

## Decision Cycle

```text
Universe filter (thematic only)
    → Regime gate (risk_off blocks new longs)
    → Technical prefilter (50DMA + 3m momentum)
    → Edge enrichment (Form 4, 8-K, news)
    → Deterministic composite score (0–100)
    → [Planned] LLM research screen (DeepSeek)
    → [Planned] Claude final adjudication
    → [Planned] Unanimity check (both BUY required)
    → Risk engine validation
    → IBKR execution or skip with reason code
```

**Current implementation:** deterministic scoring and risk validation are live in `auto_agent.py`. Full hybrid LLM unanimity is on the roadmap (see `STRATEGY.md`).

---

## Model Routing

| Stage | Model | Role |
|---|---|---|
| Rules engine | None (deterministic) | Hard gates, composite score, backtestable backbone |
| Research screen | DeepSeek (planned) / OpenAI-compatible (exists) | Rank candidates, narrative extraction |
| Final adjudication | Claude Opus-tier | Structured BUY/SELL/HOLD with confidence and invalidation |
| Narration fallback | Deterministic reasons | System remains functional without API keys |

**Unanimity rule (spec):** trade executes only when rules score ≥ 50, research model = BUY, Claude = BUY, and Claude confidence ≥ 72. Disagreement defaults to HOLD and is logged as `split`.

---

## Trade Lifecycle

| State | Description |
|---|---|
| Candidate | Passed universe and regime filters |
| Scored | Composite score computed with reason codes |
| Validated | Risk engine approved sizing and limits |
| Open | Executed via IBKR, bracket stops set |
| Won / Lost / Stopped | Closed with realized P&L |
| Skipped | Logged with explicit block reason |

**Exit rules (spec):** re-check invalidation each cycle, trail ATR stop after +15%, hard max hold ~20 trading days, exit dead-money positions within swing window.

---

## Risk Engine

Implemented checks in `risk_engine.py`:
- Agent paused flag
- Action type (BUY/SELL only)
- Confidence vs `min_confidence` threshold
- Max open positions
- Max position notional
- Daily-loss circuit breaker (`max_daily_loss_fraction`, default 8%)

Portfolio-level checks in `auto_agent.py`:
- Regime `risk_off` blocks new longs
- Sub-theme concentration (max 2 per theme, max 1 quantum)
- ATR-based stop distance and take-profit framing

---

## Logging and Observability

| Artifact | Contents |
|---|---|
| `trade-log` (DB) | Executions and skips with reason codes |
| `model_metadata` on trades | Decision dict, technicals, edge score |
| API `/summary` | Portfolio state, alpha, Sharpe, drawdown |
| API `/reports/validation` | Live-readiness gate checklist |
| API `/reports/weekly` | Rolling performance vs SPY |
| API `/alerts` | Manual researcher alert history |

**Planned:** structured disagreement logging (`split` events), skip reason aggregation dashboard, backtest attribution separating rules eligibility from LLM overlay.

---

## iOS Application

Five-tab SwiftUI app (iOS 26 target):
- **Dashboard**  - dual-agent segmented view (Auto Trader / Manual Research)
- **Trades**  - filterable history with source badges
- **Research**  - regime, watchlist, alerts
- **Performance**  - vs SPY chart, validation gate, weekly report
- **Settings**  - controls, broker status, connection test, paper readiness

Design system: adaptive light/dark, glass cards, brand gradient backdrop (`QuantFlowTheme.swift`).

---

## Deployment Topology

**Preferred (spec):**
- Mac Mini: IB Gateway, backend, n8n, notification transport
- Optional Fly.io: API + Postgres for remote iOS access
- Secure tunnel between cloud API and local broker stack

**Constraint:** broker connectivity and notification delivery should remain anchored to the local runtime, not a stateless cloud container.

---

## Validation Framework

| Phase | Method |
|---|---|
| Backtest | 3–5 years, point-in-time Form 4 dates, realistic costs (planned) |
| Paper | $10,000 IBKR paper account, full agent cycle |
| Gate | Beta-adjusted alpha, drawdown, stability, ≥15 closed trades |
| Live slice | Small capital only after gate passes |
| Scale | Incremental, evidence-driven |

---

## Future Work

1. Integrate DeepSeek for always-on research screening
2. Wire Claude unanimity gate into execution path
3. Align IBKR mock equity to $10k paper target
4. Build multi-year backtester with beta-adjusted alpha reporting
5. Enforce exit and position-management rules in code
6. Scheduled briefing cadence (morning, afternoon, close, emergency)
7. Fly.io deployment with Postgres and health checks
8. Automated test suite for strategy and risk modules

---

## Related Documents

| Document | Purpose |
|---|---|
| `README.md` | Resume-facing project summary |
| `STRATEGY.md` | Frozen trading parameters per evaluation window |
| `backend/README.md` | Backend API and setup |
| `docs/RUNBOOK.md` | Mac Mini ops runbook |
