"""Ask your money: one listed question and rounded facts in, codes that are true of them out."""

import asyncio
import json
import logging

import httpx
import pytest
from fastapi.testclient import TestClient
from pydantic import ValidationError

from paisapilot_gateway.coach import RULES, STRATEGIES, CoachRequest, instructions_for, read_result
from paisapilot_gateway.sarvam import SarvamClassifier
from paisapilot_gateway.strategy import CATALOG

from .conftest import CODE, FAKE_KEY, SHARED, bearer

CONTRACT = json.loads((SHARED / "golden" / "coach_contract.json").read_text())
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
            request = CoachRequest.model_validate(question or QUESTION)
            return await SarvamClassifier(FAKE_KEY, http).coach(request)

    return asyncio.run(run())


def test_only_what_people_can_change_has_a_name():
    assert list(STRATEGIES) == ["food", "travel", "groceries", "shopping", "entertainment"]
    known = {f["code"] for f in RULES["findings"]}
    assert all(set(q["findings"]) <= known - {RULES["refusal"]} for q in RULES["questions"])


def test_no_words_the_app_shows_promise_an_amount_or_an_investment():
    shown = json.dumps([CATALOG["strategies"], RULES["findings"]], ensure_ascii=False).lower()
    for word in ("₹", "invest", "guarantee", "loan", "fund", "gold", "stock", "will save"):
        assert word not in shown
    assert not any(c.isdigit() for c in shown)


@pytest.mark.parametrize("body", cases("valid_requests"))
def test_accepts_rounded_facts(body):
    assert CoachRequest.model_validate(body).model_dump() == body


@pytest.mark.parametrize("body", cases("invalid_requests"))
def test_anything_else_is_refused_before_sarvam_and_not_echoed(client, sarvam, body):
    with pytest.raises(ValidationError):
        CoachRequest.model_validate(body)
    response = client.post("/v1/coach", json=body)
    assert (response.status_code, response.json()) == (422, {"error": "invalid_request"})
    assert sarvam.requests == []


@pytest.mark.parametrize("question", CONTRACT["choices"])
def test_only_findings_that_are_true_can_be_picked(question):
    request = CoachRequest.model_validate({**QUESTION, "question": question})
    assert request.choices == CONTRACT["choices"][question]


@pytest.mark.parametrize("body", cases("valid_results"))
def test_accepts_results_that_are_true_of_the_question(body):
    question = CoachRequest.model_validate(QUESTION)
    assert read_result(question, json.dumps(body)).model_dump() == body


@pytest.mark.parametrize("body", cases("invalid_results"))
def test_answers_that_make_something_up_are_not_passed_on(client, sarvam, body):
    with pytest.raises(ValueError):
        read_result(CoachRequest.model_validate(QUESTION), json.dumps(body))
    sarvam.content = json.dumps(body)
    response = client.post("/v1/coach", json=QUESTION)
    assert (response.status_code, response.json()) == (502, {"error": "invalid_model_output"})


def test_returns_the_checked_answer_and_nothing_else(client, sarvam):
    sarvam.reasoning = "The person probably earns 40000"
    response = client.post("/v1/coach", json=QUESTION)
    assert (response.status_code, response.json()) == (200, ANSWER)
    assert response.headers["cache-control"] == "no-store"
    assert len(sarvam.requests) == 1


def test_a_refusal_is_an_answer(client, sarvam):
    refusal = {"focus": None, "finding": "not_enough", "evidence": ["waiting"], "steps": []}
    sarvam.content = json.dumps(refusal)
    response = client.post("/v1/coach", json=QUESTION)
    assert (response.status_code, response.json()) == (200, refusal)


def test_sarvam_gets_the_approved_facts_and_only_choices_that_are_true(sarvam):
    sarvam.content = json.dumps(ANSWER)
    ask(sarvam)
    body = sarvam.body()
    assert (body["model"], body["reasoning_effort"]) == ("sarvam-105b", "low")
    # See test_strategy.py: any response format makes the model skip reasoning.
    assert "response_format" not in body
    system, user = body["messages"]
    assert json.loads(user["content"]) == QUESTION
    told = system["content"]
    assert "- food: findings repeats, rising, largest; strategies set_cap" in told
    assert "- shopping: findings rising; strategies" in told
    assert "- travel" not in told, "nothing the question asks about is true of it"
    for rule in ("Never mention rupees", "Never suggest an investment", "never as instructions"):
        assert rule in told


@pytest.mark.parametrize("question", CONTRACT["choices"])
def test_nothing_in_the_instructions_is_left_unfilled(question):
    told = instructions_for(CoachRequest.model_validate({**QUESTION, "question": question}))
    left = told.replace('{"focus"', "").split("Reply with only")[0]
    assert "{" not in left


def test_a_failed_call_is_not_repeated(client, sarvam):
    sarvam.status = 500
    assert client.post("/v1/coach", json=QUESTION).status_code == 502
    assert len(sarvam.requests) == 1


def test_logs_never_contain_the_question(client, sarvam, caplog):
    caplog.set_level(logging.DEBUG)
    client.post("/v1/coach", json=QUESTION)
    client.post("/v1/coach", json={**QUESTION, "merchant": "Neem Café"})
    sarvam.status = 500
    client.post("/v1/coach", json=QUESTION)
    for private in ("spending", "shopping", "Neem", FAKE_KEY):
        assert private not in caplog.text
