"""Pack the connected preview without secrets, test fixtures, or a database."""

from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile


def main():
    root = Path(__file__).resolve().parents[1]
    web = root / "build/web"
    if not (web / "main.dart.js").is_file():
        raise SystemExit("Build the connected Flutter web client first.")
    files = [
        root / "server" / name
        for name in (
            "__init__.py",
            "app.py",
            "identity.py",
            "campus.py",
            "chats.py",
            "sheets.py",
            "requirements.txt",
        )
    ]
    output = root / "build/UniSync-server.zip"
    with ZipFile(output, "w", compression=ZIP_DEFLATED) as bundle:
        for path in files + sorted(web.rglob("*")):
            if not path.is_file() or path.is_symlink() or path.name.startswith("."):
                continue
            if path.name.endswith((".map", ".db", ".pem", ".key")) or ".sqlite" in path.name:
                continue
            bundle.write(path, path.relative_to(root))
    print(output)


if __name__ == "__main__":
    main()
