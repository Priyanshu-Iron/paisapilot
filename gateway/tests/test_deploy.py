"""Settings, response headers and the admin commands: what stands between a mistake and a bill."""

import re
from datetime import date
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from paisapilot_gateway import admin
from paisapilot_gateway.access import CODE_SHAPE, entry_for
from paisapilot_gateway.app import from_environment
from paisapilot_gateway.quota import SqliteStore

from .conftest import CODE, bearer

SETTINGS = (
    "SARVAM_API_KEY",
    "PAISAPILOT_ACCESS",
    "PAISAPILOT_QUOTA",
    "PAISAPILOT_TOTAL_PAISE",
    "PAISAPILOT_DAILY_PAISE",
    "PAISAPILOT_ALLOWED_ORIGINS",
    "PAISAPILOT_TRIAL",
    "PAISAPILOT_TRIALS",
    "RENDER",
)


@pytest.fixture
def settings(monkeypatch, tmp_path):
    for name in SETTINGS:
        monkeypatch.delenv(name, raising=False)
    store = SqliteStore(tmp_path / "quota.db")
    store.create()
    ready = {
        "SARVAM_API_KEY": "not-real",
        "PAISAPILOT_ACCESS": entry_for("phone", CODE, date(2099, 1, 1), {"text"}),
        "PAISAPILOT_QUOTA": f"sqlite:{store.path}",
    }

    def apply(**changes):
        for name, value in {**ready, **changes}.items():
            monkeypatch.setenv(name, value)
        return TestClient(from_environment(), headers=bearer(CODE))

    return apply


def test_ready_only_with_a_key_a_code_and_a_budget(settings):
    client = settings()
    assert client.get("/healthz").json() == {"status": "ok", "ai": "configured"}
    assert client.get("/v1/status").json() == {"assistant": "ready"}


@pytest.mark.parametrize(
    ("missing", "code"),
    [
        ("SARVAM_API_KEY", "ai_disabled"),
        ("PAISAPILOT_ACCESS", "unauthorised"),
        ("PAISAPILOT_QUOTA", "quota_unavailable"),
    ],
)
def test_any_missing_setting_turns_billed_calls_off(settings, missing, code):
    client = settings(**{missing: ""})
    assert client.get("/healthz").json() == {"status": "ok", "ai": "disabled"}
    assert client.post("/v1/classify", json={"hints": ["print"]}).json() == {"error": code}


@pytest.mark.parametrize("name", ["PAISAPILOT_TOTAL_PAISE", "PAISAPILOT_DAILY_PAISE"])
@pytest.mark.parametrize("value", ["lots", "0", "-5", "1e9", "99999999"])
def test_a_mistyped_budget_stops_the_gateway(settings, name, value):
    with pytest.raises(ValueError, match="PAISAPILOT"):
        settings(**{name: value})


def test_browsers_can_be_shut_out_completely(settings):
    client = settings(PAISAPILOT_ALLOWED_ORIGINS="none")
    reply = client.options(
        "/v1/classify",
        headers={"origin": "http://localhost:8080", "access-control-request-method": "POST"},
    )
    assert "access-control-allow-origin" not in reply.headers


def test_the_local_browser_demo_may_send_its_code(settings):
    reply = settings().options(
        "/v1/classify",
        headers={
            "origin": "http://localhost:8080",
            "access-control-request-method": "POST",
            "access-control-request-headers": "authorization,content-type",
        },
    )
    assert reply.status_code == 200
    assert "authorization" in reply.headers["access-control-allow-headers"]


@pytest.mark.parametrize("path", ["/healthz", "/v1/status", "/v1/unknown"])
@pytest.mark.parametrize("headers", [{}, bearer("wrong")])
def test_every_reply_carries_the_security_headers(settings, path, headers):
    reply = settings().get(path, headers=headers)
    assert reply.headers["cache-control"] == "no-store"
    assert reply.headers["x-content-type-options"] == "nosniff"
    assert reply.headers["referrer-policy"] == "no-referrer"
    assert reply.headers["content-security-policy"] == "default-src 'none'; frame-ancestors 'none'"
    assert reply.headers["strict-transport-security"] == "max-age=31536000"


def test_new_code_prints_the_code_once_and_a_setting_without_it(capsys):
    assert admin.main(["new-code", "phone", "--days", "14"]) == 0
    printed = capsys.readouterr().out
    code = re.search(CODE_SHAPE, printed)[0]
    assert printed.count(code) == 1
    entry = re.search(r"phone\|\S+", printed)[0]
    assert "|text|" in entry


def test_a_code_for_a_judge_can_do_everything(capsys):
    assert admin.main(["new-code", "judge", "--days", "14", "--voice", "--capture"]) == 0
    assert "|capture+text+voice|" in capsys.readouterr().out


def test_codes_cannot_be_long_lived():
    with pytest.raises(SystemExit):
        admin.main(["new-code", "phone", "--days", "91"])


def test_the_budget_is_prepared_by_hand_and_shown(monkeypatch, tmp_path, capsys):
    monkeypatch.delenv("RENDER", raising=False)
    monkeypatch.setenv("PAISAPILOT_QUOTA", f"sqlite:{tmp_path}/new.db")
    assert admin.main(["show-budget"]) == 1
    assert admin.main(["prepare-budget"]) == 0
    assert admin.main(["prepare-budget"]) == 0
    assert "already" in capsys.readouterr().out
    assert admin.main(["show-budget"]) == 0
    assert "budget total: 0" in capsys.readouterr().out


def test_a_key_pasted_with_a_smart_quote_stops_the_gateway(settings):
    with pytest.raises(ValueError, match="SARVAM_API_KEY") as raised:
        settings(SARVAM_API_KEY="“secret-part”")
    assert "secret-part" not in str(raised.value)


@pytest.mark.parametrize("unset", [{}, {"PAISAPILOT_TRIAL": ""}, {"PAISAPILOT_TRIAL": " "}])
def test_a_deployment_that_never_answers_gives_out_no_trials(settings, unset):
    client = settings(PAISAPILOT_TRIALS="10", **unset)
    assert client.post("/v1/trial", json={}, headers={"authorization": ""}).status_code == 401


def test_the_hosting_file_and_the_example_leave_trials_off():
    root = Path(__file__).parents[1]
    # No value in the file, so it is empty until the owner types one, and empty means off.
    assert re.search(r"key: PAISAPILOT_TRIAL\n +sync: false\n", (root / "render.yaml").read_text())
    assert "\nPAISAPILOT_TRIAL=off\n" in (root / ".env.example").read_text()
