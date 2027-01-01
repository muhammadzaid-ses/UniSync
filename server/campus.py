"""Optional accounts, busy-time snapshots and a campus discussion board."""
from collections import defaultdict, deque
from contextlib import contextmanager
from hashlib import scrypt, sha256
import json
import os
from pathlib import Path
import secrets
import sqlite3
import threading
from time import time
from typing import Annotated, Literal

from fastapi import APIRouter, Depends, Header, HTTPException, Request
from pydantic import BaseModel, ConfigDict, Field, model_validator
import httpx

router = APIRouter(prefix="/api")
DATABASE = Path(os.getenv("UNISYNC_DATABASE", "campus.sqlite3"))
SCHEMA = """
CREATE TABLE IF NOT EXISTS accounts (
    handle TEXT PRIMARY KEY, salt BLOB NOT NULL, password BLOB NOT NULL,
    busy TEXT, shared_at INTEGER
);
CREATE TABLE IF NOT EXISTS sessions (
    token TEXT PRIMARY KEY, owner TEXT REFERENCES accounts(handle), expires INTEGER
);
CREATE TABLE IF NOT EXISTS invites (
    code TEXT PRIMARY KEY, owner TEXT UNIQUE REFERENCES accounts(handle), expires INTEGER
);
CREATE TABLE IF NOT EXISTS friends (
    a TEXT REFERENCES accounts(handle), b TEXT REFERENCES accounts(handle),
    CHECK (a < b), PRIMARY KEY(a,b)
);
CREATE TABLE IF NOT EXISTS posts (
    id INTEGER PRIMARY KEY AUTOINCREMENT, author TEXT REFERENCES accounts(handle),
    category TEXT, title TEXT, body TEXT, created INTEGER
);
CREATE TABLE IF NOT EXISTS replies (
    id INTEGER PRIMARY KEY AUTOINCREMENT, post INTEGER REFERENCES posts(id) ON DELETE CASCADE,
    author TEXT REFERENCES accounts(handle), body TEXT, created INTEGER
);
"""
_lock = threading.Lock()
_windows = defaultdict(deque)


def limit(scope: str, key: str, count: int):
    with _lock:
        bucket = _windows[scope, key]
        now = time()
        while bucket and bucket[0] <= now - 60:
            bucket.popleft()
        if len(bucket) >= count:
            raise HTTPException(429, "Try again in one minute.")
        bucket.append(now)


def init_db():
    with connection() as db:
        db.executescript(SCHEMA)


@contextmanager
def connection():
    db = sqlite3.connect(DATABASE, timeout=5)
    db.row_factory = sqlite3.Row
    db.execute("PRAGMA foreign_keys = ON")
    try:
        with db:
            yield db
    finally:
        db.close()


class Credentials(BaseModel):
    handle: str = Field(pattern=r"^[a-z0-9_]{3,24}$")
    password: str = Field(min_length=12, max_length=128)


def digest(value: str):
    return sha256(value.encode()).hexdigest()


def derive(password: str, salt: bytes):
    return scrypt(password.encode(), salt=salt, n=2**15, r=8, p=3,
                  dklen=32, maxmem=64 * 1024 * 1024)


def issue(db, handle):
    token = secrets.token_urlsafe(32)
    db.execute("DELETE FROM sessions WHERE expires <= ?", (int(time()),))
    db.execute("INSERT INTO sessions VALUES (?, ?, ?)",
               (digest(token), handle, int(time()) + 12 * 3600))
    return {"token": token}


@router.post("/register")
def register(data: Credentials, request: Request):
    limit("accounts", request.client.host, 10)
    salt = secrets.token_bytes(16)
    password = derive(data.password, salt)
    with connection() as db:
        try:
            db.execute("INSERT INTO accounts(handle,salt,password) VALUES (?,?,?)",
                       (data.handle, salt, password))
        except sqlite3.IntegrityError as exc:
            raise HTTPException(409, "Choose another username.") from exc
        return issue(db, data.handle)


@router.post("/login")
def login(data: Credentials, request: Request):
    limit("accounts", request.client.host, 10)
    with connection() as db:
        row = db.execute("SELECT salt,password FROM accounts WHERE handle=?", (data.handle,)).fetchone()
        candidate = derive(data.password, row["salt"] if row else secrets.token_bytes(16))
        if not row or not secrets.compare_digest(row["password"], candidate):
            raise HTTPException(401, "Check your username and password.")
        return issue(db, data.handle)


def current(authorization: str = Header(default="")):
    prefix, _, token = authorization.partition(" ")
    if prefix == "Bearer" and token:
        with connection() as db:
            row = db.execute("SELECT owner FROM sessions WHERE token=? AND expires>?",
                             (digest(token), int(time()))).fetchone()
            if row:
                return row["owner"]
    raise HTTPException(401, "Sign in again.")


User = Annotated[str, Depends(current)]


@router.post("/logout")
def logout(user: User, authorization: str = Header()):
    with connection() as db:
        db.execute("DELETE FROM sessions WHERE token=?", (digest(authorization.split(" ")[1]),))
    return {}


class Busy(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True)
    day: int = Field(ge=0, le=6)
    start: int = Field(ge=0, lt=1440)
    end: int = Field(gt=0, le=1440)

    @model_validator(mode="after")
    def ordered(self):
        if self.start >= self.end:
            raise ValueError("Start must precede end")
        return self


