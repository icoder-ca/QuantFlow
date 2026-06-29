from __future__ import annotations

from typing import Any

import httpx
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.models.entities import AlertEntity


class AlertService:
    def __init__(self) -> None:
        self.settings = get_settings()

    async def queue_alert(
        self,
        db: Session,
        *,
        ticker: str,
        action: str,
        confidence: int,
        reasoning: str,
        price: float | None,
        urgency: str = "normal",
    ) -> AlertEntity:
        alert = AlertEntity(
            ticker=ticker,
            action=action,
            confidence=confidence,
            reasoning=reasoning,
            price=price,
            urgency=urgency,
            status="queued",
        )
        db.add(alert)
        db.commit()
        db.refresh(alert)
        return alert

    async def dispatch_to_n8n(self, db: Session, alert: AlertEntity) -> dict[str, Any]:
        payload = {
            "id": alert.id,
            "ticker": alert.ticker,
            "action": alert.action,
            "confidence": alert.confidence,
            "reasoning": alert.reasoning,
            "price": alert.price,
            "urgency": alert.urgency,
            "channel": alert.channel,
        }
        if not self.settings.n8n_webhook_url:
            alert.status = "queued"
            db.commit()
            return {"delivered": False, "reason": "n8n_webhook_url not configured", "payload": payload}
        try:
            async with httpx.AsyncClient(timeout=10) as client:
                response = await client.post(self.settings.n8n_webhook_url, json=payload)
                response.raise_for_status()
            alert.status = "sent"
            db.commit()
            return {"delivered": True}
        except Exception as exc:
            alert.status = "failed"
            db.commit()
            return {"delivered": False, "reason": str(exc)}
