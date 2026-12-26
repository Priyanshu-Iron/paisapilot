"""Free trials. A token is worth ten paid attempts, and anyone at all can ask for one."""

import asyncio
import hashlib
import logging
import re
import sqlite3
from concurrent.futures import ThreadPoolExecutor
from dataclasses import replace
from datetime import timedelta

import psycopg
import pytest
from fastapi.testclient import TestClient

from paisapilot_gateway import admin
from paisapilot_gateway.access import CODE_SHAPE, new_trial
from paisapilot_gateway.app import from_environment
from paisapilot_gateway.quota import COST_PAISE, TRIAL_CALLS, Limits, PostgresStore, Quota
from paisapilot_gateway.sarvam import ClassifierError

from .conftest import CODE, NOW, ROOMY, bearer, reopened

CLASSIFY = {"hints": ["print"]}
PRICE = COST_PAISE["classify"]
OPEN = replace(ROOMY, trials=100, trials_per_day=100, trials_per_minute=100)


def refused(response) -> tuple[int, str]:
    return response.status_code, response.json()["error"]


@pytest.fixture
def ready(store):
    store.create_trials()
    return store


def start(client: TestClient) -> dict[str, str]:
    reply = client.post("/v1/trial", json={})
    assert reply.status_code == 200, reply.text
    return bearer(reply.json()["token"])


def wipe(store, sql: str) -> None:
    if isinstance(store, PostgresStore):
        with psycopg.connect(store.url) as connection:
            connection.execute(sql)
    else:
        with sqlite3.connect(store.path) as connection:
            connection.execute(sql)


def rows(store) -> list[tuple]:
    sql = "SELECT digest, expires, used FROM gateway_trials"
    if isinstance(store, PostgresStore):
        with psycopg.connect(store.url) as connection:
            return connection.execute(sql).fetchall()
    with sqlite3.connect(store.path) as connection:
        return connection.execute(sql).fetchall()


def test_a_trial_is_a_random_token_kept_only_as_a_hash(make_app, sarvam, ready):
    reply = TestClient(make_app(OPEN, store=ready)).post("/v1/trial", json={}).json()
    assert re.fullmatch(f"trial-{CODE_SHAPE}", reply["token"])
    assert (reply["left"], reply["expires"]) == (10, "2027-01-25")
    digest = hashlib.sha256(reply["token"].encode()).hexdigest()
    assert rows(ready) == [(digest, "2027-01-25", 0)]
    assert sarvam.requests == [], "starting a trial is not a billed call"
    assert ready.read()[("budget", "total")] == 0
    assert len({new_trial()[0] for _ in range(100)}) == 100


def test_the_server_can_start_up_with_trials_on(make_app, ready):
    # Entering the client sends the startup message, which has a type but no path.
    with TestClient(make_app(OPEN, store=ready)) as client:
        assert client.get("/healthz").status_code == 200
        assert start(client)


def test_exactly_ten_attempts_whatever_happens_to_them(make_app, sarvam, ready):
    client = TestClient(make_app(OPEN, store=ready))
    trial = start(client)
    left = []
    for turn in range(10):
        sarvam.status = 500 if turn % 3 == 0 else 200
        reply = client.post("/v1/classify", json=CLASSIFY, headers=trial)
        assert reply.status_code == (502 if turn % 3 == 0 else 200)
        left.append(reply.headers["x-trial-left"])
    assert left == [str(n) for n in range(9, -1, -1)], "a failed attempt may still be billed"
    eleventh = client.post("/v1/classify", json=CLASSIFY, headers=trial)
    assert refused(eleventh) == (403, "trial_used")
    assert eleventh.headers["x-trial-left"] == "0"
    assert len(sarvam.requests) == 10
    assert ready.read()[("budget", "total")] == PRICE * 10, "the eleventh must not be charged"

    again = TestClient(make_app(OPEN, store=reopened(ready)))
    assert refused(again.post("/v1/classify", json=CLASSIFY, headers=trial)) == (403, "trial_used")
    status = again.get("/v1/status", headers=trial)
    assert (status.status_code, status.headers["x-trial-left"]) == (200, "0")
    assert len(sarvam.requests) == 10


