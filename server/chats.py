"""Private chats and opt-in study groups with server-owned membership."""

from time import time
from typing import Literal

from fastapi import APIRouter, HTTPException, Query
from pydantic import Field

from . import campus
from .identity import Payload

router = APIRouter(prefix="/api")
SCHEMA = """
CREATE TABLE IF NOT EXISTS chats (
    id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, pair TEXT UNIQUE,
    creator TEXT NOT NULL REFERENCES phone_identities(handle), created INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS chat_members (
    chat INTEGER NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
    handle TEXT NOT NULL REFERENCES phone_identities(handle), joined INTEGER NOT NULL,
    PRIMARY KEY(chat,handle)
);
CREATE INDEX IF NOT EXISTS chat_inbox ON chat_members(handle,chat);
CREATE TABLE IF NOT EXISTS chat_messages (
    id INTEGER PRIMARY KEY AUTOINCREMENT, chat INTEGER NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
    sender TEXT NOT NULL REFERENCES phone_identities(handle), body TEXT NOT NULL,
    sent INTEGER NOT NULL, nonce TEXT NOT NULL, UNIQUE(chat,sender,nonce)
);
CREATE INDEX IF NOT EXISTS chat_history ON chat_messages(chat,id);
"""


def friends(db, a, b):
    return db.execute("SELECT 1 FROM friends WHERE a=? AND b=?", sorted([a, b])).fetchone()


def summary(db, room, user, pending=False):
    members = [
        r[0]
        for r in db.execute(
            "SELECT handle FROM chat_members WHERE chat=? AND joined=1 ORDER BY handle COLLATE NOCASE",
            (room["id"],),
        )
    ]
    direct = room["pair"] is not None
    title = room["name"]
    if direct:
        title = next((m for m in members if m != user), None)
        if title is None or not friends(db, user, title):
            return None
    info = {
        "id": room["id"],
        "name": title,
        "direct": direct,
        "members": members,
        "creator": room["creator"],
        "pending": pending,
    }
    if not pending:
        last = db.execute(
            "SELECT id,sender,body,sent FROM chat_messages WHERE chat=? ORDER BY id DESC LIMIT 1",
            (room["id"],),
        ).fetchone()
        info["last"] = dict(last) if last else None
    return info


def require_room(db, chat, user):
    room = db.execute(
        """
        SELECT c.* FROM chats c JOIN chat_members m ON c.id=m.chat
        WHERE c.id=? AND m.handle=? AND m.joined=1
    """,
        (chat, user),
    ).fetchone()
    if not room or not summary(db, room, user):
        raise HTTPException(404, "Chat unavailable.")
    return room


@router.get("/chats")
def inbox(user: campus.User):
    with campus.connection() as db:
        rows = db.execute(
            """
            SELECT c.*,m.joined FROM chats c JOIN chat_members m ON c.id=m.chat
            WHERE m.handle=? ORDER BY c.id DESC
        """,
            (user,),
        )
        items = [item for row in rows if (item := summary(db, row, user, not row["joined"]))]
    items.sort(key=lambda r: (r["pending"], (r.get("last") or {}).get("id", 0)), reverse=True)
    return {"chats": items}


class NewChat(Payload):
    direct: bool
    members: list[str] = Field(min_length=1, max_length=24)
    name: str = Field(default="", max_length=55)


