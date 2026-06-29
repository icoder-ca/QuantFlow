# QuantFlow

**A risk-controlled, AI-assisted systematic trading research platform for IBKR paper trading.**

QuantFlow combines deterministic trading rules, SEC filing intelligence, market-regime filters, and LLM-based research and adjudication. The system is designed to evaluate whether a concentrated swing strategy can outperform the S&P 500 on a risk-adjusted basis in paper trading before any live deployment.

**Resume highlights**
- Built a FastAPI backend with APScheduler automation, SQLite persistence, and REST APIs consumed by a SwiftUI iOS dashboard
- Integrated Interactive Brokers paper trading via IB Gateway with broker status, position sync hooks, and execution safeguards
- Implemented a deterministic rules engine with regime gates, liquidity checks, and composite scoring for backtestable decisions
- Built an SEC EDGAR research pipeline for Form 4 insider activity and 8-K material events
- Added yfinance-based technical indicators, thematic universe filtering, and a risk engine with stops, sizing, and a daily-loss circuit breaker
- Designed hybrid LLM routing (research screen + final adjudication) with explicit risk veto boundaries
- Planned validation workflow: backtest, paper trading, beta-adjusted alpha vs SPY, and a live-readiness gate

---

## What QuantFlow Does

QuantFlow is a dual-agent trading research system:

1. **Auto Trader**  - screens a concentrated thematic equity universe, scores candidates with deterministic rules and primary-source signals, applies risk controls, and executes approved trades through IBKR in paper mode.
2. **Manual Researcher**  - maintains a separate watchlist, runs deeper analysis, and sends curated operational briefs through an n8n/OpenClaw notification pipeline.

The iOS app provides dashboard, trade history, research, performance analytics, and operator controls against the backend API.

---

## Why It Exists

Most retail trading tools optimize for speed or narrative. QuantFlow targets a different edge: systematic reading of free primary sources (SEC filings, regime context, thematic momentum) combined with explicit risk discipline over a 3–20 day swing horizon.

The engineering goal is not to claim guaranteed outperformance. It is to build an observable, testable pipeline that can answer one question honestly: **does this strategy deserve more capital after paper validation?**

---

## Core Architecture

```text
iOS SwiftUI App
    ↓ REST (X-API-Secret)
FastAPI Backend + APScheduler
    ├── Market Data (yfinance technicals, regime)
    ├── Edge Service (SEC EDGAR Form 4 / 8-K, news RSS)
    ├── Deterministic Rules Engine (composite score, hard gates)
    ├── Risk Engine (sizing, stops, daily-loss breaker)
    ├── LLM Layer (research screen + final adjudication) [hybrid integration in progress]
    ├── Auto Trader Agent → IBKR
    └── Manual Researcher → Alert pipeline (n8n → OpenClaw)
```

Runtime options:
- **Local / Mac Mini**: IB Gateway, backend, n8n, notification transport
- **Optional cloud API**: remote app access while broker connectivity stays anchored locally

---

## Signal Stack

Trades are considered only when multiple layers align:

| Layer | Role |
|---|---|
| Regime gate | SPY vs 200DMA + semis trend; block new longs in `risk_off` |
| Thematic momentum | Price above 50DMA, positive 3-month momentum, or fresh catalyst |
| Primary-source edge | Form 4 insider cluster buys, recent 8-K, material news |
| Risk profile | ATR-based invalidation, liquidity floor, sub-theme concentration limits |

Default posture: **no trade** unless enough layers align.

**Universe (thematic only):** `ai_compute`, `semicap`, `memory_storage`, `ai_platforms`, `ai_infra_power`, `quantum`.  
Excluded: broad tech, gold, crypto, prediction markets, and non-thematic names.

---

## Risk Controls

- Max concurrent positions: 4
- Target position size: ~22% of equity (hard cap 25%)
- Per-position stop: `max(1.5 × ATR, -12%)`
- Take-profit: +25%, with trailing logic after +15% (planned enforcement in position management)
- Daily-loss circuit breaker: -8% portfolio day → halt new entries
- Quantum sub-theme hard cap: 1 position
- Max 2 positions per non-quantum sub-theme
- Live trading disabled by default; requires explicit operator approval

---

## AI Model Routing

QuantFlow uses a layered decision model:

