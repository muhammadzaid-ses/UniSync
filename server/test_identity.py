import json
import os
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import httpx
from fastapi.testclient import TestClient

from server import campus
from server.app import app


def fixture_user(name):
    """Seed only an isolated test database, never the application server."""
    with campus.connection() as db:
        db.execute("INSERT INTO accounts(handle,salt,password) VALUES (?,X'',X'')", (name,))
        db.execute("INSERT INTO phone_identities VALUES (?,?,?)", ("test-" + name, name, name.lower()))
        return {"Authorization": "Bearer " + campus.issue(db, name)["token"]}


class IdentityTest(unittest.TestCase):
    def setUp(self):
        tmp = self.enterContext(tempfile.TemporaryDirectory())
        self.enterContext(patch.object(campus, "DATABASE", Path(tmp) / "test.sqlite"))
        self.enterContext(patch.object(campus, "_windows", campus.defaultdict(campus.deque)))
        self.enterContext(
            patch.dict(
                os.environ,
                {
                    "UNISYNC_PHONE_KEY": "test" * 16,
                    "TWILIO_ACCOUNT_SID": "AC" + "1" * 32,
                    "TWILIO_VERIFY_SERVICE_SID": "VA" + "2" * 32,
                    "TWILIO_AUTH_TOKEN": "test",
                },
            )
        )
        self.client = self.enterContext(TestClient(app))
        self.sid = "VE" + "3" * 32
        self.mock = self.enterContext(patch.object(httpx, "post", side_effect=self.provider))

    def provider(self, url, **kwargs):
        data = kwargs["data"]
        if url.endswith("/Verifications"):
            self.assertEqual(data["Channel"], "sms")
            status = "pending"
        else:
            self.assertTrue(url.endswith("/VerificationCheck"))
            self.assertEqual(data["VerificationSid"], self.sid)
            status = "approved" if data["Code"] == "654321" else "pending"
        return httpx.Response(
            200, json={"status": status, "sid": self.sid}, request=httpx.Request("POST", url)
        )

    def challenge(self, phone="+12025550101"):
        sent = self.client.post("/api/auth/send", json={"phone": phone})
        self.assertEqual(sent.status_code, 200, sent.text)
        self.assertNotIn(phone, sent.text)
        self.assertNotIn("654321", sent.text)
        return sent.json()["challenge"]

    def verify(self, challenge, code="654321"):
        return self.client.post("/api/auth/verify", json={"challenge": challenge, "code": code})

    def test_signup_signout_recovery_and_no_password(self):
        self.assertIn(self.client.post("/api/register", json={}).status_code, (404, 405))
        self.assertIn(self.client.post("/api/login", json={}).status_code, (404, 405))
        c = self.challenge()
        self.assertEqual(self.verify(c, "123456").status_code, 400)
        setup = self.verify(c).json()
        self.assertNotIn("token", setup)
        self.assertEqual(self.verify(c).status_code, 400)
        data = {**setup, "nickname": "Zaid_25"}
        self.assertEqual(
            self.client.post("/api/auth/profile", json={**data, "nickname": "!!"}).status_code, 422
        )
        account = self.client.post("/api/auth/profile", json=data).json()
        self.assertEqual(self.client.post("/api/auth/profile", json=data).status_code, 400)
        h = {"Authorization": "Bearer " + account["token"]}
        self.assertEqual(self.client.get("/api/planner", headers=h).json()["handle"], "Zaid_25")
        self.client.post("/api/logout", headers=h)
        self.assertEqual(self.client.get("/api/planner", headers=h).status_code, 401)
        with campus.connection() as db:
            self.assertNotIn("+12025550101", " ".join(db.iterdump()))
            db.execute("DELETE FROM phone_requests")
        again = self.verify(self.challenge()).json()
        self.assertEqual(again["handle"], "Zaid_25")
        self.assertNotEqual(account["token"], again["token"])

    def test_cooldown_attempts_expiry_and_no_bypass(self):
        c = self.challenge()
        self.assertEqual(
            self.client.post("/api/auth/send", json={"phone": "+12025550101"}).status_code, 429
        )
        for _ in range(5):
            self.assertEqual(self.verify(c, "000000").status_code, 400)
        self.assertEqual(self.verify(c).status_code, 400)
        self.assertEqual(self.mock.call_count, 6)
        c = self.challenge("+12025550102")
        with campus.connection() as db:
            db.execute("UPDATE phone_challenges SET expires=1")
        self.assertEqual(self.verify(c).status_code, 400)
        with patch.dict(os.environ, {"TWILIO_AUTH_TOKEN": ""}):
            self.assertEqual(
                self.client.post("/api/auth/send", json={"phone": "+12025550103"}).status_code, 503
            )
        for path in ("planner", "chats", "friends", "timetable/index", "chats/1/messages"):
            self.assertEqual(self.client.get("/api/" + path).status_code, 401)
        self.assertEqual(self.client.post("/api/scan", content=b"bad").status_code, 401)

    def test_sms_configuration_probe_is_private_and_never_sends(self):
        response = self.client.get("/api/auth/status")
        self.assertEqual(response.json(), {"configured": True})
        self.assertEqual(response.headers["cache-control"], "no-store")
        for name in (
            "UNISYNC_PHONE_KEY",
            "TWILIO_ACCOUNT_SID",
            "TWILIO_VERIFY_SERVICE_SID",
            "TWILIO_AUTH_TOKEN",
        ):
            with patch.dict(os.environ, {name: ""}):
                self.assertEqual(self.client.get("/api/auth/status").json(), {"configured": False})
                result = self.client.post("/api/auth/send", json={"phone": "+12025550101"})
                self.assertEqual(result.status_code, 503)
        with campus.connection() as db:
            self.assertEqual(db.execute("SELECT COUNT(*) FROM phone_requests").fetchone()[0], 0)
        self.mock.assert_not_called()

    def test_only_an_approved_matching_check_opens_an_account(self):
        challenge = self.challenge()
        self.mock.side_effect = None
        self.mock.return_value = httpx.Response(
            200,
            json={"status": "approved", "sid": "VE" + "8" * 32},
            request=httpx.Request("POST", "https://example.org/check"),
        )
        self.assertEqual(self.verify(challenge).status_code, 400)
        self.mock.side_effect = httpx.ReadTimeout("timeout")
        result = self.verify(challenge)
        self.assertEqual(result.status_code, 503)
        self.assertNotIn(challenge, result.text)
        self.assertEqual(result.headers["cache-control"], "no-store")

    def test_expired_sessions_and_pre_phone_accounts_are_denied(self):
        signed = fixture_user("Mina")
        with campus.connection() as db:
            db.execute("UPDATE sessions SET expires=1")
            db.execute("INSERT INTO accounts(handle,salt,password) VALUES ('Legacy',X'',X'')")
            legacy = campus.issue(db, "Legacy")
        self.assertEqual(self.client.get("/api/planner", headers=signed).status_code, 401)
        h = {"Authorization": "Bearer " + legacy["token"]}
        self.assertEqual(self.client.get("/api/chats", headers=h).status_code, 401)
        ticket = self.verify(self.challenge()).json()
        result = self.client.post("/api/auth/profile", json={**ticket, "nickname": "legacy"})
        self.assertEqual(result.status_code, 409)

    def test_nickname_cannot_be_claimed_by_someone_else(self):
        fixture_user("OriginalName")
        ticket = self.verify(self.challenge()).json()
        conflict = self.client.post("/api/auth/profile", json={**ticket, "nickname": "originalname"})
        self.assertEqual(conflict.status_code, 409)
        valid = self.client.post("/api/auth/profile", json={**ticket, "nickname": "Different_Name"})
        self.assertEqual(valid.status_code, 200)

    def test_account_isolation_and_conflicting_saves(self):
        one, two = fixture_user("Zaid"), fixture_user("Hira")
        snapshot = json.dumps({"names": {"0": "Zaid"}, "entries": [], "selected": [0]})
        data = {"revision": 0, "snapshot": snapshot}
        save = lambda h: self.client.post("/api/planner", json=data, headers=h)
        self.assertEqual(save(one).json()["revision"], 1)
        self.assertEqual(save(one).status_code, 409)
        self.assertEqual(save(two).status_code, 422)
        self.assertEqual(self.client.get("/api/planner", headers=one).json()["snapshot"], snapshot)
        self.assertIsNone(self.client.get("/api/planner", headers=two).json()["snapshot"])
        self.assertNotIn("snapshot", self.client.get("/api/planner?since=1", headers=one).json())
        data["revision"] = 1
        self.assertEqual(save(one).json()["revision"], 2)
