"""Single-campus pilot. Serve the Flutter build and the optional API together."""
import io
import subprocess
from pathlib import Path

from fastapi import FastAPI, HTTPException, Request
from fastapi.staticfiles import StaticFiles
from PIL import Image, ImageOps
from starlette.concurrency import run_in_threadpool

app = FastAPI(title="UniSync")
MAX_BYTES = 5 * 1024 * 1024


def read_image(raw: bytes) -> str:
    # Normalize decoded pixels before passing them to OCR. Never persist uploads.
    try:
        with Image.open(io.BytesIO(raw), formats=["JPEG", "PNG"]) as image:
            if image.width * image.height > 12_000_000:
                raise HTTPException(413, "Crop the image to under 12 megapixels.")
            image = ImageOps.exif_transpose(image).convert("L")
            image.thumbnail((3200, 3200))
            buf = io.BytesIO()
            ImageOps.autocontrast(image).save(buf, format="PNG")
    except (OSError, ValueError, Image.DecompressionBombError) as exc:
        raise HTTPException(422, "Choose a readable PNG or JPEG.") from exc
    try:
        result = subprocess.run(
            ["tesseract", "stdin", "stdout", "-l", "eng", "--psm", "6"],
            input=buf.getvalue(), capture_output=True, timeout=15, check=True,
        )
    except (OSError, subprocess.SubprocessError) as exc:
        raise HTTPException(503, "Scanner unavailable. Paste text instead.") from exc
    text = result.stdout.decode("utf-8").strip()
    if not text or len(text) > 12000:
        raise HTTPException(422, "Crop to a few clear rows or paste text instead.")
    return text


@app.post("/api/scan")
async def scan(request: Request):
    raw = bytearray()
    async for part in request.stream():
        if len(raw) + len(part) > MAX_BYTES:
            raise HTTPException(413, "Choose a PNG or JPEG up to 5 MB.")
        raw.extend(part)
    return {"text": await run_in_threadpool(read_image, bytes(raw))}


web = Path(__file__).resolve().parents[1] / "build" / "web"
if web.is_dir():
    app.mount("/", StaticFiles(directory=web, html=True), name="web")
