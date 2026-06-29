"""Primary-source signal layer — QuantFlow's data edge.

Reads free, public, underexploited primary sources at machine scale:
  - SEC EDGAR Form 4: open-market insider transactions (code "P" = purchase).
    Cluster insider buying is a well-documented anomaly.
  - SEC EDGAR 8-K: material corporate events, read before the narrative forms.
  - Google News RSS: recent headlines (no API key).

Every external call is wrapped: on failure we return a neutral/empty signal so the
trading loop never crashes. SEC requires a descriptive User-Agent and ~10 req/s max.
"""
from __future__ import annotations

import re
from datetime import datetime, timedelta
from functools import lru_cache
from typing import Any
from xml.etree import ElementTree as ET

import httpx

SEC_UA = "QuantFlow research bot (contact: research@example.com)"
_HTTP_TIMEOUT = 8.0


@lru_cache(maxsize=1)
def _ticker_cik_map() -> dict[str, str]:
    """Map TICKER -> zero-padded 10-digit CIK from SEC's master file."""
    try:
        r = httpx.get(
            "https://www.sec.gov/files/company_tickers.json",
            headers={"User-Agent": SEC_UA},
            timeout=_HTTP_TIMEOUT,
        )
        r.raise_for_status()
        data = r.json()
        return {row["ticker"].upper(): str(row["cik_str"]).zfill(10) for row in data.values()}
    except Exception:
        return {}


