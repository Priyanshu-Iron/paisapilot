"""Send one made-up receipt, recap, read-back and pair to the real Sarvam, once each.

Costs about ₹2. Uses SARVAM_API_KEY from the environment. Prints the time taken and the usage that
Sarvam reports. Nothing here belongs to a real person: the receipt is drawn below and the recap is
a bundled recording in a computer voice.

    uv run --with pillow --env-file .env python scripts/live_capture_check.py
"""

import asyncio
import io
import os
import sys
import time
from collections.abc import Awaitable

import httpx
from PIL import Image, ImageDraw, ImageFont

from paisapilot_gateway.capture import DecideRequest, ReadAloud
from paisapilot_gateway.sarvam import ClassifierError, SarvamClassifier
from paisapilot_gateway.uploads import Upload
from paisapilot_gateway.voice import recording

# Both have the rupee sign.
FONTS = (
    "/System/Library/Fonts/Geneva.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
)
RECEIPT = [
    (44, "Payment Successful"),
    (96, "₹73"),
    (40, "Paid to MIRA FERN"),
    (30, "mira.fern@example"),
    (30, "26 December 2026, 8:15 pm"),
    (30, "UPI Ref No: 000000000073"),
    (30, "Debited from Sample Bank XX1234"),
    (30, "Cashback earned ₹5"),
    (26, "SAMPLE. NOT A REAL PAYMENT"),
]


def receipt() -> bytes:
    font = next(path for path in FONTS if os.path.exists(path))
    page = Image.new("RGB", (900, 900), "white")
    draw = ImageDraw.Draw(page)
    top = 50
    for size, line in RECEIPT:
        draw.text((60, top), line, fill="black", font=ImageFont.truetype(font, size))
        top += size + 40
    out = io.BytesIO()
    page.save(out, "PNG")
    return out.getvalue()


async def main() -> int:
    key = os.environ.get("SARVAM_API_KEY", "").strip()
    if not key:
        print("SKIPPED: SARVAM_API_KEY is not set. No request was made.")
        return 2
    usage: list[object] = []

    async def keep_usage(response: httpx.Response) -> None:
        await response.aread()
        if "json" in response.headers.get("content-type", ""):
            body = response.json()
            if isinstance(body, dict) and body.get("usage"):
                usage.append(body["usage"])

    failures = 0

    async def once(name: str, call: Awaitable[object], show=str) -> None:
        nonlocal failures
        usage.clear()
        started = time.perf_counter()
        try:
            outcome = show(await call)
        except ClassifierError as error:
            failures += 1
            outcome = f"FAILED {error.code}"
        took = time.perf_counter() - started
        print(f"{name} ({took:.1f}s)\n  {outcome}\n  usage: {usage[-1] if usage else None}\n")

    one = {
        "amount_inr": "73",
        "direction": "debit",
        "date": "2026-12-26",
        "time": "20:15",
        "payee": "Mira Fern",
        "source": "alert",
    }
    other = {**one, "time": "20:16", "payee": "MIRA F", "source": "screenshot"}
    async with httpx.AsyncClient(event_hooks={"response": [keep_usage]}) as http:
        ai = SarvamClassifier(key, http)
        await once("extract", ai.extract("receipt", [Upload(receipt(), "png")]))
        await once("dictate", ai.dictate(Upload(recording("metro_hindi"), "mp3"), "auto"))
        aloud = ReadAloud(text="1 kharcha: metro ₹60. Sahi hai?", language_code="hi-IN")
        await once("tts", ai.read_aloud(aloud), lambda s: f"MP3, {len(s.audio) * 3 // 4} bytes")
        pair = DecideRequest.model_validate({"pairs": [{"a": one, "b": other}]})
        await once("decide", ai.decide(pair))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(asyncio.run(main()))
