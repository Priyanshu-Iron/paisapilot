"""The spending cap. Checked against both stores, because a wrong answer here costs real credits."""

import asyncio
import logging
from concurrent.futures import ThreadPoolExecutor
from dataclasses import replace
from datetime import UTC, datetime, timedelta

import httpx
import psycopg
import pytest
from fastapi.testclient import TestClient

from paisapilot_gateway import coach, insights
from paisapilot_gateway import sarvam as provider
from paisapilot_gateway.app import MAX_BODY_BYTES
from paisapilot_gateway.insights import RULES, InsightRequest
from paisapilot_gateway.quota import (
    COST_PAISE,
    Limits,
    PostgresStore,
    Quota,
    SqliteStore,
    store_from,
)
from paisapilot_gateway.sarvam import ClassifierError
from paisapilot_gateway.strategy import PROMPTS, every_request, instructions_for
from paisapilot_gateway.voice import PASSAGES

from .conftest import CODE, NOW, ROOMY, TEXT_ONLY_CODE, bearer, reopened

CLASSIFY = {"hints": ["print"]}
PRICE = COST_PAISE["classify"]


def refused(response) -> tuple[int, str]:
    return response.status_code, response.json()["error"]


def test_each_call_is_paid_for_before_it_is_made(make_app, sarvam, store):
    client = TestClient(make_app(store=store), headers=bearer(CODE))
    sarvam.status = 500
    client.post("/v1/classify", json=CLASSIFY)
    assert store.read()[("budget", "total")] == PRICE, "a failed call may still be billed"


def test_requests_that_are_refused_cost_nothing(make_app, sarvam, store):
    client = TestClient(make_app(store=store), headers=bearer(CODE))
    client.post("/v1/classify", json={"hints": ["asha"]})
    assert store.read() == {("budget", "total"): 0}


@pytest.mark.parametrize("cap", ["total_paise", "daily_paise"])
def test_the_budget_stops_calls_and_survives_a_restart(make_app, sarvam, store, cap):
    limits = replace(ROOMY, **{cap: PRICE * 3 - 1})
    client = TestClient(make_app(limits, store=store), headers=bearer(CODE))
    assert [client.post("/v1/classify", json=CLASSIFY).status_code for _ in range(2)] == [200, 200]
    assert refused(client.post("/v1/classify", json=CLASSIFY)) == (429, "budget_reached")
    again = TestClient(make_app(limits, store=reopened(store)), headers=bearer(TEXT_ONLY_CODE))
    assert refused(again.post("/v1/classify", json=CLASSIFY)) == (429, "budget_reached")
    assert len(sarvam.requests) == 2


def test_the_daily_budget_returns_at_midnight_in_india_but_the_total_does_not(
    make_app, sarvam, store
):
    now = datetime(2026, 12, 26, 18, 29, tzinfo=UTC)  # 23:59 in India
    limits = replace(ROOMY, daily_paise=PRICE, total_paise=PRICE * 2)
    client = TestClient(make_app(limits, store=store, clock=lambda: now), headers=bearer(CODE))
    assert client.post("/v1/classify", json=CLASSIFY).status_code == 200
    assert client.post("/v1/classify", json=CLASSIFY).status_code == 429
    now += timedelta(minutes=1)
    assert client.post("/v1/classify", json=CLASSIFY).status_code == 200
    now += timedelta(days=1)
    assert refused(client.post("/v1/classify", json=CLASSIFY)) == (429, "budget_reached")
    assert len(sarvam.requests) == 2


@pytest.mark.parametrize("cap", ["calls_per_minute", "calls_per_day"])
def test_each_code_has_its_own_rate_which_survives_a_restart(make_app, sarvam, store, cap):
    limits = replace(ROOMY, **{cap: 3})
    client = TestClient(make_app(limits, store=store), headers=bearer(CODE))
    burst = [client.post("/v1/classify", json=CLASSIFY).status_code for _ in range(5)]
    assert burst == [200, 200, 200, 429, 429]
    again = TestClient(make_app(limits, store=reopened(store)))
    ours = again.post("/v1/classify", json=CLASSIFY, headers=bearer(CODE))
    assert refused(ours) == (429, "rate_limited")
    theirs = again.post("/v1/classify", json=CLASSIFY, headers=bearer(TEXT_ONLY_CODE))
    assert theirs.status_code == 200
    assert store.read()[("budget", "total")] == PRICE * 4, "a refused call must not be charged"


def test_parallel_calls_cannot_pass_the_cap(store):
    limits = replace(ROOMY, total_paise=PRICE * 8 - 1)

    def one_gateway(_):
        quota = Quota(reopened(store), limits, lambda: NOW)
        try:
            asyncio.run(quota.reserve("classify", "phone"))
        except ClassifierError as error:
            return error.code
        return "paid"

    with ThreadPoolExecutor(12) as pool:
        outcomes = list(pool.map(one_gateway, range(40)))
    assert outcomes.count("paid") == 7
    assert set(outcomes) == {"paid", "budget_reached"}
    assert store.read()[("budget", "total")] == PRICE * 7