class Snapshot(BaseModel):
    model_config = ConfigDict(extra="forbid")
    intervals: list[Busy] | None = Field(max_length=300)


@router.post("/availability")
def publish(data: Snapshot, user: User):
    busy = None
    if data.intervals is not None:
        busy = json.dumps([item.model_dump() for item in data.intervals])
    with connection() as db:
        db.execute("UPDATE accounts SET busy=?,shared_at=? WHERE handle=?",
                   (busy, int(time()) if busy is not None else None, user))
    return {}


@router.post("/invite")
def invite(user: User):
    code = secrets.token_urlsafe(16)
    with connection() as db:
        db.execute("INSERT OR REPLACE INTO invites VALUES (?,?,?)",
                   (digest(code), user, int(time()) + 900))
    return {"code": code}


class Accept(BaseModel):
    code: str = Field(min_length=1, max_length=64)


@router.post("/accept")
def accept(data: Accept, user: User):
    limit("accept", user, 20)
    with connection() as db:
        # Consume once in the same transaction that establishes the friendship.
        row = db.execute("DELETE FROM invites WHERE code=? AND owner<>? AND expires>? RETURNING owner",
                         (digest(data.code), user, int(time()))).fetchone()
        if not row:
            raise HTTPException(400, "Invitation invalid or expired.")
        db.execute("INSERT OR IGNORE INTO friends VALUES (?,?)", sorted([row["owner"], user]))
    return {}


class Remove(BaseModel):
    handle: str = Field(pattern=r"^[a-z0-9_]{3,24}$")


@router.post("/remove")
def remove(data: Remove, user: User):
    with connection() as db:
        db.execute("DELETE FROM friends WHERE a=? AND b=?", sorted([data.handle, user]))
        db.execute("DELETE FROM invites WHERE owner=?", (user,))
    return {}


@router.get("/friends")
def friends(user: User):
    with connection() as db:
        rows = db.execute("""
            SELECT handle,busy,shared_at FROM accounts
            JOIN friends ON (a=? AND b=handle) OR (b=? AND a=handle)
            ORDER BY handle""", (user, user))
        friends = [{"handle": r["handle"], "intervals": json.loads(r["busy"]) if r["busy"] else None,
                    "shared_at": r["shared_at"]} for r in rows]
        own = db.execute("SELECT shared_at FROM accounts WHERE handle=?", (user,)).fetchone()
    return {"friends": friends, "shared_at": own["shared_at"],
            "handle": user, "tutor": bool(os.getenv("UNISYNC_TUTOR_MODEL"))}


Category = Literal["Market", "Lost & found", "Events", "Communities"]


class Message(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)
    body: str = Field(min_length=1, max_length=600)


class Post(Message):
    title: str = Field(min_length=1, max_length=80)
    category: Category


@router.post("/posts")
def post(data: Post, user: User):
    limit("write", user, 15)
    with connection() as db:
        db.execute("INSERT INTO posts(author, category, title, body, created) VALUES (?,?,?,?,?)",
                   (user, data.category, data.title, data.body, int(time())))
    return {}


@router.get("/posts")
def board(user: User):
    with connection() as db:
        rows = [dict(row) for row in db.execute("SELECT * FROM posts ORDER BY id DESC LIMIT 100")]
        for row in rows:
            row["replies"] = [dict(r) for r in db.execute(
                "SELECT * FROM replies WHERE post=? ORDER BY id DESC LIMIT 50", (row["id"],))]
    return {"posts": rows}


@router.post("/posts/{post_id}/reply")
def reply(post_id: int, data: Message, user: User):
    limit("write", user, 15)
    with connection() as db:
        try:
            db.execute("INSERT INTO replies(post,author,body,created) VALUES(?,?,?,?)",
                       (post_id, user, data.body, int(time())))
        except sqlite3.IntegrityError as exc:
            raise HTTPException(404, "Post no longer available.") from exc
    return {}


@router.post("/{kind}/{item_id}/delete")
def delete(kind: Literal["posts", "replies"], item_id: int, user: User):
    query = ("DELETE FROM posts WHERE id=? AND author=?" if kind == "posts"
             else "DELETE FROM replies WHERE id=? AND author=?")
    with connection() as db:
        if not db.execute(query, (item_id, user)).rowcount:
            raise HTTPException(404, "Item unavailable.")
    return {}


@router.post("/tutor")
async def tutor(data: Message, user: User):
    model = os.getenv("UNISYNC_TUTOR_MODEL")
    if not model:
        raise HTTPException(503, "No study model configured.")
    limit("tutor", user, 5)
    try:
        async with httpx.AsyncClient(timeout=30, trust_env=False) as client:
            response = await client.post("http://127.0.0.1:11434/api/generate", json={
                "model": model, "stream": False, "options": {"num_predict": 450},
                "system": "Tutor a university student. Explain one concept, give an example and one practice question. Do not claim access to records.",
                "prompt": data.body,
            })
            response.raise_for_status()
            answer = response.json()["response"].strip()
            if not answer:
                raise ValueError
            return {"answer": answer}
    except (httpx.HTTPError, ValueError, KeyError, AttributeError) as exc:
        raise HTTPException(503, "Study model unavailable. Try again later.") from exc