1. **Deterministic rules engine**  - backtestable backbone; hard gates cannot be overridden
2. **Research model**  - broad candidate screening and narrative synthesis (DeepSeek planned; OpenAI-compatible path exists today)
3. **Final adjudicator**  - Claude Opus-tier model for structured BUY/SELL/HOLD decisions within guardrails

**Target execution policy (spec):**
- Composite rules score ≥ 50
- Research model = BUY
- Claude = BUY with confidence ≥ 72 (raise to 78 if over-trading)
- Any disagreement → HOLD

Current codebase status: the auto trader executes from the deterministic engine today; full hybrid unanimity wiring is on the roadmap.

---

## IBKR Paper Trading

- Broker: Interactive Brokers via IB Gateway
- Default mode: `paper` (live requires `LIVE_TRADING_ENABLED=true` plus deliberate operator action)
- Paper account target: **$10,000** for realistic portfolio construction
- Mock broker path available for local development without IB Gateway

---

## Validation Philosophy

Primary evaluation metrics:
- Beta-adjusted alpha vs SPY (not raw return alone)
- Sharpe ratio
- Max drawdown
- Win-rate stability and expectancy

Paper-readiness gate (spec):
- Positive, durable alpha
- Drawdown within mandate
- Stable win/loss behavior
- At least 15 closed trades

Sequence: **backtest → paper → small live slice → scale only with evidence**.

Backtester (3–5 years, point-in-time Form 4 dates, realistic costs): **planned**.

---

## Tech Stack

| Layer | Stack |
|---|---|
| Backend | Python 3.12, FastAPI, SQLAlchemy, Alembic, APScheduler |
| Data | yfinance, SEC EDGAR, Google News RSS |
| Broker | IBKR via `ib-async` |
| AI | Anthropic Claude (adjudication), OpenAI-compatible client (screening); DeepSeek planned |
| Alerts | n8n webhook → OpenClaw transport |
| Mobile | SwiftUI, iOS 26 target, adaptive glass UI |
| Infra | Docker, optional Fly.io for API |

---

## Current Status

**Built**
- FastAPI REST API matching iOS DTOs
- Deterministic strategy engine (`backend/app/services/strategy.py`)
- SEC EDGAR edge module (`backend/app/services/edge.py`)
- Market data + regime detection (`backend/app/services/market_data.py`)
- Risk engine with daily-loss circuit breaker
- Auto and manual agents with scheduler jobs
- IBKR adapter (mock/paper scaffold)
- SwiftUI iOS app with dual-agent dashboard UX
- Validation gate and weekly report endpoints

**In progress / planned**
- DeepSeek research integration
- Full hybrid unanimity gate in execution path
- IBKR real account snapshot and order realism
- Multi-year backtester with beta-adjusted alpha reporting
- Scheduled iMessage brief cadence (morning, afternoon, close, emergency)

---

## Roadmap

1. Wire hybrid LLM routing into auto execution with unanimity logging
2. Set broker mock equity to $10k and align sizing defaults
3. Build point-in-time backtester (3–5 years)
4. Run full paper cycle and evaluate against live-readiness gate
5. Harden observability: skip logs, reason codes, disagreement tracking
6. Optional Fly.io deployment for remote API access

---

## Safety and Disclaimer

QuantFlow is a **research and paper-trading system**. It does not guarantee profits or SPY outperformance. Live trading involves risk of loss. This project is for educational and experimental purposes. Past paper or backtest results do not predict future performance.

Do not enable live trading without completing paper validation and understanding broker, tax, and regulatory implications for your jurisdiction.

---

## Repository Layout

```text
├── README.md               # Project summary (this file)
├── PROJECT_OVERVIEW.md     # Technical architecture deep-dive
├── STRATEGY.md             # Frozen trading rules
├── backend/                # FastAPI application
├── QuantFlow/              # SwiftUI iOS app source
├── QuantFlow.xcodeproj/    # Xcode project
├── docs/                   # Ops runbooks
└── n8n/                    # Alert workflow templates
```

## Quick Start

See `backend/README.md` and `backend/IBKR_SETUP.md` for backend and broker setup.

```bash
cd backend
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
uvicorn app.main:app --reload --port 8000
```

Open `QuantFlow.xcodeproj` in Xcode to run the iOS dashboard.
