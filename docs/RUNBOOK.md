# QuantFlow Mac Mini Runbook

## Services

- IB Gateway (paper)
- QuantFlow FastAPI backend (`uvicorn app.main:app --host 0.0.0.0 --port 8000`)
- n8n
- OpenClaw iMessage transport (`imsg` channel enabled)

## Startup order

1. Start IB Gateway and verify paper session is authenticated.
2. Start OpenClaw and verify iMessage channel is healthy.
3. Start n8n workflow `QuantFlow iMessage Alerts`.
4. Start backend API.
5. Validate with:
   - `GET /health`
   - `GET /broker/status` (with `X-API-Secret`)
   - `POST /internal/run/auto`
   - `POST /internal/run/manual`

## Suggested LaunchAgent labels

- `com.quantflow.ibgateway`
- `com.quantflow.backend`
- `com.quantflow.n8n`
- `com.quantflow.openclaw`

## Failure handling

- If broker disconnects: restart IB Gateway and backend (broker reconnect attempts happen automatically).
- If alerts fail: check n8n execution logs and OpenClaw iMessage permissions.
- If API unavailable: use health monitor (cron + curl) and send fallback iMessage via n8n.

## Security

- Keep API keys in `.env` only.
- Never commit `.env`.
- Keep `LIVE_TRADING_ENABLED=false` until paper validation is complete.
