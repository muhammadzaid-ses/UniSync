import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from fastapi.testclient import TestClient

from server import campus
from server.app import app
from server.test_identity import fixture_user


class ChatTest(unittest.TestCase):
    def setUp(self):
        tmp = self.enterContext(tempfile.TemporaryDirectory())
        self.enterContext(patch.object(campus, "DATABASE", Path(tmp) / "test.sqlite"))
        self.enterContext(patch.object(campus, "_windows", campus.defaultdict(campus.deque)))
        self.client = self.enterContext(TestClient(app))
        self.me = fixture_user("Zaid_25")
        self.friend = fixture_user("Hira")
        self.other = fixture_user("Ali")
        code = self.post("invite", {}, self.me).json()
        self.assertEqual(self.post("accept", code, self.friend).status_code, 200)

    def post(self, path, data, h):
        return self.client.post("/api/" + path, json=data, headers=h)

    def get(self, path, h):
        return self.client.get("/api/" + path, headers=h)

    def test_private_direct_chat_sender_identity_and_removal(self):
        data = {"direct": True, "members": ["Hira"]}
        self.assertEqual(self.post("chats", data, self.other).status_code, 403)
        self.assertEqual(self.post("chats", {**data, "name": "Fake"}, self.me).status_code, 422)
        chat = self.post("chats", data, self.me).json()["id"]
        self.assertEqual(self.post("chats", data, self.me).json()["id"], chat)
        self.assertEqual(self.get("chats", self.friend).json()["chats"][0]["name"], "Zaid_25")
        path = f"chats/{chat}/messages"
        msg = {"body": "Meet at noon?", "nonce": "a" * 24}
        self.assertEqual(self.post(path, {**msg, "sender": "Ali"}, self.me).status_code, 422)
        self.assertEqual(self.post(path, msg, self.other).status_code, 404)
        self.assertEqual(self.get(path, self.other).status_code, 404)
        for _ in range(2):
            self.assertEqual(self.post(path, msg, self.me).status_code, 200)
        messages = self.get(path, self.friend).json()["messages"]
        self.assertEqual(len(messages), 1)
        self.assertEqual(messages[0]["sender"], "Zaid_25")
        self.assertEqual(self.get(path + "?after=1", self.friend).json()["messages"], [])
        self.post("remove", {"handle": "Hira"}, self.me)
        self.assertEqual(self.get(path, self.friend).status_code, 404)
        self.assertEqual(self.post(path, msg, self.me).status_code, 404)

    def test_group_invitation_cannot_be_renamed_or_reused(self):
        data = {"direct": False, "name": "Networks", "members": ["Hira"]}
        self.assertEqual(self.post("chats", {**data, "members": ["hira"]}, self.me).status_code, 403)
        self.assertEqual(
            self.post("chats", {**data, "aliases": {"Hira": "Fake"}}, self.me).status_code, 422
        )
        group = self.post("chats", data, self.me).json()["id"]
        path = f"chats/{group}/membership"
        self.assertEqual(self.post(path, {"action": "decline"}, self.friend).status_code, 200)
        self.assertEqual(self.post(path, {"action": "accept"}, self.friend).status_code, 404)
        self.assertEqual(self.get("chats", self.friend).json()["chats"], [])
        self.post("chats", data, self.me)
        self.post("remove", {"handle": "Hira"}, self.me)
        self.assertEqual(self.get("chats", self.friend).json()["chats"], [])

    def test_group_invites_consent_and_history(self):
        data = {"direct": False, "name": "Calculus", "members": ["Hira"]}
        self.assertEqual(self.post("chats", {**data, "members": ["Ali"]}, self.me).status_code, 403)
        chat = self.post("chats", data, self.me).json()["id"]
        path = f"chats/{chat}/messages"
        decision = f"chats/{chat}/membership"
        for n in range(51):
            self.post(path, {"body": f"Test {n}", "nonce": f"{n:020d}"}, self.me)
        pending = self.get("chats", self.friend).json()["chats"][0]
        self.assertTrue(pending["pending"])
        self.assertNotIn("last", pending)
        self.assertEqual(self.get(path, self.friend).status_code, 404)
        self.assertEqual(self.post(decision, {"action": "accept"}, self.other).status_code, 404)
        self.assertEqual(self.post(decision, {"action": "accept"}, self.friend).status_code, 200)
        history = self.get(path, self.friend).json()
        self.assertEqual(history["chat"]["members"], ["Hira", "Zaid_25"])
        self.assertTrue(history["more"])
        self.assertEqual(len(history["messages"]), 50)
        self.assertEqual(
            self.get(path + "?before=2", self.friend).json()["messages"][0]["body"], "Test 0"
        )
        self.assertEqual(self.post(decision, {"action": "leave"}, self.friend).status_code, 200)
        self.assertEqual(self.get(path, self.friend).status_code, 404)
