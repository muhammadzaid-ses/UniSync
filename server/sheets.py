"""Read-only Google Sheets relay for browsers. The client never supplies a URL."""
from functools import lru_cache
import os
import re
from time import monotonic
from urllib.error import URLError
from urllib.request import HTTPRedirectHandler, build_opener

from fastapi import APIRouter, HTTPException
from fastapi.responses import PlainTextResponse
from .campus import User

SHEET = os.getenv("UNISYNC_SHEET_ID", "1vlTuotLw34fedME3gNQj09cZw-todVomxAiu5P1wZ6Q")
if not re.fullmatch(r"[A-Za-z0-9_-]{20,100}", SHEET):
    raise ValueError("Invalid UNISYNC_SHEET_ID")
ROOT = f"https://docs.google.com/spreadsheets/d/{SHEET}/htmlview"
router = APIRouter(prefix="/api")


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


@lru_cache(maxsize=24)
def _fetch(tab: str, window: int) -> str:
    url = ROOT
    if tab != "index":
        # Only named daily tabs from this public sheet are available.
        index = _fetch("index", window)
        ids = re.findall(
            r'items\.push\(\{name:\s*"(?:Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday)",'
            r'\s*pageUrl:\s*"[^"]+",\s*gid:\s*"(\d+)"', index, re.I)
        if tab not in ids:
            raise HTTPException(404, "Unknown timetable day.")
        url += f"/sheet?headers=true&gid={tab}"
    try:
        with build_opener(NoRedirect()).open(url, timeout=18) as response:
            raw = response.read(2_000_001)
        if len(raw) > 2_000_000:
            raise ValueError
        page = raw.decode("utf-8")
        if ("items.push(" if tab == "index" else "<table") not in page:
            raise ValueError
        return page
    except (OSError, URLError, ValueError) as exc:
        raise HTTPException(502, "University timetable unavailable.") from exc


@router.get("/timetable/{tab}", response_class=PlainTextResponse)
def timetable(tab: str, user: User):
    return PlainTextResponse(_fetch(tab, int(monotonic() // 900)),
                             headers={"X-Content-Type-Options": "nosniff"})
