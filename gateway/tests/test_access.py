"""Who may use the gateway. Every refusal here must cost nothing and reach nobody."""

import logging
import re
from datetime import date

import pytest
from fastapi.testclient import TestClient

from paisapilot_gateway.access import CODE_SHAPE, Access, entry_for, new_code

from .conftest import CODE, EXPIRED_CODE, TEXT_ONLY_CODE, bearer

BILLED = {
    "/v1/classify": {"hints": ["print"]},
    "/v1/strategy": {
        "situation": "cafe_visits",
        "obstacle": "habit",
        "priority": "keep_enjoying",
    },
    "/v1/insights": {"spending": [{"category": "food", "share": 40, "trend": "up"}]},
    "/v1/coach": {
        "question": "start",
        "spending": [
            {"category": "food", "share": 40, "trend": "up", "repeats": "most", "one_off": "none"}
        ],
        "facts": [],
    },
    "/v1/voice/transcribe": {"sample": "metro_hindi"},
    "/v1/voice/speak": {"passage": "estimate_hindi"},
    # Refused before the body is read, so what's in it doesn't matter here.
    "/v1/extract": {},
    "/v1/dictate": {},
    "/v1/tts": {"text": "Chai", "language_code": "hi-IN"},
    "/v1/decide": {},
}
BAD_HEADERS = {
    "missing": {},
    "empty": {"authorization": ""},
    "no scheme": {"authorization": CODE},
    "basic": {"authorization": f"Basic {CODE}"},
    "wrong": bearer("2222-3333-4444-5555-6666-7777-9999"),
    "expired": bearer(EXPIRED_CODE),
    "part of a real one": bearer(CODE[:-1]),
    "longer than a real one": bearer(CODE + "2"),
    "very long": bearer("a" * 5000),
    "not ascii": {"authorization": "Bearer é".encode()},
}


@pytest.mark.parametrize("path", BILLED)
@pytest.mark.parametrize("headers", BAD_HEADERS.values(), ids=BAD_HEADERS)
def test_without_a_valid_code_nothing_reaches_sarvam_or_the_budget(
    make_app, sarvam, ledger_of_calls, path, headers
):
    response = TestClient(make_app()).post(path, json=BILLED[path], headers=headers)
    assert (response.status_code, response.json()) == (401, {"error": "unauthorised"})
    assert response.headers["www-authenticate"] == "Bearer"
    assert sarvam.requests == []
    assert ledger_of_calls.read() == {("budget", "total"): 0}


def test_every_route_under_v1_needs_a_code(make_app):
    app = make_app()
    client = TestClient(app)
    routes = [r for r in app.routes if r.path not in ("/healthz", "/health")]
    assert {r.path for r in routes} == {*BILLED, "/v1/status"}
    for route in routes:
        for method in route.methods:
            assert client.request(method, route.path).status_code == 401
    assert client.get("/v1/unknown").status_code == 401


def test_the_code_is_checked_before_the_body_is_read(make_app):
    def body():
        raise AssertionError("the body was read")
        yield b""

    response = TestClient(make_app()).post("/v1/classify", content=body())
    assert response.status_code == 401


def test_a_text_code_cannot_use_voice(make_app, sarvam):
    client = TestClient(make_app(), headers=bearer(TEXT_ONLY_CODE))
    assert client.post("/v1/classify", json=BILLED["/v1/classify"]).status_code == 200
    for path in ("/v1/voice/transcribe", "/v1/voice/speak"):
        response = client.post(path, json=BILLED[path])
        assert (response.status_code, response.json()) == (403, {"error": "not_allowed"})
    assert len(sarvam.requests) == 1


def test_a_code_stops_working_once_it_is_removed_from_the_settings(make_app, sarvam):
    others = Access.parse(entry_for("someone", new_code(), date(2026, 12, 31), {"text"}))
    client = TestClient(make_app(access=others), headers=bearer(CODE))
    assert client.post("/v1/classify", json=BILLED["/v1/classify"]).status_code == 401
    assert sarvam.requests == []


@pytest.mark.parametrize("access", [Access.parse(""), None], ids=["empty", "missing"])
def test_without_any_codes_everyone_is_refused(make_app, access):
    client = TestClient(make_app(access=access), headers=bearer(CODE))
    assert client.get("/v1/status").status_code == 401
    assert client.get("/healthz").json() == {"status": "ok", "ai": "disabled"}


def test_new_codes_are_long_random_and_never_stored():
    codes = {new_code() for _ in range(200)}
    assert len(codes) == 200
    assert all(re.fullmatch(CODE_SHAPE, code) for code in codes)
    entry = entry_for("phone", CODE, date(2026, 12, 31), {"text", "voice"})
    assert CODE not in entry
    assert entry.startswith("phone|2026-12-31|text+voice|")


GOOD = entry_for("phone", CODE, date(2026, 12, 31), {"text"})


@pytest.mark.parametrize(
    "text",
    [
        CODE,
        GOOD.replace("2026-12-31", "soon"),
        GOOD.replace("text", "everything"),
        GOOD.replace("text", ""),
        GOOD[:-1],
        GOOD.replace("phone", "Asha's phone"),
        f"{GOOD},{GOOD}",
    ],
)
def test_unclear_settings_stop_the_gateway_without_repeating_them(text):
    with pytest.raises(ValueError, match="PAISAPILOT_ACCESS") as raised:
        Access.parse(text)
    assert text not in str(raised.value)
    assert raised.value.__suppress_context__


def test_logs_never_contain_a_code(make_app, sarvam, caplog):
    caplog.set_level(logging.DEBUG)
    TestClient(make_app(), headers=bearer(CODE)).post("/v1/classify", json={"hints": ["print"]})
    TestClient(make_app(), headers=bearer(EXPIRED_CODE)).get("/v1/status")
    for code in (CODE, EXPIRED_CODE):
        assert code not in caplog.text


def test_the_code_is_not_passed_to_sarvam(client, sarvam):
    client.post("/v1/classify", json={"hints": ["print"]})
    sent = sarvam.requests[0]
    assert CODE not in str(sent.headers) + sent.content.decode()
