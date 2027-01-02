"""Passwordless phone accounts. Twilio verifies codes. UniSync never stores them."""

import hashlib
import hmac
import json
import os
import re
import secrets
from time import time

import httpx
from fastapi import APIRouter, HTTPException, Request
from pydantic import BaseModel, ConfigDict, Field

from . import campus

router = APIRouter(prefix="/api")
SCHEMA = """
CREATE TABLE IF NOT EXISTS phone_identities (
    phone_key TEXT PRIMARY KEY,
    handle TEXT UNIQUE NOT NULL REFERENCES accounts(handle),
    normalized TEXT UNIQUE NOT NULL
);
CREATE TABLE IF NOT EXISTS phone_challenges (
    ticket TEXT PRIMARY KEY, phone_key TEXT UNIQUE NOT NULL, verification TEXT NOT NULL,
    expires INTEGER NOT NULL, attempts INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE IF NOT EXISTS phone_requests (
    phone_key TEXT NOT NULL, created INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS request_time ON phone_requests(created);
CREATE TABLE IF NOT EXISTS planners (
    owner TEXT PRIMARY KEY REFERENCES accounts(handle), revision INTEGER NOT NULL,
    snapshot TEXT NOT NULL
);
"""


class Payload(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True, strict=True)


class Phone(Payload):
    phone: str = Field(pattern=r"^\+[1-9][0-9]{7,14}$")


class Check(Payload):
    challenge: str = Field(min_length=24, max_length=96)
    code: str = Field(pattern=r"^[0-9]{4,10}$")


class Profile(Payload):
    ticket: str = Field(min_length=24, max_length=96)
    nickname: str = Field(pattern=r"^[a-zA-Z0-9_]{3,24}$")


def unavailable():
    return HTTPException(503, "SMS verification is unavailable. Please try again later.")


def phone_key(phone):
    secret = os.environ.get("UNISYNC_PHONE_KEY", "")
    if len(secret) < 32:
        raise unavailable()
    return hmac.new(secret.encode(), phone.encode(), hashlib.sha256).hexdigest()


def provider_config():
    account = os.getenv("TWILIO_ACCOUNT_SID", "")
    token = os.getenv("TWILIO_AUTH_TOKEN", "")
    service = os.getenv("TWILIO_VERIFY_SERVICE_SID", "")
    if not (
        re.fullmatch(r"AC[\da-fA-F]{32}", account)
        and token
        and re.fullmatch(r"VA[\da-fA-F]{32}", service)
    ):
        return None
    return account, token, service


@router.get("/auth/status")
def sms_status():
    """Check configuration only. No provider request, account lookup or secret values."""
    configured = len(os.environ.get("UNISYNC_PHONE_KEY", "")) >= 32 and provider_config() is not None
    return {"configured": configured}


def verify_provider(action, fields):
    config = provider_config()
    if config is None:
        raise unavailable()
    account, token, service = config
    try:
        response = httpx.post(
            f"https://verify.twilio.com/v2/Services/{service}/{action}",
            data=fields,
            auth=(account, token),
            timeout=12,
            follow_redirects=False,
        )
        if response.status_code == 429:
            raise HTTPException(429, "Too many attempts. Please wait before trying again.")
        if action == "VerificationCheck" and response.status_code in (400, 404):
            return {}
        response.raise_for_status()
        data = response.json()
        if not isinstance(data, dict):
            raise unavailable()
        return data
    except (httpx.HTTPError, ValueError):
        raise unavailable() from None


@router.post("/auth/send")
def send(data: Phone, request: Request):
    if not sms_status()["configured"]:
        raise unavailable()
    key = phone_key(data.phone)
    campus.limit("send", request.client.host, 8)
    now = int(time())
    with campus.connection() as db:
        db.execute("BEGIN IMMEDIATE")
        db.execute("DELETE FROM phone_requests WHERE created<=?", (now - 86400,))
        db.execute("DELETE FROM phone_challenges WHERE expires<=?", (now,))
        counts = db.execute(
            "SELECT max(created),count(*) FROM phone_requests WHERE phone_key=?", (key,)
        ).fetchone()
        total = db.execute(
            "SELECT count(*) FROM phone_requests WHERE created>?", (now - 3600,)
        ).fetchone()[0]
        if counts[1] >= 8 or (counts[0] and counts[0] > now - 45) or total >= 100:
            raise HTTPException(429, "Please wait before requesting another code.")
        db.execute("INSERT INTO phone_requests VALUES (?,?)", (key, now))
    result = verify_provider("Verifications", {"To": data.phone, "Channel": "sms"})
    sid = result.get("sid", "")
    if result.get("status") != "pending" or not re.fullmatch(r"VE[\da-fA-F]{32}", sid):
        raise unavailable()
    ticket = secrets.token_urlsafe(32)
    with campus.connection() as db:
        db.execute(
            "INSERT OR REPLACE INTO phone_challenges VALUES (?,?,?,?,0)",
            (campus.digest(ticket), key, sid, now + 600),
        )
    return {"challenge": ticket, "retry_after": 45}


