"""Try both ways to ask Sarvam from the phone app's own code, with the real Sarvam 105B.

Makes two billed calls at most, with made-up choices: one with SARVAM_API_KEY used as a person's
own key, and one through a free trial from a gateway on this computer, with a real Postgres. Needs
`flutter` on the PATH. Never prints the key or a token.

    uv run --env-file .env python scripts/live_choice_check.py            # both
    uv run --env-file .env python scripts/live_choice_check.py own-key    # or one of them
    uv run --env-file .env python scripts/live_choice_check.py trial
"""

import os
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from pathlib import Path

import httpx
import pgserver
import psycopg

from paisapilot_gateway.quota import COST_PAISE, PostgresStore

PORT = 8766
URL = f"http://127.0.0.1:{PORT}"
WORDS = {"hints": ["print"]}
# Room for one plan and nothing else.
BUDGET = COST_PAISE["strategy"] + min(COST_PAISE.values()) - 1

results: list[bool] = []


def show(what: str, passed: bool, detail: object = "") -> None:
    results.append(passed)
    print(f"{'ok  ' if passed else 'FAIL'} {what}{f': {detail}' if detail != '' else ''}")


def run_app(test: str, key: str, *defines: str) -> bool:
    """[key] is all the app's test is told, and only if it is for the person's own key."""
    secret = os.environ["SARVAM_API_KEY"].strip()
    outcome = subprocess.run(  # noqa: S603
        ["flutter", "test", f"test_live/{test}", *(f"--dart-define={d}" for d in defines)],  # noqa: S607
        cwd=Path(__file__).parents[2] / "app",
        env={**os.environ, "SARVAM_API_KEY": key},
        capture_output=True,
        text=True,
    )
    output = (outcome.stdout + outcome.stderr).replace("\r", "\n")
    show("the output never held the key", secret not in output)
    output = output.replace(secret, "[key]")
    print("\n".join(f"     {line}" for line in output.splitlines() if line.startswith("LIVE")))
    if outcome.returncode:
        print(output[-8000:])
    return outcome.returncode == 0


def start(folder: Path, database: str, **settings: str) -> subprocess.Popen:
    environment = {
        **os.environ,
        "PAISAPILOT_ACCESS": "",
        "PAISAPILOT_QUOTA": database,
        "PAISAPILOT_TOTAL_PAISE": str(BUDGET),
        "PAISAPILOT_DAILY_PAISE": str(BUDGET),
        "PAISAPILOT_TRIAL": "on",
        "PAISAPILOT_TRIALS": "2",
        **settings,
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
    kill(server)
    raise SystemExit("The gateway didn't start.")


def kill(server: subprocess.Popen) -> None:
    """No clean shutdown, as when a host stops a service."""
    server.send_signal(signal.SIGKILL)
    server.wait()


def check_trial() -> None:
    # The socket path has to be short.
    folder = Path(tempfile.mkdtemp(prefix="pp", dir="/tmp"))  # noqa: S108
    postgres = pgserver.get_server(folder / "db", cleanup_mode="stop")
    database = postgres.get_uri()
    store = PostgresStore(database)

    def ask_for_one() -> httpx.Response:
        return httpx.post(f"{URL}/v1/trial", json={}, timeout=20)

    def refusal(reply: httpx.Response) -> str:
        return f"{reply.status_code} {reply.json().get('error')}"

    def uses() -> list[int]:
        with psycopg.connect(database) as connection:
            rows = connection.execute("SELECT used FROM gateway_trials").fetchall()
        return sorted(used for (used,) in rows)

    server = start(folder, database)
    try:
        reply = refusal(ask_for_one())
        show("no prepared store, no trial", reply == "503 quota_unavailable", reply)
        store.create()
        store.create_trials()

        other = ask_for_one().json()["token"]
        header = {"authorization": f"Bearer {other}"}
        passed = run_app(
            "trial_test.dart", "", f"PAISAPILOT_GATEWAY={URL}", "PAISAPILOT_TRIAL=true"
        )
        show("the phone app started a trial, sent one approved message and went offline", passed)
        show("that trial has one use, and the other none", uses() == [0, 1], uses())
        reply = refusal(ask_for_one())
        show("the budget is spent, so no more trials", reply == "429 budget_reached", reply)

        kill(server)
        # Room in the budget again, so only the trial's own counter can stop these.
        roomy = {"PAISAPILOT_TOTAL_PAISE": "1000", "PAISAPILOT_DAILY_PAISE": "1000"}
        server = start(folder, database, **roomy)
        show("still counted after a crash", uses() == [0, 1], uses())
        reply = refusal(ask_for_one())
        show("both trials are given out", reply == "403 trials_gone", reply)
        with psycopg.connect(database) as connection:
            connection.execute("UPDATE gateway_trials SET used = 10 WHERE used = 0")
        reply = refusal(httpx.post(f"{URL}/v1/classify", json=WORDS, headers=header, timeout=20))
        show("an eleventh request", reply == "403 trial_used", reply)
        kill(server)
        server = start(folder, database, **roomy, PAISAPILOT_TRIAL="off")
        replies = [
            refusal(ask_for_one()),
            refusal(httpx.get(f"{URL}/v1/status", headers=header)),
        ]
        show("trials switched off", replies == ["401 unauthorised"] * 2, replies)
        spent = store.read()[("budget", "total")]
        show("one call was paid for in all", spent == COST_PAISE["strategy"], f"{spent} paise")
        log = (folder / "server.log").read_text()
        private = [other, os.environ["SARVAM_API_KEY"].strip(), "cafe_visits", database]
        show("the log names no key, token or choice", not any(text in log for text in private))
    finally:
        kill(server)
        postgres.cleanup()
    if all(results):
        shutil.rmtree(folder, ignore_errors=True)
    else:
        print(f"The gateway's log is in {folder}")


def main() -> int:
    if not os.environ.get("SARVAM_API_KEY", "").strip():
        print("SKIPPED: SARVAM_API_KEY is not set. No request was made.")
        return 2
    chosen = sys.argv[1:] or ["own-key", "trial"]
    if not set(chosen) <= {"own-key", "trial"}:
        print("Choose own-key, trial or both.")
        return 2
    if "own-key" in chosen:
        key = os.environ["SARVAM_API_KEY"].strip()
        passed = run_app("own_key_test.dart", key, "PAISAPILOT_BYOK=true")
        show("the phone app used a person's own key once, then erased it", passed)
    if "trial" in chosen:
        check_trial()
    print("No failures." if all(results) else "Something failed.")
    return 0 if all(results) else 1


if __name__ == "__main__":
    sys.exit(main())
