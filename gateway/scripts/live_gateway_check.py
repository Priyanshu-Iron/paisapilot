"""Run the real gateway as its own process and try to get past its limits.

Uses SARVAM_API_KEY from the environment, with fictional choices only. The gateway's own budget
allows at most one strategy and three category calls, and a new temporary store counts them.
Nothing here prints the key or an access code.

    uv run --env-file .env python scripts/live_gateway_check.py

Set PAISAPILOT_APP_CHECK=1 to let the phone app's own test make the strategy call. That needs
`flutter` on the PATH.
"""

import asyncio
import os
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from datetime import UTC, datetime, timedelta
from pathlib import Path

import httpx

from paisapilot_gateway.access import entry_for, new_code
from paisapilot_gateway.quota import COST_PAISE, SqliteStore

PORT = 8765
URL = f"http://127.0.0.1:{PORT}"
STRATEGY = {"situation": "cafe_visits", "obstacle": "habit", "priority": "keep_enjoying"}
WORDS = {"hints": ["print", "xerox"]}
# The first run: one strategy and one category. After the restart: two more categories.
FIRST = COST_PAISE["strategy"] + COST_PAISE["classify"]
SECOND = FIRST + COST_PAISE["classify"] * 2 + 1

results: list[bool] = []


def show(what: str, passed: bool, detail: object = "") -> None:
    results.append(passed)
    print(f"{'ok  ' if passed else 'FAIL'} {what}{f': {detail}' if detail != '' else ''}")


def start(folder: Path, codes: dict[str, str], total: int) -> subprocess.Popen:
    tomorrow = (datetime.now(UTC) + timedelta(days=1)).date()
    environment = {
        **os.environ,
        "PAISAPILOT_ACCESS": ",".join(
            entry_for(name, code, tomorrow, {"text"}) for name, code in codes.items()
        ),
        "PAISAPILOT_QUOTA": f"sqlite:{folder / 'quota.db'}",
        "PAISAPILOT_TOTAL_PAISE": str(total),
        "PAISAPILOT_DAILY_PAISE": str(total),
    }
    command = [sys.executable, "-m", "uvicorn", "paisapilot_gateway.app:from_environment"]
    command += ["--factory", "--port", str(PORT), "--no-access-log", "--no-server-header"]
    with (folder / "server.log").open("ab") as log:
        server = subprocess.Popen(command, env=environment, stdout=log, stderr=log)  # noqa: S603
    for _ in range(100):
        try:
            httpx.get(f"{URL}/healthz")
            return server
        except httpx.TransportError:
            time.sleep(0.1)
    server.kill()
    raise SystemExit("The gateway didn't start.")


def kill(server: subprocess.Popen) -> None:
    """No clean shutdown, as when a host stops a service."""
    server.send_signal(signal.SIGKILL)
    server.wait()


def run_app(code: str) -> bool:
    outcome = subprocess.run(  # noqa: S603
        [  # noqa: S607
            "flutter",
            "test",
            "test_live/phone_app_test.dart",
            f"--dart-define=PAISAPILOT_GATEWAY={URL}",
        ],
        cwd=Path(__file__).parents[2] / "app",
        env={**os.environ, "PAISAPILOT_CODE": code, "SARVAM_API_KEY": ""},
        capture_output=True,
        text=True,
    )
    lines = outcome.stdout.replace("\r", "\n").splitlines()
    print("\n".join(f"     {line}" for line in lines if line.startswith("Sarvam 105B answered")))
    if outcome.returncode:
        print(outcome.stdout[-2500:].replace(code, "[code]"))
    return outcome.returncode == 0


async def main() -> int:
    if not os.environ.get("SARVAM_API_KEY", "").strip():
        print("SKIPPED: SARVAM_API_KEY is not set. No request was made.")
        return 2
    folder = Path(tempfile.mkdtemp(prefix="paisapilot-check-"))
    store = SqliteStore(folder / "quota.db")
    code, other = new_code(), new_code()
    ours = {"authorization": f"Bearer {code}"}

    def error(reply: httpx.Response) -> str:
        return f"{reply.status_code} {reply.json().get('error')}"

    async with httpx.AsyncClient(base_url=URL, timeout=60) as client:

        async def ask(path: str, body: dict, headers: dict | None = None) -> httpx.Response:
            return await client.post(path, json=body, headers=ours if headers is None else headers)

        server = start(folder, {"phone": code}, FIRST)
        try:
            reply = error(await ask("/v1/strategy", STRATEGY))
            show("no prepared budget, no call", reply == "503 quota_unavailable", reply)
            store.create()

            wrong = {"authorization": f"Bearer {other}"}
            replies = [error(await ask("/v1/strategy", STRATEGY, h)) for h in ({}, wrong)]
            show("no code or a wrong code", replies == ["401 unauthorised"] * 2, replies)
            reply = error(await ask("/v1/classify", {"hints": ["asha"], "amount": 120}))
            show("anything outside the lists", reply == "422 invalid_request", reply)
            show("none of that used the budget", store.read()[("budget", "total")] == 0)

            if os.environ.get("PAISAPILOT_APP_CHECK"):
                passed = await asyncio.to_thread(run_app, code)
                show("the phone app connected, sent one approved message and disconnected", passed)
            else:
                reply = await ask("/v1/strategy", STRATEGY)
                show("one real strategy", reply.status_code == 200, reply.json())
            reply = await ask("/v1/classify", WORDS)
            show("one real category", reply.status_code == 200, reply.json())
            reply = error(await ask("/v1/classify", WORDS))
            show("the budget is spent", reply == "429 budget_reached", reply)

            kill(server)
            server = start(folder, {"phone": code}, FIRST)
            spent = store.read()[("budget", "total")]
            reply = error(await ask("/v1/classify", WORDS))
            show(
                "still spent after a crash", (reply, spent) == ("429 budget_reached", FIRST), reply
            )

            kill(server)
            server = start(folder, {"phone": code}, SECOND)
            burst = await asyncio.gather(*(ask("/v1/classify", WORDS) for _ in range(12)))
            codes = [r.status_code for r in burst]
            spent = store.read()[("budget", "total")]
            show(
                "12 at once, with room for two",
                codes.count(200) <= 2 and spent <= SECOND and set(codes) <= {200, 429, 502, 504},
                f"{codes.count(200)} answered, {codes.count(429)} refused",
            )

            (folder / "quota.db").unlink()
            reply = error(await ask("/v1/classify", WORDS))
            show("a wiped store", reply == "503 quota_unavailable", reply)

            kill(server)
            server = start(folder, {"phone": other}, SECOND)
            reply = error(await ask("/v1/classify", WORDS))
            show("a code that was removed", reply == "401 unauthorised", reply)
        finally:
            kill(server)

    log = (folder / "server.log").read_text()
    private = [code, other, os.environ["SARVAM_API_KEY"], "cafe_visits", "xerox", "asha"]
    show("the log names no key, code or choice", not any(text in log for text in private))
    if not all(results):
        print(f"Something failed. The gateway's log is in {folder}")
        return 1
    shutil.rmtree(folder)
    print("No failures.")
    return 0


if __name__ == "__main__":
    sys.exit(asyncio.run(main()))
