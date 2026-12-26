import json
from pathlib import Path

import httpx
import pytest

SHARED = Path(__file__).resolve().parents[2] / "shared"
FAKE_KEY = "test-key-not-real"


@pytest.fixture(scope="session")
def contract() -> dict:
    return json.loads((SHARED / "golden" / "classification_contract.json").read_text())


class FakeSarvam:
    """Stands in for api.sarvam.ai at the HTTP layer, so the real SDK builds each request."""

    def __init__(self) -> None:
        self.requests: list[httpx.Request] = []
        self.status = 200
        self.content: str | None = json.dumps(
            {"category": "education", "reason": "likely_purpose", "needs_review": False}
        )
        self.reasoning: str | None = None
        self.finish_reason = "stop"
        self.raises: Exception | None = None

    def __call__(self, request: httpx.Request) -> httpx.Response:
        self.requests.append(request)
        if self.raises is not None:
            raise self.raises
        if self.status != 200:
            return httpx.Response(
                self.status,
                json={"error": {"message": "nope", "code": "x", "request_id": "r"}},
            )
        return httpx.Response(
            200,
            json={
                "id": "chatcmpl-test",
                "object": "chat.completion",
                "created": 1,
                "model": "sarvam-105b",
                "choices": [
                    {
                        "index": 0,
                        "message": {
                            "role": "assistant",
                            "content": self.content,
                            "reasoning_content": self.reasoning,
                        },
                        "finish_reason": self.finish_reason,
                    }
                ],
                "usage": {"prompt_tokens": 1, "completion_tokens": 1, "total_tokens": 2},
            },
        )

    def body(self) -> dict:
        assert len(self.requests) == 1
        return json.loads(self.requests[0].content)


@pytest.fixture
def sarvam() -> FakeSarvam:
    return FakeSarvam()