def test_refused_requests_do_not_use_up_a_trial(make_app, sarvam, ready):
    client = TestClient(make_app(OPEN, store=ready))
    trial = start(client)
    replies = [
        client.post("/v1/classify", json={"hints": ["asha"]}, headers=trial),
        client.post("/v1/voice/speak", json={"passage": "estimate_hindi"}, headers=trial),
        client.get("/v1/status", headers=trial),
    ]
    assert [r.status_code for r in replies] == [422, 403, 200]
    assert {r.headers["x-trial-left"] for r in replies} == {"10"}
    assert sarvam.requests == []


def test_forty_at_once_from_several_gateways_get_ten(ready):
    token, digest = new_trial()
    asyncio.run(Quota(ready, OPEN, lambda: NOW).issue_trial(digest))

    def one_gateway(_):
        quota = Quota(reopened(ready), OPEN, lambda: NOW)
        try:
            return asyncio.run(quota.reserve("classify", "trial-x", digest))
        except ClassifierError as error:
            return error.code

    with ThreadPoolExecutor(12) as pool:
        outcomes = list(pool.map(one_gateway, range(40)))
    assert sorted(o for o in outcomes if o != "trial_used") == list(range(10))
    assert ready.read()[("budget", "total")] == PRICE * TRIAL_CALLS


@pytest.mark.parametrize("cap", ["total_paise", "daily_paise", "calls_per_minute"])
def test_the_shared_limits_still_apply_and_cost_the_trial_nothing(make_app, sarvam, ready, cap):
    limits = replace(OPEN, **{cap: 2 if cap == "calls_per_minute" else PRICE * 2})
    client = TestClient(make_app(limits, store=ready))
    trial = start(client)
    replies = [client.post("/v1/classify", json=CLASSIFY, headers=trial) for _ in range(4)]
    assert [r.status_code for r in replies] == [200, 200, 429, 429]
    assert replies[-1].headers["x-trial-left"] == "8"
    assert len(sarvam.requests) == 2


def test_a_trial_ends_after_its_last_day(make_app, sarvam, ready):
    now = NOW
    client = TestClient(make_app(OPEN, store=ready, clock=lambda: now))
    trial = start(client)
    # Issued at noon IST on 26 December, good through 25 January in India.
    now = NOW + timedelta(days=30, hours=12) - timedelta(microseconds=1)
    assert client.post("/v1/classify", json=CLASSIFY, headers=trial).status_code == 200
    now += timedelta(microseconds=1)
    for reply in (
        client.post("/v1/classify", json=CLASSIFY, headers=trial),
        client.get("/v1/status", headers=trial),
    ):
        assert refused(reply) == (403, "trial_ended")
    assert len(sarvam.requests) == 1


@pytest.mark.parametrize(
    ("cap", "code"),
    [
        ("trials", (403, "trials_gone")),
        ("trials_per_day", (429, "rate_limited")),
        ("trials_per_minute", (429, "rate_limited")),
    ],
)
def test_nobody_can_collect_trials_past_the_caps(make_app, ready, cap, code):
    limits = replace(OPEN, **{cap: 3})
    client = TestClient(make_app(limits, store=ready))
    burst = [client.post("/v1/trial", json={}) for _ in range(8)]
    assert [r.status_code for r in burst] == [200] * 3 + [code[0]] * 5
    again = TestClient(make_app(limits, store=reopened(ready)))
    assert refused(again.post("/v1/trial", json={})) == code, "a restart must not reset it"
    assert len(rows(ready)) == ready.read()[("trials", "total")] == 3


def test_the_total_never_returns_but_the_daily_cap_does(make_app, ready):
    now = NOW
    limits = replace(OPEN, trials=3, trials_per_day=2)
    client = TestClient(make_app(limits, store=ready, clock=lambda: now))
    codes = []
    for _ in range(3):
        codes += [client.post("/v1/trial", json={}).status_code for _ in range(3)]
        now += timedelta(days=1)
    assert codes == [200, 200, 429, 200, 403, 403, 403, 403, 403]


