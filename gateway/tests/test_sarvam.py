import asyncio
import json

import httpx
import pytest

from paisapilot_gateway.contract import Category, ClassifyResult
from paisapilot_gateway.sarvam import ClassifierError, SarvamClassifier

from .conftest import FAKE_KEY


def classify(fake, hints=("print",)) -> ClassifyResult:
    async def run():
        async with httpx.AsyncClient(transport=httpx.MockTransport(fake)) as http:
            return await SarvamClassifier(FAKE_KEY, http).classify(list(hints))

    return asyncio.run(run())


def test_returns_the_validated_result(sarvam):
    result = classify(sarvam)
    assert result.category is Category.EDUCATION
    assert result.needs_review is False


def test_calls_the_v2_endpoint_with_the_subscription_key_header(sarvam):
    classify(sarvam)
    request = sarvam.requests[0]
    assert str(request.url) == "https://api.sarvam.ai/v2/chat/completions"
    assert request.headers["api-subscription-key"] == FAKE_KEY


def test_asks_for_strict_structured_output_with_reasoning_off(sarvam):
    classify(sarvam)
    body = sarvam.body()
    assert body["model"] == "sarvam-105b"
    assert body["reasoning_effort"] is None
    assert body["max_tokens"] <= 300
    schema = body["response_format"]["json_schema"]
    assert body["response_format"]["type"] == "json_schema"
    assert schema["strict"] is True
    assert schema["schema"]["additionalProperties"] is False
    assert schema["schema"]["required"] == ["category", "reason", "needs_review"]
    assert schema["schema"]["properties"]["category"]["enum"] == [c.value for c in Category]


def test_the_only_user_content_is_the_approved_hints(sarvam):
    classify(sarvam, ["mobile", "repair", "shop"])
    users = [m for m in sarvam.body()["messages"] if m["role"] == "user"]
    assert len(users) == 1
    assert json.loads(users[0]["content"]) == {"hints": ["mobile", "repair", "shop"]}


@pytest.mark.parametrize(
    ("status", "code"),
    [
        (400, "upstream_failed"),
        (402, "credits_exhausted"),
        (403, "ai_unavailable"),
        (429, "rate_limited"),
        (500, "upstream_failed"),
        (503, "upstream_failed"),
    ],
)
def test_maps_provider_failures_without_retrying(sarvam, status, code):
    sarvam.status = status
    with pytest.raises(ClassifierError) as error:
        classify(sarvam)
    assert error.value.code == code
    assert len(sarvam.requests) == 1


def test_maps_timeouts(sarvam):
    sarvam.raises = httpx.ReadTimeout("slow")
    with pytest.raises(ClassifierError) as error:
        classify(sarvam)
    assert error.value.code == "timeout"
    assert len(sarvam.requests) == 1


def test_maps_connection_errors(sarvam):
    sarvam.raises = httpx.ConnectError("offline")
    with pytest.raises(ClassifierError) as error:
        classify(sarvam)
    assert error.value.code == "upstream_failed"


@pytest.mark.parametrize(
    "content",
    [None, "", "Education", '{"category": "education"', '{"category": "rent", "reason": "x"}'],
)
def test_rejects_malformed_model_output(sarvam, content):
    sarvam.content = content
    with pytest.raises(ClassifierError) as error:
        classify(sarvam)
    assert error.value.code == "invalid_model_output"


def test_rejects_truncated_output(sarvam):
    sarvam.finish_reason = "length"
    with pytest.raises(ClassifierError) as error:
        classify(sarvam)
    assert error.value.code == "invalid_model_output"


def test_the_key_is_never_sent_on_to_another_address():
    ours = SarvamClassifier(FAKE_KEY)._client._client_wrapper.httpx_client.httpx_client
    assert ours.follow_redirects is False


def test_an_unreadable_reply_becomes_a_code():
    def garbled(_):
        return httpx.Response(200, content=b'{"id": "\xff"}')

    http = httpx.AsyncClient(transport=httpx.MockTransport(garbled))
    with pytest.raises(ClassifierError) as raised:
        asyncio.run(SarvamClassifier(FAKE_KEY, http).classify(["print"]))
    assert raised.value.code == "upstream_failed"
