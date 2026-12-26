import json
import shutil
import tempfile
from datetime import UTC, date, datetime
from pathlib import Path

import httpx
import pgserver
import psycopg
import pytest
from fastapi.testclient import TestClient

from paisapilot_gateway.access import Access, entry_for
from paisapilot_gateway.app import create_app
from paisapilot_gateway.quota import Limits, PostgresStore, Quota, SqliteStore
from paisapilot_gateway.sarvam import SarvamClassifier

SHARED = Path(__file__).resolve().parents[2] / "shared"
FAKE_KEY = "test-key-not-real"
CODE = "2222-3333-4444-5555-6666-7777-8888"
TEXT_ONLY_CODE = "9999-3333-4444-5555-6666-7777-8888"
EXPIRED_CODE = "aaaa-3333-4444-5555-6666-7777-8888"
NOW = datetime(2026, 12, 26, 6, 30, tzinfo=UTC)
ROOMY = Limits(total_paise=100_000, daily_paise=100_000, calls_per_day=1000, calls_per_minute=1000)


def bearer(code: str) -> dict[str, str]:
    return {"authorization": f"Bearer {code}"}


def access() -> Access:
    return Access.parse(
        ",".join(
            [
                entry_for("demo", CODE, date(2026, 12, 31), {"text", "voice", "capture"}),
                entry_for("phone", TEXT_ONLY_CODE, date(2026, 12, 31), {"text"}),
                entry_for("old", EXPIRED_CODE, date(2026, 12, 25), {"text"}),
            ]
        )
    )


@pytest.fixture
def ledger_of_calls(tmp_path) -> SqliteStore:
    store = SqliteStore(tmp_path / "quota.db")
    store.create()
    return store


@pytest.fixture
def make_app(sarvam, ledger_of_calls):
    """The real gateway with a stand-in for Sarvam behind it."""

    def make(
        limits: Limits = ROOMY,
        *,
        store=ledger_of_calls,
        clock=lambda: NOW,
        provider=sarvam,
        **options,
    ):
        http = httpx.AsyncClient(transport=httpx.MockTransport(provider))
        options.setdefault("access", access())
        options.setdefault("quota", Quota(store, limits, clock) if store else None)
        return create_app(SarvamClassifier(FAKE_KEY, http), clock=clock, **options)

    return make


@pytest.fixture
def client(make_app) -> TestClient:
    return TestClient(make_app(), headers=bearer(CODE))


@pytest.fixture(scope="session")
def postgres():
    # The socket path has to be short.
    folder = tempfile.mkdtemp(prefix="pp", dir="/tmp")  # noqa: S108
    server = pgserver.get_server(folder, cleanup_mode="stop")
    yield server.get_uri()
    server.cleanup()
    shutil.rmtree(folder, ignore_errors=True)


@pytest.fixture(params=["sqlite", "postgres"])
def store(request, tmp_path):
    """An empty, prepared store of each kind."""
    if request.param == "sqlite":
        made = SqliteStore(tmp_path / "both.db")
    else:
        url = request.getfixturevalue("postgres")
        with psycopg.connect(url) as connection:
            connection.execute("DROP TABLE IF EXISTS gateway_usage, gateway_trials")
        made = PostgresStore(url)
    made.create()
    return made


def reopened(store):
    """What a restarted gateway would open."""
    return SqliteStore(store.path) if isinstance(store, SqliteStore) else PostgresStore(store.url)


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