def invalid():
    return HTTPException(400, "Code invalid or expired. Check the code or request another.")


@router.post("/auth/verify")
def verify(data: Check, request: Request):
    campus.limit("verify", request.client.host, 30)
    ticket = campus.digest(data.challenge)
    with campus.connection() as db:
        row = db.execute(
            """
            UPDATE phone_challenges SET attempts=attempts+1
            WHERE ticket=? AND verification<>'' AND attempts<5 AND expires>?
            RETURNING phone_key, verification
        """,
            (ticket, int(time())),
        ).fetchone()
    if not row:
        raise invalid()
    result = verify_provider(
        "VerificationCheck", {"VerificationSid": row["verification"], "Code": data.code}
    )
    if result.get("status") != "approved" or result.get("sid") != row["verification"]:
        raise invalid()
    with campus.connection() as db:
        removed = db.execute(
            "DELETE FROM phone_challenges WHERE ticket=? AND expires>?", (ticket, int(time()))
        )
        if not removed.rowcount:
            raise invalid()
        account = db.execute(
            "SELECT handle FROM phone_identities WHERE phone_key=?", (row["phone_key"],)
        ).fetchone()
        if account:
            return campus.issue(db, account["handle"])
        setup = secrets.token_urlsafe(32)
        db.execute(
            "INSERT INTO phone_challenges VALUES (?,?, '', ?,0)",
            (campus.digest(setup), row["phone_key"], int(time()) + 600),
        )
        return {"ticket": setup}


@router.post("/auth/profile")
def profile(data: Profile, request: Request):
    campus.limit("profile", request.client.host, 20)
    name = data.nickname
    with campus.connection() as db:
        row = db.execute(
            """
            DELETE FROM phone_challenges WHERE ticket=? AND verification='' AND expires>?
            RETURNING phone_key
        """,
            (campus.digest(data.ticket), int(time())),
        ).fetchone()
        if not row:
            raise invalid()
        # Also reserve all pre-phone handles. Never attach legacy data by name.
        if db.execute("SELECT 1 FROM accounts WHERE handle=? COLLATE NOCASE", (name,)).fetchone():
            raise HTTPException(409, "This nickname is taken. Choose another.")
        db.execute("INSERT INTO accounts(handle,salt,password) VALUES (?,X'',X'')", (name,))
        db.execute(
            "INSERT INTO phone_identities VALUES (?,?,?)", (row["phone_key"], name, name.lower())
        )
        return campus.issue(db, name)


class Save(Payload):
    revision: int = Field(ge=0, le=2**53 - 1)
    snapshot: str = Field(min_length=2, max_length=1_000_000)


@router.get("/planner")
def planner(user: campus.User, since: int = -1):
    with campus.connection() as db:
        row = db.execute("SELECT revision,snapshot FROM planners WHERE owner=?", (user,)).fetchone()
    revision = row["revision"] if row else 0
    data = {"handle": user, "revision": revision}
    if since != revision:
        data["snapshot"] = row["snapshot"] if row else None
    return data


@router.post("/planner")
def save(data: Save, user: campus.User):
    campus.limit("planner", user, 120)
    try:
        payload = json.loads(data.snapshot)
        if (
            not isinstance(payload, dict)
            or not isinstance(payload.get("names"), dict)
            or payload["names"].get("0") != user
            or not isinstance(payload.get("entries"), list)
            or not isinstance(payload.get("selected"), list)
        ):
            raise ValueError
    except (ValueError, RecursionError):
        raise HTTPException(422, "Invalid planner data.") from None
    with campus.connection() as db:
        if data.revision == 0:
            result = db.execute("INSERT OR IGNORE INTO planners VALUES (?,1,?)", (user, data.snapshot))
        else:
            result = db.execute(
                """
                UPDATE planners SET revision=revision+1,snapshot=? WHERE owner=? AND revision=?
            """,
                (data.snapshot, user, data.revision),
            )
        if not result.rowcount:
            raise HTTPException(409, "Another device updated this planner. Reload the latest copy.")
    return {"revision": data.revision + 1}
