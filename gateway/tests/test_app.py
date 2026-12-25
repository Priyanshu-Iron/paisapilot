import json
import logging

import httpx
import pytest
from fastapi.testclient import TestClient

from paisapilot_gateway.app import create_app
from paisapilot_gateway.sarvam import SarvamClassifier

from .conftest import FAKE_KEY, SHARED


@pytest.fixture
def client(sarvam):
    http = httpx.AsyncClient(transport=httpx.MockTransport(sarvam))
    return TestClient(create_app(SarvamClassifier(FAKE_KEY, http)))


def invalid_requests() -> list:
    data = json.loads((SHARED / "golden" / "classification_contract.json").read_text())
    return [pytest.param(case["body"], id=case["name"]) for case in data["invalid_requests"]]


def test_classifies_approved_hints(client):
    response = client.post("/v1/classify", json={"hints": ["print"]})
    assert response.status_code == 200
    assert response.json() == {
        "category": "education",
        "reason": "likely_purpose",
        "needs_review": False,
    }
    assert response.headers["cache-control"] == "no-store"


@pytest.mark.parametrize("body", invalid_requests())
def test_unsafe_requests_never_reach_sarvam_and_are_not_echoed(client, sarvam, body):
    response = client.post("/v1/classify", json=body)
    assert response.status_code == 422
    assert response.json() == {"error": "invalid_request"}
    assert sarvam.requests == []


def test_oversized_bodies_are_refused(client, sarvam):
    response = client.post("/v1/classify", content=b'{"hints": ["' + b"a" * 5000 + b'"]}')
    assert response.status_code == 413
    assert response.json() == {"error": "too_large"}
    assert sarvam.requests == []


def test_chunked_bodies_cannot_skip_the_size_limit(client, sarvam):
    def chunks():
        yield b'{"hints": ["'
        yield b"a" * 5000
        yield b'"]}'

    response = client.post("/v1/classify", content=chunks())
    assert response.status_code == 413
    assert sarvam.requests == []


@pytest.mark.parametrize(
    ("status", "expected", "code"),
    [
        (402, 503, "credits_exhausted"),
        (403, 503, "ai_unavailable"),
        (429, 429, "rate_limited"),
        (500, 502, "upstream_failed"),
    ],
)
def test_provider_failures_become_stable_codes(client, sarvam, status, expected, code):
    sarvam.status = status
    response = client.post("/v1/classify", json={"hints": ["print"]})
    assert response.status_code == expected
    assert response.json() == {"error": code}


def test_invalid_model_output_is_not_passed_on(client, sarvam):
    sarvam.content = '{"category": "You spent 120", "reason": "x", "needs_review": false}'
    response = client.post("/v1/classify", json={"hints": ["print"]})
    assert response.status_code == 502
    assert response.json() == {"error": "invalid_model_output"}


def test_works_without_a_key_by_reporting_ai_disabled():
    client = TestClient(create_app(None))
    assert client.get("/healthz").json() == {"status": "ok", "ai": "disabled"}
    response = client.post("/v1/classify", json={"hints": ["print"]})
    assert response.status_code == 503
    assert response.json() == {"error": "ai_disabled"}


def test_health_does_not_call_sarvam_or_reveal_the_key(client, sarvam):
    response = client.get("/healthz")
    assert response.json() == {"status": "ok", "ai": "configured"}
    assert FAKE_KEY not in response.text
    assert sarvam.requests == []


def test_logs_never_contain_hints_or_the_key(client, sarvam, caplog):
    caplog.set_level(logging.DEBUG)
    client.post("/v1/classify", json={"hints": ["xerox"]})
    client.post("/v1/classify", json={"hints": ["asha"]})
    sarvam.status = 500
    client.post("/v1/classify", json={"hints": ["xerox"]})
    assert "xerox" not in caplog.text
    assert "asha" not in caplog.text
    assert FAKE_KEY not in caplog.text


def test_only_listed_browser_origins_are_allowed():
    client = TestClient(create_app(None, allowed_origins=["http://localhost:8080"]))
    headers = {"access-control-request-method": "POST"}
    allowed = client.options("/v1/classify", headers={**headers, "origin": "http://localhost:8080"})
    denied = client.options("/v1/classify", headers={**headers, "origin": "https://evil.example"})
    assert allowed.headers["access-control-allow-origin"] == "http://localhost:8080"
    assert "access-control-allow-origin" not in denied.headers


def test_does_not_publish_interactive_docs(client):
    assert client.get("/docs").status_code == 404
    assert client.get("/openapi.json").status_code == 404
