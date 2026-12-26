"""Ask the real Saaras and Bulbul for every sample and passage, through the gateway's routes.

Prints each transcript, and the size and length of each reading. Uses SARVAM_API_KEY from the
environment. Makes one billed request per item, five in all, with no retries.

    uv run --env-file .env python scripts/live_voice_check.py [folder to save the readings in]
"""

import asyncio
import base64
import os
import sys
import time
from pathlib import Path

import httpx

from paisapilot_gateway.app import create_app
from paisapilot_gateway.sarvam import SPEECH_TO_TEXT_MODEL, TEXT_TO_SPEECH_MODEL, SarvamClassifier
from paisapilot_gateway.voice import PASSAGES, SAMPLES


async def main() -> int:
    key = os.environ.get("SARVAM_API_KEY", "").strip()
    if not key:
        print("SKIPPED: SARVAM_API_KEY is not set. No request was made.")
        return 2
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    app = httpx.ASGITransport(app=create_app(SarvamClassifier(key)))

    async def ask(client: httpx.AsyncClient, path: str, body: dict[str, str]) -> bool:
        started = time.perf_counter()
        response = await client.post(path, json=body)
        answer = response.json()
        [code] = body.values()
        if "audio" in answer:
            audio = base64.b64decode(answer["audio"])
            if folder:
                (folder / f"{code}.mp3").write_bytes(audio)
            result = f"{len(audio):,} bytes of MP3"
        else:
            result = answer.get("transcript") or f"FAILED {answer.get('error')}"
        print(f"{code}: {result} ({time.perf_counter() - started:.1f}s)")
        return response.status_code == 200

    print(f"{SPEECH_TO_TEXT_MODEL} and {TEXT_TO_SPEECH_MODEL}")
    async with httpx.AsyncClient(transport=app, base_url="http://gateway", timeout=60) as client:
        answered = await asyncio.gather(
            *(ask(client, "/v1/voice/transcribe", {"sample": code}) for code in SAMPLES),
            *(ask(client, "/v1/voice/speak", {"passage": code}) for code in PASSAGES),
        )
    return 0 if all(answered) else 1


if __name__ == "__main__":
    sys.exit(asyncio.run(main()))