@router.post("/chats")
def create(data: NewChat, user: campus.User):
    campus.limit("new-chat", user, 12)
    others = set(data.members)
    if (
        user in others
        or len(others) != len(data.members)
        or (data.direct and (len(others) != 1 or data.name))
        or (not data.direct and (not data.name or not data.name.isprintable()))
    ):
        raise HTTPException(422, "Choose friends and a valid chat type.")
    with campus.connection() as db:
        db.execute("BEGIN IMMEDIATE")
        for handle in others:
            if (
                not friends(db, handle, user)
                or not db.execute("SELECT 1 FROM phone_identities WHERE handle=?", (handle,)).fetchone()
            ):
                raise HTTPException(403, "Only connected friends can be invited.")
        pair = "|".join(sorted([user, *others])) if data.direct else None
        if pair:
            existing = db.execute("SELECT id FROM chats WHERE pair=?", (pair,)).fetchone()
            if existing:
                return {"id": existing[0]}
        chat = db.execute(
            "INSERT INTO chats(name,pair,creator,created) VALUES (?,?,?,?)",
            (data.name, pair, user, int(time())),
        ).lastrowid
        db.execute("INSERT INTO chat_members VALUES (?,?,1)", (chat, user))
        db.executemany(
            "INSERT INTO chat_members VALUES (?,?,?)", [(chat, h, int(data.direct)) for h in others]
        )
    return {"id": chat}


class Decision(Payload):
    action: Literal["accept", "decline", "leave"]


@router.post("/chats/{chat}/membership")
def membership(chat: int, data: Decision, user: campus.User):
    with campus.connection() as db:
        db.execute("BEGIN IMMEDIATE")
        room = db.execute(
            """
            SELECT c.*,m.joined FROM chats c JOIN chat_members m ON m.chat=c.id
            WHERE c.id=? AND m.handle=? AND c.pair IS NULL
        """,
            (chat, user),
        ).fetchone()
        if not room or bool(room["joined"]) != (data.action == "leave"):
            raise HTTPException(404, "Group or invitation unavailable.")
        if data.action == "accept":
            if not friends(db, user, room["creator"]):
                raise HTTPException(403, "The invitation is no longer available.")
            db.execute("UPDATE chat_members SET joined=1 WHERE chat=? AND handle=?", (chat, user))
        else:
            db.execute("DELETE FROM chat_members WHERE chat=? AND handle=?", (chat, user))
            if room["creator"] == user:
                db.execute("DELETE FROM chat_members WHERE chat=? AND joined=0", (chat,))
            if not db.execute(
                "SELECT 1 FROM chat_members WHERE chat=? AND joined=1", (chat,)
            ).fetchone():
                db.execute("DELETE FROM chats WHERE id=?", (chat,))
    return {}


@router.get("/chats/{chat}/messages")
def history(chat: int, user: campus.User, before: int = Query(0, ge=0), after: int = Query(0, ge=0)):
    if before and after:
        raise HTTPException(422, "Choose one direction.")
    with campus.connection() as db:
        room = require_room(db, chat, user)
        direction = "ASC" if after else "DESC"
        rows = db.execute(
            f"""
            SELECT id,sender,body,sent FROM chat_messages
            WHERE chat=? AND id>? AND (?=0 OR id<?) ORDER BY id {direction} LIMIT 51
        """,
            (chat, after, before, before),
        ).fetchall()
        page = [dict(row) for row in rows[:50]]
        return {
            "chat": summary(db, room, user),
            "messages": page if after else page[::-1],
            "more": len(rows) > 50,
        }


class Message(Payload):
    body: str = Field(min_length=1, max_length=2000)
    nonce: str = Field(pattern=r"^[A-Za-z0-9_-]{16,80}$")


@router.post("/chats/{chat}/messages")
def send(chat: int, data: Message, user: campus.User):
    campus.limit("messages", user, 60)
    with campus.connection() as db:
        db.execute("BEGIN IMMEDIATE")
        require_room(db, chat, user)
        db.execute(
            """INSERT OR IGNORE INTO chat_messages(chat,sender,body,sent,nonce)
                      VALUES (?,?,?,?,?)""",
            (chat, user, data.body, int(time()), data.nonce),
        )
        saved = db.execute(
            "SELECT id FROM chat_messages WHERE chat=? AND sender=? AND nonce=?",
            (chat, user, data.nonce),
        ).fetchone()
        return {"id": saved[0]}