class EdgeService:
    def __init__(self) -> None:
        self._client = httpx.Client(headers={"User-Agent": SEC_UA}, timeout=_HTTP_TIMEOUT)
        self._cache: dict[str, dict[str, Any]] = {}

    # ----- public API -------------------------------------------------------

    def signals_for(self, ticker: str) -> dict[str, Any]:
        """Bundle all primary-source signals for one ticker (cached per run)."""
        key = ticker.upper()
        if key in self._cache:
            return self._cache[key]
        insider = self._insider_activity(key)
        filings = self._recent_filings(key)
        news = self._recent_news(key)
        out = {
            "ticker": key,
            "insider": insider,
            "recent_8k": filings.get("recent_8k"),
            "filing_velocity_30d": filings.get("count_30d", 0),
            "news_headlines": news,
            "edge_score": self._score(insider, filings, news),
        }
        self._cache[key] = out
        return out

    # ----- EDGAR ------------------------------------------------------------

    def _submissions(self, ticker: str) -> dict[str, Any] | None:
        cik = _ticker_cik_map().get(ticker)
        if not cik:
            return None
        try:
            r = self._client.get(f"https://data.sec.gov/submissions/CIK{cik}.json")
            r.raise_for_status()
            data = r.json()
            data["_cik"] = cik
            return data
        except Exception:
            return None

    def _insider_activity(self, ticker: str, window_days: int = 90, max_parse: int = 10) -> dict[str, Any]:
        """Parse recent Form 4s for open-market buys (P) vs sells (S)."""
        neutral = {"buy_count": 0, "sell_count": 0, "net_value_usd": 0.0, "cluster_buy": False}
        subs = self._submissions(ticker)
        if not subs:
            return neutral
        cik = subs["_cik"].lstrip("0")
        recent = subs.get("filings", {}).get("recent", {})
        forms = recent.get("form", [])
        dates = recent.get("filingDate", [])
        accessions = recent.get("accessionNumber", [])
        docs = recent.get("primaryDocument", [])
        cutoff = datetime.utcnow() - timedelta(days=window_days)

        buy_count = sell_count = 0
        net_value = 0.0
        parsed = 0
        for form, date, acc, doc in zip(forms, dates, accessions, docs):
            if form != "4" or parsed >= max_parse:
                continue
            try:
                if datetime.strptime(date, "%Y-%m-%d") < cutoff:
                    continue
            except Exception:
                continue
            txns = self._parse_form4(cik, acc, doc)
            parsed += 1
            for code, ad, value in txns:
                if code == "P" or (code == "" and ad == "A"):
                    buy_count += 1
                    net_value += value
                elif code == "S" or (code == "" and ad == "D"):
                    sell_count += 1
                    net_value -= value

        return {
            "buy_count": buy_count,
            "sell_count": sell_count,
            "net_value_usd": round(net_value, 0),
            # Cluster signal: 2+ distinct open-market purchase transactions in the window.
            "cluster_buy": buy_count >= 2 and net_value > 0,
        }

    def _parse_form4(self, cik: str, accession: str, primary_doc: str) -> list[tuple[str, str, float]]:
        acc_nodash = accession.replace("-", "")
        # SEC's primaryDocument often points to an XSL-rendered HTML view
        # (e.g. "xslF345X06/primarydocument.xml"); the raw ownership XML lives
        # at the accession root under the same basename.
        raw_doc = primary_doc.split("/")[-1]
        url = f"https://www.sec.gov/Archives/edgar/data/{cik}/{acc_nodash}/{raw_doc}"
        try:
            r = self._client.get(url)
            r.raise_for_status()
            root = ET.fromstring(r.content)
        except Exception:
            return []
        out: list[tuple[str, str, float]] = []
        for txn in root.iter("nonDerivativeTransaction"):
            code = _xml_text(txn, ".//transactionCoding/transactionCode")
            ad = _xml_text(txn, ".//transactionAcquiredDisposedCode/value")
            shares = _xml_float(txn, ".//transactionShares/value")
            price = _xml_float(txn, ".//transactionPricePerShare/value")
            out.append((code, ad, shares * price))
        return out

    def _recent_filings(self, ticker: str) -> dict[str, Any]:
        subs = self._submissions(ticker)
        if not subs:
            return {"recent_8k": None, "count_30d": 0}
        recent = subs.get("filings", {}).get("recent", {})
        forms = recent.get("form", [])
        dates = recent.get("filingDate", [])
        cutoff = datetime.utcnow() - timedelta(days=30)
        recent_8k = None
        count_30d = 0
        for form, date in zip(forms, dates):
            try:
                d = datetime.strptime(date, "%Y-%m-%d")
            except Exception:
                continue
            if d >= cutoff:
                count_30d += 1
            if form == "8-K" and recent_8k is None:
                recent_8k = date
        return {"recent_8k": recent_8k, "count_30d": count_30d}

    # ----- news -------------------------------------------------------------

    def _recent_news(self, ticker: str, limit: int = 5) -> list[str]:
        url = f"https://news.google.com/rss/search?q={ticker}+stock+when:7d&hl=en-US&gl=US&ceid=US:en"
        try:
            r = self._client.get(url)
            r.raise_for_status()
            titles = re.findall(r"<title>(.*?)</title>", r.text, re.DOTALL)
            cleaned = [re.sub(r"<.*?>", "", t).strip() for t in titles[1 : limit + 1]]
            return [c for c in cleaned if c]
        except Exception:
            return []

    # ----- scoring ----------------------------------------------------------

    @staticmethod
    def _score(insider: dict[str, Any], filings: dict[str, Any], news: list[str]) -> int:
        """0–100 edge score combining the primary-source legs."""
        score = 0
        if insider.get("cluster_buy"):
            score += 45
        elif insider.get("buy_count", 0) > insider.get("sell_count", 0):
            score += 20
        elif insider.get("sell_count", 0) > insider.get("buy_count", 0) + 1:
            score -= 15
        if filings.get("recent_8k"):
            score += 10
        if news:
            score += min(10, len(news) * 2)
        return max(0, min(100, score))


def _xml_text(node: ET.Element, path: str) -> str:
    el = node.find(path)
    return (el.text or "").strip() if el is not None and el.text else ""


def _xml_float(node: ET.Element, path: str) -> float:
    txt = _xml_text(node, path)
    try:
        return float(txt)
    except (TypeError, ValueError):
        return 0.0
