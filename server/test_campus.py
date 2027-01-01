import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch, AsyncMock

from fastapi.testclient import TestClient
import httpx

from server import campus
from server.app import app


class CampusTest(unittest.TestCase):
    def setUp(self):
        tmp = self.enterContext(tempfile.TemporaryDirectory())
        self.enterContext(patch.object(campus, "DATABASE", Path(tmp) / "test.sqlite"))
        self.enterContext(patch.object(campus, "_windows", campus.defaultdict(campus.deque)))
        self.client = self.enterContext(TestClient(app))
        self.me = self.register("alice")
        self.other = self.register("sana")

    def register(self, handle):
        result = self.client.post("/api/register", json={"handle": handle, "password": "unit-test-phrase"})
        self.assertEqual(result.status_code, 200, result.text)
        return {"Authorization": "Bearer " + result.json()["token"]}

    def test_sessions(self):
        self.assertEqual(self.client.get("/api/friends").status_code, 401)
        self.client.post("/api/logout", headers=self.me)
        self.assertEqual(self.client.get("/api/friends", headers=self.me).status_code, 401)
        for password, status in [("bad", 422), ("incorrect-secret", 401), ("unit-test-phrase", 200)]:
            result = self.client.post("/api/login", json={"handle": "alice", "password": password})
            self.assertEqual(result.status_code, status)
            self.assertNotIn(password, result.text)
            self.assertEqual(result.headers["Cache-Control"], "no-store")

    def test_grant_snapshot_and_revocation(self):
        def friends():
            return self.client.get("/api/friends", headers=self.other).json()["friends"]

        def publish(slots):
            return self.client.post("/api/availability", json={"intervals": slots}, headers=self.me)

        slot = {"day": 0, "start": 480, "end": 600}
        self.assertEqual(publish([{**slot, "room": "C-101"}]).status_code, 422)
        self.assertEqual(publish([{**slot, "start": 700}]).status_code, 422)
        self.assertEqual(publish([slot]).status_code, 200)
        self.assertEqual(friends(), [])
        invite = self.client.post("/api/invite", headers=self.me).json()
        self.assertEqual(self.client.post("/api/accept", json=invite, headers=self.me).status_code, 400)
        self.assertEqual(self.client.post("/api/accept", json=invite, headers=self.other).status_code, 200)
        self.assertEqual(self.client.post("/api/accept", json=invite, headers=self.other).status_code, 400)
        self.assertEqual(friends()[0]["intervals"], [slot])
        publish(None)
        self.assertIsNone(friends()[0]["intervals"])
        publish([])
        self.assertEqual(friends()[0]["intervals"], [])
        self.client.post("/api/remove", json={"handle": "sana"}, headers=self.me)
        self.assertEqual(friends(), [])

    def test_discussion_and_ownership(self):
        data = {"category": "Market", "title": "Book", "body": "DSA workbook"}
        self.assertEqual(self.client.post("/api/posts", json=data).status_code, 401)
        self.client.post("/api/posts", json=data, headers=self.me)
        self.client.post("/api/posts/1/reply", json={"body": "Available?"}, headers=self.other)
        feed = self.client.get("/api/posts", headers=self.me).json()["posts"]
        self.assertEqual(feed[0]["replies"][0]["author"], "sana")
        self.assertEqual(self.client.post("/api/posts/1/delete", headers=self.other).status_code, 404)
        self.assertEqual(self.client.post("/api/posts/1/delete", headers=self.me).status_code, 200)
        self.assertEqual(self.client.get("/api/posts", headers=self.me).json()["posts"], [])

    def test_tutor_is_optional_and_only_receives_question(self):
        data = {"body": "Explain AVL rotations."}
        with patch.dict(os.environ, {"UNISYNC_TUTOR_MODEL": ""}):
            self.assertEqual(self.client.post("/api/tutor", headers=self.me, json=data).status_code, 503)
        ok = httpx.Response(200, json={"response": "Example reply"}, request=httpx.Request("POST", "http://localhost"))
        with patch.dict(os.environ, {"UNISYNC_TUTOR_MODEL": "test"}), \
             patch.object(httpx.AsyncClient, "post", new=AsyncMock(return_value=ok)) as model:
            response = self.client.post("/api/tutor", headers=self.me, json=data)
            self.assertEqual(response.json()["answer"], "Example reply")
            self.assertEqual(model.call_args.kwargs["json"]["prompt"], data["body"])
