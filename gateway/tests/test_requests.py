"""The exact request Sarvam receives. The phone app's tests use the same cases."""

import asyncio
import json
from importlib import resources

import httpx
import pytest

from paisapilot_gateway.coach import CoachRequest
from paisapilot_gateway.contract import Category, Reason
from paisapilot_gateway.insights import InsightRequest
from paisapilot_gateway.sarvam import ClassifierError, SarvamClassifier
from paisapilot_gateway.strategy import PROMPTS, StrategyRequest

from .conftest import FAKE_KEY, SHARED

GOLDEN = json.loads((SHARED / "golden" / "sarvam_requests.json").read_text())


def test_packaged_prompts_match_the_shared_file():
    packaged = resources.files("paisapilot_gateway").joinpath("prompts.json").read_bytes()
    assert packaged == (SHARED / "prompts.json").read_bytes()


def test_the_answer_schema_lists_every_code():
    schema = PROMPTS["classify"]["response_format"]["json_schema"]["schema"]["properties"]
    assert schema["category"]["enum"] == [c.value for c in Category]
    assert schema["reason"]["enum"] == [r.value for r in Reason]


@pytest.mark.parametrize("case", GOLDEN["cases"], ids=lambda c: c["path"])
def test_each_request_is_exactly_as_agreed(sarvam, case):
    sarvam.status = 500

    async def run():
        async with httpx.AsyncClient(transport=httpx.MockTransport(sarvam)) as http:
            ai, approved = SarvamClassifier(FAKE_KEY, http), case["approved"]
            if "hints" in approved:
                await ai.classify(approved["hints"])
            elif "question" in approved:
                await ai.coach(CoachRequest(**approved))
            elif "spending" in approved:
                await ai.insight(InsightRequest(**approved))
            else:
                await ai.suggest(StrategyRequest(**approved))

    with pytest.raises(ClassifierError):
        asyncio.run(run())
    assert str(sarvam.requests[0].url) == GOLDEN["url"]
    assert sarvam.body() == case["sent"]