def test_parallel_requests_cannot_pass_the_cap_on_trials(ready):
    limits = replace(OPEN, trials=7)

    def one_gateway(_):
        try:
            asyncio.run(Quota(reopened(ready), limits, lambda: NOW).issue_trial(new_trial()[1]))
        except ClassifierError as error:
            return error.code
        return "given"

    with ThreadPoolExecutor(12) as pool:
        outcomes = list(pool.map(one_gateway, range(40)))
    assert (outcomes.count("given"), outcomes.count("trials_gone")) == (7, 33)
    assert len(rows(ready)) == 7


def test_no_trial_is_given_out_that_could_not_be_used(make_app, ready):
    limits = replace(OPEN, total_paise=PRICE)
    client = TestClient(make_app(limits, store=ready))
    trial = start(client)
    assert client.post("/v1/classify", json=CLASSIFY, headers=trial).status_code == 200
    assert refused(client.post("/v1/trial", json={})) == (429, "budget_reached")
    assert ready.read()[("trials", "total")] == 1


@pytest.mark.parametrize(
    "loss",
    [
        "DROP TABLE gateway_usage",
        "DROP TABLE gateway_trials",
        "DELETE FROM gateway_usage",
        "DELETE FROM gateway_usage WHERE scope = 'trials'",
    ],
)
def test_a_store_that_lost_its_counters_gives_and_pays_for_nothing(make_app, sarvam, ready, loss):
    client = TestClient(make_app(OPEN, store=ready))
    trial = start(client)
    wipe(ready, loss)
    assert refused(client.post("/v1/trial", json={})) == (503, "quota_unavailable")
    reply = client.post("/v1/classify", json=CLASSIFY, headers=trial)
    assert refused(reply) == (503, "quota_unavailable")
    assert sarvam.requests == []


def test_a_forgotten_trial_is_unknown_and_not_new(make_app, sarvam, ready):
    client = TestClient(make_app(OPEN, store=ready))
    trial = start(client)
    wipe(ready, "DELETE FROM gateway_trials")
    reply = client.post("/v1/classify", json=CLASSIFY, headers=trial)
    assert refused(reply) == (401, "unauthorised")
    assert sarvam.requests == []


def test_trials_have_to_be_prepared_by_hand(make_app, store):
    client = TestClient(make_app(OPEN, store=store))
    assert refused(client.post("/v1/trial", json={})) == (503, "quota_unavailable")
    assert store.create_trials() is True
    start(client)
    assert store.create_trials() is False
    assert store.read()[("trials", "total")] == 1


def test_preparing_again_counts_the_trials_already_given_out(make_app, ready):
    client = TestClient(make_app(OPEN, store=ready))
    start(client)
    start(client)
    wipe(ready, "DELETE FROM gateway_usage WHERE scope = 'trials'")
    ready.create_trials()
    assert ready.read()[("trials", "total")] == 2


def test_while_trials_are_off_nobody_gets_or_uses_one(make_app, sarvam, ready):
    enabled = TestClient(make_app(OPEN, store=ready))
    trial = start(enabled)
    assert enabled.post("/v1/classify", json=CLASSIFY, headers=trial).status_code == 200
    client = TestClient(make_app(store=ready))
    assert refused(client.post("/v1/trial", json={})) == (401, "unauthorised")
    assert client.post("/v1/trial", json={}, headers=bearer(CODE)).status_code == 404
    reply = client.post("/v1/classify", json=CLASSIFY, headers=trial)
    assert refused(reply) == (401, "unauthorised")
    assert len(sarvam.requests) == 1
    resumed = TestClient(make_app(OPEN, store=reopened(ready)))
    reply = resumed.post("/v1/classify", json=CLASSIFY, headers=trial)
    assert (reply.status_code, reply.headers["x-trial-left"]) == (200, "8")


