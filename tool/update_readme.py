"""Regenerate source-backed README sections with python -m tool.update_readme."""
import argparse
from pathlib import Path
import re

from server.app import app

ROOT = Path(__file__).resolve().parents[1]
README = ROOT / "README.md"

# Each new endpoint needs a short reader-facing description before release.
ENDPOINTS = {
    "POST /api/register": "Create a pilot account and issue a session.",
    "POST /api/login": "Sign in with a handle and password.",
    "POST /api/logout": "Revoke the current session.",
    "POST /api/availability": "Replace the shared busy intervals or stop sharing with `null`.",
    "POST /api/invite": "Generate a single-use friend code valid for 15 minutes.",
    "POST /api/accept": "Redeem a friend code.",
    "POST /api/remove": "Remove a friend by handle.",
    "GET /api/friends": "List friends, shared schedules, share times and tutor availability.",
    "POST /api/posts": "Publish a campus notice.",
    "GET /api/posts": "Read up to 100 posts and 50 replies per post.",
    "POST /api/posts/{post_id}/reply": "Reply to an existing notice.",
    "POST /api/{kind}/{item_id}/delete": "Delete your own post or reply. Use `posts` or `replies` as the kind.",
    "POST /api/tutor": "Ask the configured study model a question.",
    "GET /api/timetable/{tab}": "Read the index or a permitted daily tab from the configured sheet.",
    "POST /api/scan": "Send the raw bytes of one PNG or JPEG and receive recognized text.",
}


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def find(pattern, path):
    match = re.search(pattern, read(path), flags=re.MULTILINE)
    if not match:
        raise ValueError(f"Cannot find {pattern} in {path}")
    return match.group(1)


def replace(text, name, content):
    start = f"<!-- begin {name} -->"
    end = f"<!-- end {name} -->"
    if text.count(start) != 1 or text.count(end) != 1:
        raise ValueError(f"Expected one pair of README markers for {name}.")
    before, rest = text.split(start)
    _, after = rest.split(end)
    return f"{before}{start}\n\n{content}\n\n{end}{after}"


def api_reference():
    lines = [
        "| Request | Sign-in required | Purpose |",
        "| --- | --- | --- |",
    ]
    for path, methods in sorted(app.openapi()["paths"].items()):
        for method, spec in sorted(methods.items()):
            if method not in {"get", "post", "patch", "delete", "put", "head", "options", "trace"}:
                continue
            key = f"{method.upper()} {path}"
            if key not in ENDPOINTS:
                raise ValueError(f"Describe {key} in tool/update_readme.py")
            protected = any(p["in"] == "header" and p["name"].lower() == "authorization"
                            for p in spec.get("parameters", []))
            lines.append(f"| `{key}` | {'Yes' if protected else 'No'} | {ENDPOINTS[key]} |")
    return "\n".join(lines)


def render(text):
    version = find(r"^version: (.+)$", "pubspec.yaml")
    sdk = find(r'^  sdk: "(.+)"$', "pubspec.yaml")
    text = replace(text, "build", f"**App version** `{version}` · **Dart SDK** `{sdk}`")
    rows = ["| Colour | Hex | Use |", "| --- | --- | --- |"]
    for name, label, use in [
        ("beige", "Beige", "Page backgrounds and light paper surfaces"),
        ("brown", "Brown", "Headings, selections, primary buttons and busy periods"),
        ("tan", "Light brown", "Free periods, time dividers and accents"),
    ]:
        value = find(r"^const " + name + r" = Color\(0xff([0-9a-f]{6})\);", "lib/palette.dart")
        rows.append(f"| {label} | `#{value.upper()}` | {use} |")
    text = replace(text, "palette", "\n".join(rows))
    sheet = find(r"defaultValue: '([-\w]+)'", "lib/fast_sheet.dart")
    text = replace(text, "sheet", f"[Open the configured Computing timetable](https://docs.google.com/spreadsheets/d/{sheet}/edit)")
    return replace(text, "routes", api_reference())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Report drift without changing files.")
    args = parser.parse_args()
    current = README.read_text(encoding="utf-8")
    updated = render(current)
    if updated == current:
        print("README source references are current.")
    elif args.check:
        raise SystemExit("Run python -m tool.update_readme to refresh README.md")
    else:
        README.write_text(updated, encoding="utf-8")
        print("Updated README.md")


if __name__ == "__main__":
    main()
