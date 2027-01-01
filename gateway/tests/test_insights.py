"""The Insights question: rounded shares in, listed codes out, one call to Sarvam."""

import asyncio
import json
import logging

import httpx
import pytest
from fastapi.testclient import TestClient
from pydantic import ValidationError

from paisapilot_gateway.app import create_app
from paisapilot_gateway.contract import Category
from paisapilot_gateway.insights import RULES, InsightRequest, read_result
from paisapilot_gateway.sarvam import SarvamClassifier
from paisapilot_gateway.strategy import codes

from .conftest import CODE, FAKE_KEY, NOW, SHARED, access, bearer

CONTRACT = json.loads((SHARED / "golden" / "insight_contract.json").read_text())
QUESTION = CONTRACT["question"]
ANSWER = CONTRACT["valid_results"][0]["body"]


def cases(group: str) -> list:
    return [pytest.param(case["body"], id=case["name"]) for case in CONTRACT[group]]


@pytest.fixture
def client(sarvam, make_app):
    sarvam.content = json.dumps(ANSWER)
    return TestClient(make_app(), headers=bearer(CODE))


def ask(fake, question=None):
    async def run():
        async with httpx.AsyncClient(transport=httpx.MockTransport(fake)) as http:
            request = InsightRequest.model_validate(question or QUESTION)
            return await SarvamClassifier(FAKE_KEY, http).insight(request)

    return asyncio.run(run())


def test_the_shared_list_has_every_category_and_only_known_strategies():
    listed = [c["code"] for c in RULES["categories"]]
    assert listed == [c.value for c in Category if c != Category.UNCATEGORISED]
    for category in RULES["categories"]:
        assert set(category["strategies"]) <= set(codes("strategies"))
        assert len(category["strategies"]) == 0 or len(category["strategies"]) >= RULES["steps"]


@pytest.mark.parametrize("body", cases("valid_requests"))
def test_accepts_rounded_shares(body):
    assert InsightRequest.model_validate(body).model_dump() == body


@pytest.mark.parametrize("body", cases("invalid_requests"))
def test_anything_else_is_refused_before_sarvam_and_not_echoed(client, sarvam, body):
    with pytest.raises(ValidationError):
        InsightRequest.model_validate(body)
    response = client.post("/v1/insights", json=body)
    assert response.status_code == 422
    assert response.json() == {"error": "invalid_request"}
    assert sarvam.requests == []


@pytest.mark.parametrize("body", cases("valid_results"))
def test_accepts_results_that_fit_the_question(body):
    question = InsightRequest.model_validate(QUESTION)
    assert read_result(question, json.dumps(body)).model_dump() == body


@pytest.mark.parametrize("body", cases("invalid_results"))
def test_answers_outside_the_contract_are_not_passed_on(client, sarvam, body):
    with pytest.raises(ValueError):
        read_result(InsightRequest.model_validate(QUESTION), json.dumps(body))
    sarvam.content = json.dumps(body)
    response = client.post("/v1/insights", json=QUESTION)
    assert (response.status_code, response.json()) == (502, {"error": "invalid_model_output"})


def test_returns_the_checked_answer(client, sarvam):
    sarvam.reasoning = "The person probably earns 40000"
    response = client.post("/v1/insights", json=QUESTION)
    assert (response.status_code, response.json()) == (200, ANSWER)
    assert response.headers["cache-control"] == "no-store"
    assert len(sarvam.requests) == 1


def test_asks_sarvam_105b_to_reason_with_only_the_approved_shares(sarvam):
    sarvam.content = json.dumps(ANSWER)
    ask(sarvam)
    body = sarvam.body()
    assert body["model"] == "sarvam-105b"
    assert body["reasoning_effort"] == "low"
    # See test_strategy.py: any response format makes the model skip reasoning.
    assert "response_format" not in body
    system, user = body["messages"]
    assert json.loads(user["content"]) == QUESTION
    assert "Never mention rupees" in system["content"]
    assert "- food: set_cap" in system["content"]
    assert "- utilities" not in system["content"], "it has nothing to suggest"
    assert "- travel" not in system["content"], "it wasn't in the question"


def test_works_without_a_key_by_reporting_ai_disabled():
    response = TestClient(create_app(None, access=access(), clock=lambda: NOW)).post(
        "/v1/insights", json=QUESTION, headers=bearer(CODE)
    )
    assert (response.status_code, response.json()) == (503, {"error": "ai_disabled"})


def test_logs_never_contain_the_question(client, sarvam, caplog):
    caplog.set_level(logging.DEBUG)
    client.post("/v1/insights", json=QUESTION)
    client.post("/v1/insights", json={**QUESTION, "merchant": "Neem Café"})
    sarvam.status = 500
    client.post("/v1/insights", json=QUESTION)
    for private in ("spending", "utilities", "Neem", FAKE_KEY):
        assert private not in caplog.text