def test_only_counters_are_kept_and_old_ones_are_deleted(store):
    now = NOW
    quota = Quota(store, ROOMY, lambda: now)
    asyncio.run(quota.reserve("strategy", "phone"))
    assert store.read() == {
        ("budget", "total"): 100,
        ("budget", "2026-12-26"): 100,
        ("calls:phone", "2026-12-26"): 1,
        ("calls:phone", "2026-12-26T12:00"): 1,
    }
    now += timedelta(days=2)
    asyncio.run(quota.reserve("classify", "phone"))
    assert {period[:10] for _, period in store.read()} == {"total", "2026-12-28"}


def test_calls_on_either_side_of_midnight_cannot_restart_a_daily_cap(store):
    """A late call, or a second gateway with a slow clock, still counts as yesterday."""
    before = datetime(2026, 12, 26, 18, 29, 59, tzinfo=UTC)
    limits = replace(ROOMY, daily_paise=COST_PAISE["strategy"])
    paid = 0
    for turn in range(10):
        clock = before if turn % 2 else before + timedelta(seconds=2)
        try:
            asyncio.run(Quota(store, limits, lambda now=clock: now).reserve("strategy", "phone"))
            paid += 1
        except ClassifierError as error:
            assert error.code == "budget_reached"
    assert paid == 2, "one for each day"


def test_a_store_that_was_never_prepared_or_was_wiped_refuses_billed_calls(
    make_app, sarvam, tmp_path, postgres
):
    with psycopg.connect(postgres) as connection:
        connection.execute("DROP TABLE IF EXISTS gateway_usage")
    missing = tmp_path / "missing.db"
    empty = tmp_path / "empty.db"
    empty.touch()
    broken = tmp_path / "broken.db"
    broken.write_bytes(b"not a database" * 100)
    stores = [
        SqliteStore(missing),
        SqliteStore(empty),
        SqliteStore(broken),
        PostgresStore(postgres),
        PostgresStore("postgresql://nobody@127.0.0.1:1/none"),
        None,
    ]
    for store in stores:
        client = TestClient(make_app(store=store), headers=bearer(CODE))
        response = client.post("/v1/classify", json=CLASSIFY)
        assert refused(response) == (503, "quota_unavailable")
        assert refused(client.get("/v1/status")) == (503, "quota_unavailable")
    assert sarvam.requests == []
    assert not missing.exists(), "the gateway must never start a new budget by itself"


def test_a_wiped_total_is_not_restarted_from_zero(make_app, sarvam, ledger_of_calls):
    import sqlite3

    with sqlite3.connect(ledger_of_calls.path) as connection:
        connection.execute("DELETE FROM gateway_usage")
    client = TestClient(make_app(), headers=bearer(CODE))
    assert refused(client.post("/v1/classify", json=CLASSIFY)) == (503, "quota_unavailable")
    assert sarvam.requests == []


def test_a_slow_store_is_treated_as_unavailable(make_app, sarvam, ledger_of_calls):
    class Slow:
        def take(self, *_):
            import time

            time.sleep(0.5)

    quota = Quota(Slow(), ROOMY, lambda: NOW, timeout=0.05)
    client = TestClient(make_app(quota=quota), headers=bearer(CODE))
    assert refused(client.post("/v1/classify", json=CLASSIFY)) == (503, "quota_unavailable")
    assert sarvam.requests == []


def test_preparing_a_store_twice_keeps_what_was_spent(store):
    asyncio.run(Quota(store, ROOMY, lambda: NOW).reserve("classify", "phone"))
    assert store.create() is False
    assert store.read()[("budget", "total")] == PRICE


def test_status_reports_a_spent_budget_without_a_provider_call(make_app, sarvam, store):
    limits = replace(ROOMY, total_paise=PRICE)
    client = TestClient(make_app(limits, store=store), headers=bearer(CODE))
    assert client.get("/v1/status").json() == {"assistant": "ready"}
    client.post("/v1/classify", json=CLASSIFY)
    assert refused(client.get("/v1/status")) == (429, "budget_reached")
    assert len(sarvam.requests) == 1


def test_status_costs_nothing(make_app, sarvam, ledger_of_calls):
    TestClient(make_app(), headers=bearer(CODE)).get("/v1/status")
    assert ledger_of_calls.read() == {("budget", "total"): 0}
    assert sarvam.requests == []


