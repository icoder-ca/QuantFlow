# IBKR Paper Setup (Mac Mini)

## 1) Install and run IB Gateway

- Download IB Gateway from Interactive Brokers Client Portal.
- Sign in with your **paper** account.
- Keep gateway running on the Mac Mini.

Default paper ports:
- TWS paper: `7497`
- IB Gateway paper: `4002` (varies by setup)

Set matching values in `.env`:

```env
BROKER_MODE=paper
IB_HOST=127.0.0.1
IB_PORT=7497
IB_CLIENT_ID=991
IB_ACCOUNT=DUXXXXXXX
LIVE_TRADING_ENABLED=false
```

## 2) Verify backend connection

```bash
curl -H "X-API-Secret: your-secret-key-here" http://localhost:8000/broker/status
```

## 3) Sync positions from IBKR to QuantFlow DB

```bash
curl -X POST -H "X-API-Secret: your-secret-key-here" http://localhost:8000/internal/sync/broker
```

## 4) Keep in paper mode until validation passes

- Run `/reports/validation` and ensure:
  - `paper_alpha_positive = true`
  - `max_drawdown_ok = true`
  - `enough_trades = true`
  - `win_rate_stable = true`
- Only then flip `LIVE_TRADING_ENABLED=true` and allow live mode.
