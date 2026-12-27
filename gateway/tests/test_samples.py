"""The made-up samples that anyone may have read live. Without a code, one can only name one."""

import asyncio
import json
import re
import sqlite3
from dataclasses import replace
from datetime import timedelta
from importlib import resources
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from paisapilot_gateway.access import Access
from paisapilot_gateway.app import from_environment
from paisapilot_gateway.quota import COST_PAISE, Limits, Quota
from paisapilot_gateway.sarvam import ClassifierError

from .conftest import CODE, NOW, ROOMY, bearer, reopened
from .test_capture import FakeCapture, refused

APP = Path(__file__).resolve().parents[2] / "app" / "assets"
PACKAGED = resources.files("paisapilot_gateway")
CATALOG = json.loads((APP / "samples" / "samples.json").read_text("utf-8"))
OPEN = replace(ROOMY, sample_total_paise=100_000, sample_daily_paise=100_000)
METRO = "1 kharcha: Metro, Gulmohar Metro ₹60. Sahi hai?"
CAFE = "1 expense: Café, Neem Café ₹240. Is that right?"


@pytest.fixture(autouse=True)
def no_waiting(monkeypatch):
    monkeypatch.setattr("paisapilot_gateway.sarvam.POLL_SECONDS", 0)


@pytest.fixture
def capture() -> FakeCapture:
    made = FakeCapture()
    made.result = {"status": "Successful", "amount_inr": 112}
    return made


@pytest.fixture
def stranger(capture, make_app, store) -> TestClient:
    """Someone with no code, while the samples are open."""
    return TestClient(make_app(OPEN, provider=capture, store=store))


def ask(client, what: str, sample: str, **more):
    return client.post(f"/v1/samples/{what}", json={"sample": sample, **more})


def say(client, text: str, language="hi-IN", sample="metro_hindi"):
    return ask(client, "tts", sample, text=text, language_code=language)


def test_the_packaged_samples_are_the_ones_the_page_shows():
    names = {f for image in CATALOG["images"] for f in image["files"]} | {"samples.json"}
    for name in names:
        packaged = PACKAGED.joinpath("samples", name).read_bytes()
        assert packaged == (APP / "samples" / name).read_bytes(), name
    for clip in CATALOG["recordings"]:
        packaged = PACKAGED.joinpath("voice", clip["file"]).read_bytes()
        assert packaged == (APP / "voice" / clip["file"]).read_bytes(), clip["file"]


@pytest.mark.parametrize("image", CATALOG["images"], ids=lambda i: i["code"])
def test_a_named_image_is_read_from_the_gateways_own_copy(stranger, capture, store, image):
    if image["kind"] == "history":
        capture.result = {"source": "LeafPay", "rows": []}
    reply = ask(stranger, "extract", image["code"])
    assert reply.status_code == 200
    assert reply.json()["result"] == capture.result
    parts = capture.form()
    pictures = [(APP / "samples" / name).read_bytes() for name in image["files"]]
    assert [data for name, _, data in parts if name == "file"] == pictures
    schema = json.loads(next(data for name, _, data in parts if name == "schema"))
    assert ("rows" in schema["properties"]) == (image["kind"] == "history")
    cost = COST_PAISE["extract"] * len(pictures)
    used = store.read()
    assert used[("budget", "total")] == cost
    assert used[("samples", "ever")] == used[("samples", "2026-12-26")] == cost


@pytest.mark.parametrize("clip", CATALOG["recordings"], ids=lambda c: c["code"])
def test_a_named_recording_is_written_down(stranger, capture, clip):
    reply = ask(stranger, "dictate", clip["code"])
    assert reply.status_code == 200
    assert reply.json()["text"] == "Chai 20"
    [sent] = [data for name, _, data in capture.form() if name == "file"]
    assert sent == (APP / "voice" / clip["file"]).read_bytes()


@pytest.mark.parametrize(
    ("sample", "text", "language"),
    [
        ("metro_hindi", METRO, "hi-IN"),
        ("metro_hindi", "1 kharcha: मेट्रो, गुलमोहर मेट्रो ₹60. Sahi hai?", "hi-IN"),
        ("cafe_english", CAFE, "en-IN"),
        ("cafe_english", "1 expense: Neem Cafe ₹240. Is that right?", "en-IN"),
    ],
)
def test_a_list_in_the_samples_own_words_is_read_back(stranger, capture, sample, text, language):
    reply = say(stranger, text, language, sample)
    assert reply.status_code == 200
    assert reply.json()["format"] == "mp3"
    assert json.loads(capture.requests[0].content)["text"] == text


