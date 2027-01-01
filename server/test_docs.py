"""Keep the public instructions and linked screenshots consistent with the project."""
import re
import unittest

from tool.update_readme import ROOT, read, render


class DocumentationTest(unittest.TestCase):
    def test_generated_reference(self):
        text = read("README.md")
        self.assertEqual(text, render(text), "Run python -m tool.update_readme")
        self.assertIn('UNISYNC_SHEET_ID', text)
        self.assertIn('UNISYNC_API', text)
        for module in ("server/identity.py", "server/campus.py", "server/sheets.py"):
            for name in re.findall(r'os\.(?:getenv|environ\.get)\("([A-Z_]+)"', read(module)):
                self.assertIn(f"`{name}`", text, f"Document {name} in README.md")

    def test_local_links_and_images(self):
        text = read("README.md")
        paths = re.findall(r'\]\(([^)]+)\)|(?:src|href)="([^"]+)"', text)
        self.assertTrue(paths)
        for link, source in paths:
            path = (link or source).split("#", 1)[0]
            if path and "://" not in path:
                with self.subTest(path=path):
                    self.assertTrue((ROOT / path).exists(), f"Missing README target {path}")
