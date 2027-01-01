"""The strategy task: closed codes in, closed codes out, one call to Sarvam."""

import asyncio
import json
import logging
from importlib import resources

import httpx
import pytest
from fastapi.testclient import TestClient
from pydantic import ValidationError

from paisapilot_gateway.app import create_app
from paisapilot_gateway.sarvam import ClassifierError, SarvamClassifier
from paisapilot_gateway.strategy import StrategyRequest, every_request, read_result

from .conftest import CODE, FAKE_KEY, NOW, SHARED, access, bearer

CONTRACT = json.loads((SHARED / "golden" / "strategy_contract.json").read_text())
QUESTION = CONTRACT["question"]
ANSWER = CONTRACT["valid_results"][0]["body"]


def cases(group: str) -> list:
    return [pytest.param(case["body"], id=case["name"]) for case in CONTRACT[group]]


@pytest.fixture
def client(sarvam, make_app):
    sarvam.content = json.dumps(ANSWER)
    return TestClient(make_app(), headers=bearer(CODE))


def suggest(fake, question=None):
    async def run():
        async with httpx.AsyncClient(transport=httpx.MockTransport(fake)) as http:
            request = StrategyRequest.model_validate(question or QUESTION)
            return await SarvamClassifier(FAKE_KEY, http).suggest(request)

    return asyncio.run(run())


def test_packaged_vocabulary_matches_the_shared_file():
    packaged = resources.files("paisapilot_gateway").joinpath("strategies.json").read_bytes()
    assert packaged == (SHARED / "strategies.json").read_bytes()


@pytest.mark.parametrize("body", cases("valid_requests"))
def test_accepts_listed_codes(body):
    assert StrategyRequest.model_validate(body).model_dump() == body


@pytest.mark.parametrize("body", cases("invalid_requests"))
def test_anything_else_is_refused_before_sarvam_and_not_echoed(client, sarvam, body):
    with pytest.raises(ValidationError):
        StrategyRequest.model_validate(body)
    response = client.post("/v1/strategy", json=body)
    assert response.status_code == 422
    assert response.json() == {"error": "invalid_request"}
    assert sarvam.requests == []


def test_every_possible_question_is_generic_and_carries_no_digits():
    questions = list(every_request())
    assert len(questions) == 5 * 5 * 3
    for question in questions:
        assert not any(c.isdigit() for c in question.model_dump_json())


@pytest.mark.parametrize("body", cases("valid_results"))
def test_accepts_results_that_fit_the_situation(body):
    question = StrategyRequest.model_validate(QUESTION)
    assert read_result(question, json.dumps(body)).model_dump() == body


@pytest.mark.parametrize("body", cases("invalid_results"))
def test_rejects_results_outside_the_contract(body):
    with pytest.raises(ValueError):
        read_result(StrategyRequest.model_validate(QUESTION), json.dumps(body))


def test_returns_the_checked_answer(client, sarvam):
    response = client.post("/v1/strategy", json=QUESTION)
    assert response.status_code == 200
    assert response.json() == ANSWER
    assert response.headers["cache-control"] == "no-store"
    assert len(sarvam.requests) == 1


def test_asks_sarvam_105b_to_reason_with_only_the_approved_codes(sarvam):
    sarvam.content = json.dumps(ANSWER)
    suggest(sarvam)
    body = sarvam.body()
    assert body["model"] == "sarvam-105b"
    assert body["reasoning_effort"] == "low"
    # Any response format, even plain JSON, makes the model skip reasoning (seen live on
    # 26 December 2026). The answer is checked here instead.
    assert "response_format" not in body
    users = [m for m in body["messages"] if m["role"] == "user"]
    assert [json.loads(m["content"]) for m in users] == [QUESTION]


def test_offers_only_the_strategies_that_fit_the_situation(sarvam):
    sarvam.content = json.dumps(ANSWER)
    suggest(sarvam)
    system = sarvam.body()["messages"][0]["content"]
    assert "- set_cap: " in system
    assert "wait_a_day" not in system
    assert "hide_offers" not in system


def test_the_models_reasoning_is_never_passed_on(client, sarvam):
    sarvam.reasoning = "The person probably earns 40000"
    response = client.post("/v1/strategy", json=QUESTION)
    assert response.json() == ANSWER
    assert "40000" not in response.text


def test_the_instructions_ask_for_no_amounts(sarvam):
    sarvam.content = json.dumps(ANSWER)
    suggest(sarvam)
    system = sarvam.body()["messages"][0]["content"]
    assert "Never mention rupees" in system


@pytest.mark.parametrize("content", [None, "", "Set a cap", '{"steps": ['])
def test_malformed_answers_are_not_passed_on(client, sarvam, content):
    sarvam.content = content
    response = client.post("/v1/strategy", json=QUESTION)
    assert response.status_code == 502
    assert response.json() == {"error": "invalid_model_output"}


@pytest.mark.parametrize("body", cases("invalid_results"))
def test_answers_outside_the_contract_are_not_passed_on(client, sarvam, body):
    sarvam.content = json.dumps(body)
    assert client.post("/v1/strategy", json=QUESTION).json() == {"error": "invalid_model_output"}


def test_failures_are_not_retried(sarvam):
    sarvam.status = 500
    with pytest.raises(ClassifierError) as error:
        suggest(sarvam)
    assert error.value.code == "upstream_failed"
    assert len(sarvam.requests) == 1


def test_works_without_a_key_by_reporting_ai_disabled():
    response = TestClient(create_app(None, access=access(), clock=lambda: NOW)).post(
        "/v1/strategy", json=QUESTION, headers=bearer(CODE)
    )
    assert (response.status_code, response.json()) == (503, {"error": "ai_disabled"})


def test_logs_never_contain_the_question(client, sarvam, caplog):
    caplog.set_level(logging.DEBUG)
    client.post("/v1/strategy", json=QUESTION)
    client.post("/v1/strategy", json={**QUESTION, "merchant": "Neem Café"})
    sarvam.status = 500
    client.post("/v1/strategy", json=QUESTION)
    for private in ("cafe_visits", "Neem", FAKE_KEY):
        assert private not in caplog.text