def test_asking_for_a_trial_has_nowhere_to_say_who_you_are(make_app, ready):
    client = TestClient(make_app(OPEN, store=ready))
    for body in ({"device": "x"}, {"email": "a@example.com"}, [], None):
        assert client.post("/v1/trial", json=body).status_code == 422
    # A web page can only send this without asking the gateway first, so it has to fail.
    plain = client.post("/v1/trial", content="{}", headers={"content-type": "text/plain"})
    assert plain.status_code == 422
    assert client.get("/v1/trial").status_code == 401
    assert rows(ready) == []


@pytest.mark.parametrize("wrong", ["trial-", "trial-2222", f"trial-{CODE}", f"trial-{CODE}2"])
def test_a_made_up_token_gets_nowhere(make_app, sarvam, ready, wrong):
    client = TestClient(make_app(OPEN, store=ready))
    start(client)
    reply = client.post("/v1/classify", json=CLASSIFY, headers=bearer(wrong))
    assert refused(reply) == (401, "unauthorised")
    assert "x-trial-left" not in reply.headers
    assert sarvam.requests == []


def test_an_access_code_works_as_before_and_has_no_trial_count(make_app, ready):
    client = TestClient(make_app(OPEN, store=ready), headers=bearer(CODE))
    reply = client.post("/v1/classify", json=CLASSIFY)
    assert reply.status_code == 200
    assert "x-trial-left" not in reply.headers


def test_tokens_are_never_logged_or_passed_to_sarvam(make_app, sarvam, ready, caplog):
    caplog.set_level(logging.DEBUG)
    client = TestClient(make_app(OPEN, store=ready))
    trial = start(client)
    client.post("/v1/classify", json=CLASSIFY, headers=trial)
    token = trial["authorization"].removeprefix("Bearer ")
    assert token not in caplog.text
    assert hashlib.sha256(token.encode()).hexdigest() not in caplog.text
    assert token not in str(sarvam.requests[0].headers) + sarvam.requests[0].content.decode()


def test_the_settings_and_admin_command(monkeypatch, tmp_path, capsys):
    monkeypatch.delenv("RENDER", raising=False)
    for name in ("PAISAPILOT_ACCESS", "PAISAPILOT_TOTAL_PAISE", "PAISAPILOT_DAILY_PAISE"):
        monkeypatch.delenv(name, raising=False)
    monkeypatch.setenv("SARVAM_API_KEY", "not-real")
    monkeypatch.setenv("PAISAPILOT_QUOTA", f"sqlite:{tmp_path}/new.db")
    assert admin.main(["prepare-trials"]) == 1, "it needs a budget first"
    assert admin.main(["prepare-budget"]) == admin.main(["prepare-trials"]) == 0

    def asked(**settings) -> int:
        for name in ("PAISAPILOT_TRIAL", "PAISAPILOT_TRIALS"):
            monkeypatch.setenv(name, settings.get(name, ""))
        return TestClient(from_environment()).post("/v1/trial", json={}).status_code

    assert asked() == asked(PAISAPILOT_TRIAL="off") == asked(PAISAPILOT_TRIALS="5") == 401
    assert asked(PAISAPILOT_TRIAL="on", PAISAPILOT_TRIALS="1") == 200
    assert asked(PAISAPILOT_TRIAL="on", PAISAPILOT_TRIALS="1") == 403
    for wrong in ({"PAISAPILOT_TRIAL": "true"}, {"PAISAPILOT_TRIALS": "0"}):
        with pytest.raises(ValueError, match="PAISAPILOT_TRIAL"):
            asked(**{"PAISAPILOT_TRIAL": "on", **wrong})
    with pytest.raises(ValueError, match="PAISAPILOT_TRIALS"):
        asked(PAISAPILOT_TRIAL="on", PAISAPILOT_TRIALS="201")
    assert admin.main(["show-budget"]) == 0
    assert "trials total: 1" in capsys.readouterr().out


def test_the_defaults_keep_trials_off_and_few():
    assert Limits().trials == 0
    assert TRIAL_CALLS == 10