@pytest.mark.parametrize(
    "text",
    [
        "1 kharcha: Asha ₹60. Sahi hai?",
        "1 kharcha: Metro ₹61. Sahi hai?",
        "1 expense: Café, Neem Café ₹240. Is that right?",
        "metro " * 13,
        "₹60",
        "",
        "metro\u202e metro metro",
    ],
    ids=["a name", "a price", "another sample", "over and over", "no list", "nothing", "hidden"],
)
def test_nothing_else_can_be_read_aloud(stranger, capture, store, text):
    assert refused(say(stranger, text)) == (422, "invalid_request")
    assert capture.requests == []
    assert store.read() == {("budget", "total"): 0}


@pytest.mark.parametrize(
    ("what", "body"),
    [
        ("extract", {}),
        ("extract", {"sample": "mine"}),
        ("extract", {"sample": "metro_hindi"}),
        ("extract", {"sample": "../samples/receipt"}),
        ("extract", {"sample": "receipt", "kind": "statement"}),
        ("extract", {"sample": ["receipt"]}),
        ("dictate", {"sample": "receipt"}),
        ("dictate", {"sample": "metro_hindi", "language_code": "hi-IN"}),
        ("tts", {"sample": "metro_hindi", "text": METRO, "language_code": "ta-IN"}),
        ("tts", {"text": METRO, "language_code": "hi-IN"}),
    ],
)
def test_a_stranger_can_only_name_a_sample(stranger, capture, store, what, body):
    reply = stranger.post(f"/v1/samples/{what}", json=body)
    assert refused(reply) == (422, "invalid_request")
    assert capture.requests == []
    assert store.read() == {("budget", "total"): 0}


def test_a_file_cannot_be_put_in_its_place(stranger, capture):
    picture = (APP / "samples" / "receipt.png").read_bytes()
    reply = stranger.post("/v1/samples/extract", files={"file": ("a.png", picture, "image/png")})
    assert refused(reply) == (413, "too_large")
    small = stranger.post("/v1/samples/extract", files={"file": ("a.png", b"\x89PNG", "image/png")})
    assert refused(small) == (422, "invalid_request")
    assert capture.requests == []


@pytest.mark.parametrize(
    "path", ["extract", "dictate", "tts", "decide", "classify", "strategy", "insights"]
)
def test_everything_else_still_needs_a_code(stranger, path):
    assert refused(stranger.post(f"/v1/{path}", json={"sample": "receipt"})) == (
        401,
        "unauthorised",
    )
    assert refused(stranger.get("/v1/samples/extract")) == (401, "unauthorised")


def test_the_samples_are_closed_unless_they_were_opened(capture, make_app):
    closed = TestClient(make_app(provider=capture))
    assert refused(ask(closed, "extract", "receipt")) == (401, "unauthorised")
    assert "samples" not in closed.get("/health").json()
    with_code = TestClient(closed.app, headers=bearer(CODE))
    assert ask(with_code, "extract", "receipt").status_code == 404
    assert capture.requests == []


def test_the_page_can_see_that_they_are_open(stranger):
    assert stranger.get("/health").json() == {
        "status": "ok",
        "ai": "configured",
        "samples": "open",
    }


def test_open_samples_need_no_codes_or_trials(capture, make_app):
    client = TestClient(make_app(OPEN, provider=capture, access=Access([])))
    assert client.get("/health").json()["ai"] == "configured"
    assert ask(client, "extract", "receipt").status_code == 200


@pytest.mark.parametrize("cap", ["sample_total_paise", "sample_daily_paise"])
def test_strangers_stop_at_their_own_budget_and_codes_go_on(make_app, capture, store, cap):
    limits = replace(OPEN, **{cap: COST_PAISE["extract"] * 2})
    client = TestClient(make_app(limits, provider=capture, store=store))
    assert [ask(client, "extract", "receipt").status_code for _ in range(2)] == [200, 200]
    before = store.read()
    again = TestClient(make_app(limits, provider=capture, store=reopened(store)))
    assert refused(ask(again, "extract", "receipt")) == (429, "samples_used")
    assert store.read() == before, "a refusal costs nothing"
    paid = again.post(
        "/v1/tts",
        json={"text": "Chai ₹20", "language_code": "hi-IN"},
        headers=bearer(CODE),
    )
    assert paid.status_code == 200


