import unittest
from unittest.mock import patch

from fastapi import HTTPException

from server import sheets


class SheetRelayTest(unittest.TestCase):
    def setUp(self):
        sheets._fetch.cache_clear()
        self.addCleanup(sheets._fetch.cache_clear)

    @patch("server.sheets.build_opener")
    def test_only_known_days_and_no_caller_urls(self, create):
        opener = create.return_value
        read = opener.open.return_value.__enter__.return_value.read
        read.side_effect = [
            b'items.push({name: "Monday", pageUrl: "unused", gid: "321"})',
            b"<table><tr><td>Example</td></tr></table>",
        ]
        self.assertIn("Example", sheets._fetch("321", 1))
        self.assertIn("Example", sheets._fetch("321", 1))
        with self.assertRaises(HTTPException):
            sheets._fetch("404", 1)
        self.assertEqual(opener.open.call_count, 2)
        opener.open.assert_called_with(sheets.ROOT + "/sheet?headers=true&gid=321", timeout=18)
        with patch("server.sheets.monotonic", return_value=900):
            response = sheets.timetable("321", "Tester")
        self.assertEqual(response.headers["X-Content-Type-Options"], "nosniff")
        self.assertTrue(response.headers["Content-Type"].startswith("text/plain"))
        self.assertIn(b"Example", response.body)

    @patch("server.sheets.build_opener")
    def test_sign_in_page_is_not_a_timetable(self, create):
        create.return_value.open.return_value.__enter__.return_value.read.return_value = b"Sign in"
        with self.assertRaises(HTTPException) as ctx:
            sheets._fetch("index", 1)
        self.assertEqual(ctx.exception.status_code, 502)
