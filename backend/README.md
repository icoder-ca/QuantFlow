# QuantFlow Backend

FastAPI backend that powers the QuantFlow iOS app and trading automation stack.

## Features

- REST API contract matching iOS DTOs:
  - `GET /health`
  - `GET /summary`
  - `GET /trades`
  - `GET /positions`
  - `GET /research`
  - `GET /watchlist`
  - `GET /performance?period=`
  - `PATCH /control`
  - `POST /admin/reset`
- Broker status endpoint: `GET /broker/status`
- Manual alert APIs: `GET /alerts`, `POST /internal/alerts`
- Agent execution APIs: `POST /internal/run/auto`, `POST /internal/run/manual`
- Weekly benchmark report: `GET /reports/weekly`
- APScheduler jobs for auto-agent, manual researcher, daily benchmark snapshots

## Quick Start

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
uvicorn app.main:app --reload --port 8000
```

## iOS integration

The iOS app sends `X-API-Secret`; set `API_SECRET` in `.env` to match `AppConfig.apiSecret` or value saved in app settings.

## Notes

- `BROKER_MODE=mock` allows safe local simulation while wiring end-to-end flows.
- `BROKER_MODE=paper` uses IBKR connection settings (`IB_HOST`, `IB_PORT`, `IB_CLIENT_ID`).
- Alerts are dispatched to n8n when `N8N_WEBHOOK_URL` is configured.