def test_strangers_also_count_towards_the_whole_budget(make_app, capture, store):
    limits = replace(OPEN, daily_paise=COST_PAISE["extract"])
    client = TestClient(make_app(limits, provider=capture, store=store))
    assert ask(client, "extract", "receipt").status_code == 200
    assert refused(ask(client, "extract", "receipt")) == (429, "budget_reached")


def test_the_day_starts_again_but_the_total_never_does(store):
    now = [NOW]
    limits = replace(OPEN, sample_daily_paise=120, sample_total_paise=300)
    quota = Quota(store, limits, lambda: now[0])

    def read() -> None:
        asyncio.run(quota.reserve("extract", "anyone", samples=True))

    read()
    with pytest.raises(ClassifierError, match="samples_used"):
        read()
    now[0] += timedelta(days=10)
    read()
    assert store.read()[("samples", "ever")] == 240
    assert ("samples", "2026-12-26") not in store.read(), "old days are cleared"
    now[0] += timedelta(days=10)
    with pytest.raises(ClassifierError, match="samples_used"):
        read()


def test_a_lost_budget_stops_the_samples_too(make_app, capture, ledger_of_calls):
    client = TestClient(make_app(OPEN, provider=capture))
    with sqlite3.connect(ledger_of_calls.path) as connection:
        connection.execute("DELETE FROM gateway_usage")
    assert refused(ask(client, "extract", "receipt")) == (503, "quota_unavailable")
    assert capture.requests == []


def test_one_address_gets_ten_images_an_hour(stranger):
    replies = [ask(stranger, "extract", "receipt").status_code for _ in range(11)]
    assert replies == [*[200] * 10, 429]


def test_the_approved_budget_for_strangers():
    opened = Limits.checked(30_000, 7_500, samples=True)
    assert (opened.sample_total_paise, opened.sample_daily_paise) == (10_000, 3_000)
    closed = Limits.checked(30_000, 7_500)
    assert (closed.sample_total_paise, closed.sample_daily_paise) == (0, 0)


@pytest.fixture
def switched(monkeypatch, ledger_of_calls):
    def start(**settings) -> TestClient:
        for name in ("RENDER", "PAISAPILOT_ACCESS", "PAISAPILOT_TRIAL", "PAISAPILOT_SAMPLES"):
            monkeypatch.delenv(name, raising=False)
        monkeypatch.setenv("SARVAM_API_KEY", "not-real")
        monkeypatch.setenv("PAISAPILOT_QUOTA", f"sqlite:{ledger_of_calls.path}")
        for name, value in settings.items():
            monkeypatch.setenv(name, value)
        return TestClient(from_environment())

    return start


@pytest.mark.parametrize("settings", [{}, *({"PAISAPILOT_SAMPLES": v} for v in ("", " ", "off"))])
def test_only_the_owner_opens_them(switched, settings):
    client = switched(**settings)
    assert client.get("/health").json() == {"status": "ok", "ai": "disabled"}
    assert ask(client, "extract", "receipt").status_code == 401


def test_the_word_on_opens_them(switched):
    assert switched(PAISAPILOT_SAMPLES="on").get("/health").json()["samples"] == "open"


@pytest.mark.parametrize("missing", ["SARVAM_API_KEY", "PAISAPILOT_QUOTA"])
def test_they_are_not_offered_when_nothing_could_be_read(switched, missing):
    client = switched(PAISAPILOT_SAMPLES="on", **{missing: ""})
    assert client.get("/health").json() == {"status": "ok", "ai": "disabled"}


def test_a_mistyped_switch_stops_the_gateway(switched):
    with pytest.raises(ValueError, match="PAISAPILOT_SAMPLES"):
        switched(PAISAPILOT_SAMPLES="yes")


def test_the_hosting_file_and_the_example_leave_them_closed():
    root = Path(__file__).parents[1]
    hosting = (root / "render.yaml").read_text()
    assert re.search(r"key: PAISAPILOT_SAMPLES\n +sync: false\n", hosting)
    assert "\nPAISAPILOT_SAMPLES=off\n" in (root / ".env.example").read_text()
