"""The four routes that pass on something of the person's own, once they have approved it."""

import asyncio
import json
import re
from dataclasses import replace
from datetime import timedelta
from importlib import resources

import pytest
from fastapi.testclient import TestClient

from paisapilot_gateway.access import entry_for
from paisapilot_gateway.ip_limit import IpLimit
from paisapilot_gateway.quota import COST_PAISE, MAX_TOTAL_PAISE, Limits, Quota
from paisapilot_gateway.sarvam import ClassifierError

from .conftest import NOW, ROOMY, SHARED

OPEN = replace(ROOMY, trials=100, trials_per_day=100, trials_per_minute=100)


def test_packaged_capture_rules_match_the_shared_file():
    packaged = resources.files("paisapilot_gateway").joinpath("capture.json").read_bytes()
    assert packaged == (SHARED / "capture.json").read_bytes()


def test_codes_can_be_made_for_capture():
    entry = entry_for("judge", "2222-3333-4444-5555-6666-7777-8888", NOW.date(), {"capture"})
    assert "|capture|" in entry


def test_extract_reserves_for_every_page(ledger_of_calls):
    quota = Quota(ledger_of_calls, ROOMY, lambda: NOW)
    asyncio.run(quota.reserve("extract", "phone", units=3))
    used = ledger_of_calls.read()
    assert used[("budget", "total")] == 360
    assert used[("calls:phone", "2026-12-26")] == 1, "one approval is one call"


def test_a_job_that_does_not_fit_the_budget_is_not_started(ledger_of_calls):
    quota = Quota(ledger_of_calls, replace(ROOMY, daily_paise=359), lambda: NOW)
    with pytest.raises(ClassifierError, match="budget_reached"):
        asyncio.run(quota.reserve("extract", "phone", units=3))
    assert ledger_of_calls.read() == {("budget", "total"): 0}


def test_capture_prices_cover_the_worst_case():
    """Listed prices on 26 December 2026, plus 18% GST."""
    gst = 1.18
    limits = json.loads((SHARED / "capture.json").read_text())["limits"]
    assert 100 * gst < COST_PAISE["extract"]
    assert 50 * limits["max_audio_seconds"] / 60 * gst < COST_PAISE["dictate"]
    assert limits["max_speech"] * 0.2 * gst < COST_PAISE["tts"]
    # Prism costs ₹4 per million tokens, and a token is at least one byte of a 16 KB body.
    assert (16_384 + 10 * 500) * 400 / 1_000_000 * gst < COST_PAISE["decide"]


def test_the_approved_budget_is_allowed_and_ten_times_it_is_not():
    assert MAX_TOTAL_PAISE == 30_000
    Limits.checked(30_000, 7_500)
    with pytest.raises(ValueError, match="PAISAPILOT_TOTAL_PAISE"):
        Limits.checked(300_000, 7_500)


@pytest.mark.parametrize(("operation", "allowed"), [("extract", 10), ("dictate", 20)])
def test_each_address_gets_so_many_an_hour(operation, allowed):
    now = [NOW]
    limit = IpLimit(clock=lambda: now[0])
    assert [limit.allow(operation, "203.0.113.7") for _ in range(allowed + 1)] == [
        *[True] * allowed,
        False,
    ]
    assert limit.allow(operation, "203.0.113.8"), "someone else"
    now[0] += timedelta(minutes=61)
    assert limit.allow(operation, "203.0.113.7")


def test_addresses_are_kept_only_as_salted_hashes_and_forgotten():
    now = [NOW]
    limit = IpLimit(clock=lambda: now[0])
    limit.allow("extract", "203.0.113.7")
    assert "203.0.113.7" not in repr(vars(limit))
    assert vars(limit).keys() and limit.size == 1
    now[0] += timedelta(hours=2)
    limit.allow("extract", "203.0.113.8")
    assert limit.size == 1, "the first is gone"


def test_the_hosting_file_has_the_approved_budget_and_only_our_page():
    text = (SHARED.parent / "gateway" / "render.yaml").read_text()
    for name, value in {
        "PAISAPILOT_TOTAL_PAISE": '"30000"',
        "PAISAPILOT_DAILY_PAISE": '"7500"',
        "PAISAPILOT_ALLOWED_ORIGINS": "https://priyanshu-iron.github.io",
    }.items():
        assert re.search(rf"key: {name}\n +value: {re.escape(value)}\n", text), name


@pytest.fixture
def trial(make_app, ledger_of_calls):
    ledger_of_calls.create_trials()

    def start(provider) -> TestClient:
        client = TestClient(make_app(OPEN, provider=provider))
        token = client.post("/v1/trial", json={}).json()["token"]
        client.headers["authorization"] = f"Bearer {token}"
        return client

    return start
