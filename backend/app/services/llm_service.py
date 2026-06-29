from __future__ import annotations

import json
from typing import Any

from anthropic import Anthropic
from openai import OpenAI

from app.core.config import get_settings


class LLMService:
    def __init__(self) -> None:
        self.settings = get_settings()
        self._anthropic = Anthropic(api_key=self.settings.anthropic_api_key) if self.settings.anthropic_api_key else None
        self._openai = OpenAI(api_key=self.settings.openai_api_key) if self.settings.openai_api_key else None

    async def screen_candidates(self, enriched: list[dict[str, Any]], regime: dict[str, Any]) -> list[dict[str, Any]]:
        """Cheap, broad pass. `enriched` carries real technicals + edge signals per name.
        Returns the input items ranked best-first with a screen note attached."""
        if not enriched:
            return []
        if self._openai is None:
            # Deterministic fallback: rank by our own edge score + momentum.
            return sorted(
                enriched,
                key=lambda c: (c.get("edge", {}).get("edge_score", 0), c.get("technicals", {}).get("mom_3m_pct", 0)),
                reverse=True,
            )

        prompt = (
            "You are a quantitative screener for a concentrated AI/compute swing-trading book.\n"
            f"Market regime: {json.dumps(regime)}.\n"
            "For each candidate below you are given real technicals and primary-source signals "
            "(insider Form-4 activity, recent 8-K, news). Rank the candidates best-first for a "
            "3-20 day long swing. Reward: positive momentum above 50DMA, insider cluster buying, "
            "fresh catalysts. Penalize: overbought RSI>78, insider selling, no catalyst.\n"
            "Return STRICT JSON list of {ticker, screen_rank (1=best), screen_note}.\n"
            f"Candidates: {json.dumps([_slim(c) for c in enriched])}"
        )
        try:
            response = self._openai.responses.create(model=self.settings.openai_model, input=prompt)
            ranked = json.loads((response.output_text or "[]").strip())
            order = {r["ticker"]: r for r in ranked if isinstance(r, dict) and "ticker" in r}
            for c in enriched:
                r = order.get(c["ticker"], {})
                c["screen_rank"] = r.get("screen_rank", 999)
                c["screen_note"] = r.get("screen_note", "")
            return sorted(enriched, key=lambda c: c.get("screen_rank", 999))
        except Exception:
            return sorted(enriched, key=lambda c: c.get("edge", {}).get("edge_score", 0), reverse=True)

    async def deep_analyze_trade(self, ticker: str, context: dict[str, Any]) -> dict[str, Any]:
        """Opus final adjudication. Returns the structured decision per STRATEGY.md §6."""
        required = {
            "ticker": ticker,
            "action": "HOLD",
            "confidence": 50,
            "reasoning": "",
            "stop_take_framing": "",
            "invalidation": "",
            "what_would_change": "",
            "risk_notes": "",
        }
        if self._anthropic is None:
            required["reasoning"] = f"Claude key missing; default HOLD for {ticker}."
            return required

        prompt = (
            "You are the FINAL adjudicator for a concentrated AI/compute swing book "
            "($10,000 paper account, 3-20 day holds). You receive real technicals and primary-source "
            "signals. Decide the trade.\n"
            "Be skeptical: public news is largely priced in; weight insider cluster-buying and clear "
            "momentum-with-catalyst setups most. If the thesis is weak or ambiguous, choose HOLD.\n"
            "Return STRICT JSON with keys: action (BUY/SELL/HOLD), confidence (0-100), reasoning, "
            "stop_take_framing, invalidation, what_would_change, risk_notes.\n"
            f"Ticker={ticker}\nData={json.dumps(context, default=str)}"
        )
        try:
            resp = self._anthropic.messages.create(
                model=self.settings.claude_model,
                max_tokens=900,
                messages=[{"role": "user", "content": prompt}],
            )
            text = "".join(b.text for b in resp.content if getattr(b, "type", "") == "text")
            parsed = json.loads(_extract_json(text))
            if isinstance(parsed, dict):
                required.update({k: parsed.get(k, required[k]) for k in required})
                required["ticker"] = ticker
                return required
        except Exception as e:
            required["reasoning"] = f"Adjudication parse error for {ticker}: {e}"
        return required


def _slim(c: dict[str, Any]) -> dict[str, Any]:
    t = c.get("technicals", {})
    e = c.get("edge", {})
    return {
        "ticker": c.get("ticker"),
        "theme": t.get("theme"),
        "price": t.get("price"),
        "rsi14": t.get("rsi14"),
        "mom_3m_pct": t.get("mom_3m_pct"),
        "above_50dma": t.get("above_50dma"),
        "above_200dma": t.get("above_200dma"),
        "edge_score": e.get("edge_score"),
        "insider": e.get("insider"),
        "recent_8k": e.get("recent_8k"),
        "news": (e.get("news_headlines") or [])[:3],
    }


def _extract_json(text: str) -> str:
    text = text.strip()
    if text.startswith("```"):
        text = text.split("```", 2)[1].lstrip("json").strip()
    start = text.find("{")
    end = text.rfind("}")
    return text[start : end + 1] if start != -1 and end != -1 else text