def test_too_many_calls_at_once_are_turned_away_unpaid(make_app, ledger_of_calls):
    async def run():
        release = asyncio.Event()
        reached = []

        async def slow(request):
            reached.append(request)
            await release.wait()
            return httpx.Response(500, json={})

        transport = httpx.ASGITransport(make_app(provider=slow))
        async with httpx.AsyncClient(
            transport=transport, base_url="http://gateway", headers=bearer(CODE)
        ) as client:
            waiting = [
                asyncio.create_task(client.post("/v1/classify", json=CLASSIFY)) for _ in range(6)
            ]
            while sum(task.done() for task in waiting) < 4:
                await asyncio.sleep(0.01)
            release.set()
            replies = await asyncio.gather(*waiting)
        return reached, [r.json()["error"] for r in replies]

    reached, errors = asyncio.run(run())
    assert len(reached) == 2
    assert sorted(errors) == ["busy"] * 4 + ["upstream_failed"] * 2
    assert ledger_of_calls.read()[("budget", "total")] == PRICE * 2


def test_a_provider_that_drips_its_answer_is_cut_off(make_app, monkeypatch):
    monkeypatch.setattr("paisapilot_gateway.app.CALL_SECONDS", {"classify": 0.05})

    async def never(_):
        await asyncio.sleep(5)

    client = TestClient(make_app(provider=never), headers=bearer(CODE))
    assert refused(client.post("/v1/classify", json=CLASSIFY)) == (504, "timeout")


def test_reserved_prices_cover_the_worst_case():
    """Listed prices on 26 December 2026, plus 18% GST. A token is at least one character here."""
    gst = 1.18

    def chat(prompt: int, answer: int) -> float:
        return (prompt * 10 + answer * 25) / 1_000_000 * 100 * gst

    longest = max(len(instructions_for(r)) + len(r.model_dump_json()) for r in every_request())
    assert chat(longest, provider.STRATEGY_MAX_TOKENS) * 3 < COST_PAISE["strategy"]
    everything = InsightRequest.model_validate(
        {
            "spending": [
                {"category": c["code"], "share": 100, "trend": "same"} for c in RULES["categories"]
            ]
        }
    )
    longest = len(insights.instructions_for(everything)) + len(everything.model_dump_json())
    assert chat(longest, provider.INSIGHT_MAX_TOKENS) * 3 < COST_PAISE["insights"]
    longest = 0
    for question in coach.RULES["questions"]:
        everything = coach.CoachRequest.model_validate(
            {
                "question": question["code"],
                "spending": [
                    {
                        "category": c,
                        "share": 95,
                        "trend": "up",
                        "repeats": "most",
                        "one_off": "most",
                    }
                    for c in coach.STRATEGIES
                ],
                "facts": [{"fact": f["code"], "share": 95} for f in coach.RULES["facts"]],
            }
        )
        sent = everything.model_dump_json()
        assert len(sent) * 1.25 < MAX_BODY_BYTES, "with room for spaces"
        longest = max(longest, len(coach.instructions_for(everything)) + len(sent))
    assert chat(longest, provider.COACH_MAX_TOKENS) * 3 < COST_PAISE["coach"]
    assert chat(len(PROMPTS["classify"]["instructions"]) + 1024, provider.MAX_TOKENS) * 1.5 < PRICE
    assert 49 * 20 / 60 * gst < COST_PAISE["transcribe"]
    assert max(len(p["text"]) for p in PASSAGES.values()) * 0.2 * gst < COST_PAISE["speak"]


@pytest.mark.parametrize(
    "limits",
    [
        {"total_paise": 0},
        {"total_paise": -1},
        {"total_paise": 1_000_000},
        {"daily_paise": 0},
        {"daily_paise": 3000},
    ],
)
def test_limits_that_would_not_protect_the_credits_are_refused(limits):
    with pytest.raises(ValueError, match="PAISAPILOT"):
        Limits.checked(**{"total_paise": 2000, "daily_paise": 500, **limits})


def test_stores_are_chosen_by_address(tmp_path, monkeypatch):
    monkeypatch.delenv("RENDER", raising=False)
    assert store_from("") is None
    assert store_from(f"sqlite:{tmp_path}/a.db").path == tmp_path / "a.db"
    assert store_from("postgresql://u:hunter2@db/x").url == "postgresql://u:hunter2@db/x"
    with pytest.raises(ValueError, match="PAISAPILOT_QUOTA") as raised:
        store_from("mysql://u:hunter2@db/x")
    assert "hunter2" not in str(raised.value)


def test_a_file_is_refused_on_render_where_restarts_wipe_the_disk(monkeypatch):
    monkeypatch.setenv("RENDER", "true")
    with pytest.raises(ValueError, match="Postgres"):
        store_from("sqlite:/data/quota.db")


def test_logs_never_contain_the_database_password(caplog):
    caplog.set_level(logging.DEBUG)
    store = PostgresStore("postgresql://owner:hunter2@127.0.0.1:1/none")
    with pytest.raises(ClassifierError):
        asyncio.run(Quota(store, ROOMY, lambda: NOW).reserve("classify", "phone"))
    assert "hunter2" not in caplog.text
    assert "hunter2" not in repr(store)
