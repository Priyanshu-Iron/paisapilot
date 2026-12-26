"""Ask the real Sarvam 105B about a few generic situations and print what comes back.

Also counts the reasoning tokens Sarvam reports, but not what the reasoning says.

Uses SARVAM_API_KEY from the environment. Makes one billed request per case, with no retries.

    uv run --env-file .env python scripts/live_strategy_check.py
"""

import asyncio
import os
import sys
import time

import httpx

from paisapilot_gateway.sarvam import ClassifierError, SarvamClassifier
from paisapilot_gateway.strategy import StrategyRequest

# The first two differ only in the obstacle, to see whether the answer follows it.
CASES = [
    ("cafe_visits", "habit", "keep_enjoying"),
    ("cafe_visits", "other_people", "keep_enjoying"),
    ("online_shopping", "offers", "least_effort"),
    ("food_delivery", "convenience", "biggest_change"),
]


async def main() -> int:
    key = os.environ.get("SARVAM_API_KEY", "").strip()
    if not key:
        print("SKIPPED: SARVAM_API_KEY is not set. No request was made.")
        return 2
    reasoned: list[int] = []

    async def count_reasoning(response: httpx.Response) -> None:
        await response.aread()
        if response.is_success:
            usage = response.json().get("usage") or {}
            details = usage.get("completion_tokens_details") or {}
            reasoned.append(details.get("reasoning_tokens") or 0)

    http = httpx.AsyncClient(event_hooks={"response": [count_reasoning]})
    assistant = SarvamClassifier(key, http)

    async def ask(case: tuple[str, str, str]) -> bool:
        situation, obstacle, priority = case
        request = StrategyRequest(situation=situation, obstacle=obstacle, priority=priority)
        lines = [request.model_dump_json()]
        started = time.perf_counter()
        try:
            steps = (await assistant.suggest(request)).steps
            lines += [f"  {s.strategy} · {s.reason} · {s.tradeoff}" for s in steps]
        except ClassifierError as error:
            lines.append(f"  FAILED {error.code}")
            steps = []
        print("\n".join([*lines, f"  {time.perf_counter() - started:.1f}s"]))
        return bool(steps)

    answered = await asyncio.gather(*map(ask, CASES))
    await http.aclose()
    print(f"Reasoning tokens per answer: {reasoned}")
    # An answer without reasoning would mean the feature isn't doing what it says.
    return 0 if all(answered) and 0 not in reasoned else 1


if __name__ == "__main__":
    sys.exit(asyncio.run(main()))
