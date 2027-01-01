import io
import unittest
import tempfile
from unittest.mock import patch
from server import campus
from pathlib import Path

from fastapi.testclient import TestClient
from PIL import Image, ImageDraw, ImageFont

from server.app import app
from server.test_identity import fixture_user


class ScanTest(unittest.TestCase):
    def setUp(self):
        tmp = self.enterContext(tempfile.TemporaryDirectory())
        self.enterContext(patch.object(campus, "DATABASE", Path(tmp) / "test.sqlite"))

    def test_invalid_images(self):
        with TestClient(app) as client:
            client.headers.update(fixture_user("Scanner"))
            self.assertEqual(client.post("/api/scan", content=b"invalid").status_code, 422)
            self.assertEqual(client.post("/api/scan", content=b"x" * 5242881).status_code, 413)

    def test_two_rows(self):
        image = Image.new("RGB", (1100, 220), "white")
        draw = ImageDraw.Draw(image)
        font = ImageFont.truetype(str(Path(__file__).resolve().parents[1] / "assets/Manrope.ttf"), 42)
        draw.multiline_text((30, 30), "Mon 09:00-10:30 Algebra\nWed 13:30-14:30 Physics",
                            font=font, fill="black", spacing=30)
        buf = io.BytesIO()
        image.save(buf, format="PNG")
        with TestClient(app) as client:
            client.headers.update(fixture_user("Scanner"))
            result = client.post("/api/scan", content=buf.getvalue())
            self.assertEqual(result.status_code, 200, result.text)
            self.assertIn("Algebra", result.json()["text"])
            self.assertIn("Physics", result.json()["text"])
