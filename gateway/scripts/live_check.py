"""Send a few fictional hints to the real Sarvam 105B and print what comes back.

Uses SARVAM_API_KEY from the environment. Makes one billed request per case, with no retries.

    uv run --env-file .env python scripts/live_check.py
"""

import asyncio
import os
import sys
import time

from paisapilot_gateway.sarvam import ClassifierError, SarvamClassifier

CASES = [["print", "xerox"], ["mobile", "repair", "shop"], ["general", "store"]]


async def main() -> int:
    key = os.environ.get("SARVAM_API_KEY", "").strip()
    if not key:
        print("SKIPPED: SARVAM_API_KEY is not set. No request was made.")
        return 2
    classifier = SarvamClassifier(key)
    failures = 0
    for hints in CASES:
        started = time.perf_counter()
        try:
            outcome = (await classifier.classify(hints)).model_dump_json()
        except ClassifierError as error:
            failures += 1
            outcome = f"FAILED {error.code}"
        print(f"{hints} -> {outcome} ({time.perf_counter() - started:.1f}s)")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(asyncio.run(main()))
