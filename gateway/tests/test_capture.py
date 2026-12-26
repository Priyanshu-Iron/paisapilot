"""The four routes that pass on something of the person's own, once they have approved it."""

import asyncio
import base64
import json
import logging
import re
from dataclasses import replace
from datetime import timedelta
from email import message_from_bytes
from importlib import resources

import httpx
import pytest
from fastapi.testclient import TestClient

from paisapilot_gateway.access import entry_for
from paisapilot_gateway.ip_limit import IpLimit
from paisapilot_gateway.quota import COST_PAISE, MAX_TOTAL_PAISE, Limits, Quota
from paisapilot_gateway.sarvam import ClassifierError

from .conftest import CODE, FAKE_KEY, NOW, ROOMY, SHARED, bearer

OPEN = replace(ROOMY, trials=100, trials_per_day=100, trials_per_minute=100)


def test_packaged_capture_rules_match_the_shared_file():
    packaged = resources.files("paisapilot_gateway").joinpath("capture.json").read_bytes()
    assert packaged == (SHARED / "capture.json").read_bytes()


def test_codes_can_be_made_for_capture():
    entry = entry_for("judge", "2222-3333-4444-5555-6666-7777-8888", NOW.date(), {"capture"})
    assert "|capture|" in entry


def test_extract_reserves_for_every_page(ledger_of_calls):
    quota = Quota(ledger_of_calls, ROOMY, lambda: NOW)
    asyncio.run(quota.reserve("extract", "phone", units=3))
    used = ledger_of_calls.read()
    assert used[("budget", "total")] == 360
    assert used[("calls:phone", "2026-12-26")] == 1, "one approval is one call"


def test_a_job_that_does_not_fit_the_budget_is_not_started(ledger_of_calls):
    quota = Quota(ledger_of_calls, replace(ROOMY, daily_paise=359), lambda: NOW)
    with pytest.raises(ClassifierError, match="budget_reached"):
        asyncio.run(quota.reserve("extract", "phone", units=3))
    assert ledger_of_calls.read() == {("budget", "total"): 0}


def test_capture_prices_cover_the_worst_case():
    """Listed prices on 26 December 2026, plus 18% GST."""
    gst = 1.18
    limits = json.loads((SHARED / "capture.json").read_text())["limits"]
    assert 100 * gst < COST_PAISE["extract"]
    assert 50 * limits["max_audio_seconds"] / 60 * gst < COST_PAISE["dictate"]
    assert limits["max_speech"] * 0.2 * gst < COST_PAISE["tts"]
    # Prism costs ₹4 per million tokens, and a token is at least one byte of a 16 KB body.
    assert (16_384 + 10 * 500) * 400 / 1_000_000 * gst < COST_PAISE["decide"]


def test_the_approved_budget_is_allowed_and_ten_times_it_is_not():
    assert MAX_TOTAL_PAISE == 30_000
    Limits.checked(30_000, 7_500)
    with pytest.raises(ValueError, match="PAISAPILOT_TOTAL_PAISE"):
        Limits.checked(300_000, 7_500)


@pytest.mark.parametrize(("operation", "allowed"), [("extract", 10), ("dictate", 20)])
def test_each_address_gets_so_many_an_hour(operation, allowed):
    now = [NOW]
    limit = IpLimit(clock=lambda: now[0])
    assert [limit.allow(operation, "203.0.113.7") for _ in range(allowed + 1)] == [
        *[True] * allowed,
        False,
    ]
    assert limit.allow(operation, "203.0.113.8"), "someone else"
    now[0] += timedelta(minutes=61)
    assert limit.allow(operation, "203.0.113.7")


def test_addresses_are_kept_only_as_salted_hashes_and_forgotten():
    now = [NOW]
    limit = IpLimit(clock=lambda: now[0])
    limit.allow("extract", "203.0.113.7")
    assert "203.0.113.7" not in repr(vars(limit))
    assert vars(limit).keys() and limit.size == 1
    now[0] += timedelta(hours=2)
    limit.allow("extract", "203.0.113.8")
    assert limit.size == 1, "the first is gone"


def test_the_hosting_file_has_the_approved_budget_and_only_our_page():
    text = (SHARED.parent / "gateway" / "render.yaml").read_text()
    for name, value in {
        "PAISAPILOT_TOTAL_PAISE": '"30000"',
        "PAISAPILOT_DAILY_PAISE": '"7500"',
        "PAISAPILOT_ALLOWED_ORIGINS": "https://priyanshu-iron.github.io",
    }.items():
        assert re.search(rf"key: {name}\n +value: {re.escape(value)}\n", text), name


@pytest.fixture
def trial(make_app, ledger_of_calls):
    ledger_of_calls.create_trials()

    def start(provider) -> TestClient:
        client = TestClient(make_app(OPEN, provider=provider))
        token = client.post("/v1/trial", json={}).json()["token"]
        client.headers["authorization"] = f"Bearer {token}"
        return client

    return start


RULES = json.loads((SHARED / "capture.json").read_text())
PNG = b"\x89PNG\r\n\x1a\n" + bytes(200)
WEBM = b"\x1a\x45\xdf\xa3" + bytes(200)
MP3 = b"\xff\xf3\xc0\xc4" + bytes(60)
ROW = {"payee_name": "Gulmohar Tea Stall", "amount_inr": 20, "direction": "debit"}
RECORD = {
    "amount_inr": "20",
    "direction": "debit",
    "date": "2026-12-26",
    "time": "09:05",
    "payee": "Gulmohar Tea Stall",
    "source": "screenshot",
}
PAIR = {"a": RECORD, "b": {**RECORD, "time": None, "source": "voice"}}
USAGE = {"pages_total": 1, "pages_processed": 1, "pages_succeeded": 1, "pages_failed": 0}


class FakeCapture:
    """Stands in for Document AI, Dictate, Bulbul and Prism at the HTTP layer."""

    def __init__(self) -> None:
        self.requests: list[httpx.Request] = []
        self.refusals: list[httpx.Response] = []
        self.statuses = ["pending", "running", "completed"]
        self.result: object = {"source": "PhonePe", "rows": [ROW]}
        self.annotations: object = {"source": {"confidence": 0.9, "sources": []}, "rows": []}
        self.heard = {
            "request_id": "r",
            "model": "dictate-v1-2026-11-05",
            "transcript": "chai bees",
            "text": "Chai 20",
            "language_code": "hi-IN",
            "corrections": [],
            "degraded": None,
            "usage": {"audio_duration_s": 2.5, "words": 2},
            "output": {
                "text": '{"expenses":[]}',
                "degraded": None,
                "usage": {"llm_input_tokens": 1, "llm_output_tokens": 1},
            },
        }
        self.sure = 0.93

    def __call__(self, request: httpx.Request) -> httpx.Response:
        self.requests.append(request)
        if self.refusals and request.method == "POST":
            return self.refusals.pop(0)
        path = request.url.path
        if path.endswith("/extract"):
            return httpx.Response(201, json={"job_id": "j1", "status": "pending", "run_id": "r1"})
        if path.endswith("/status"):
            status = self.statuses.pop(0) if len(self.statuses) > 1 else self.statuses[0]
            when = "2026-12-26T00:00:00Z"
            body = {"job_id": "j1", "status": status, "usage": USAGE}
            return httpx.Response(200, json={**body, "created_at": when, "updated_at": when})
        if path.endswith("/results"):
            body = {"type": "extract", "job_id": "j1", "status": "completed", "usage": USAGE}
            found = {"result": self.result, "annotations": self.annotations}
            return httpx.Response(200, json={**body, **found, "version": 1})
        if path == "/v2/dictate":
            return httpx.Response(200, json=self.heard)
        if path == "/v2/systemone":
            asked = json.loads(request.content)["questions"]
            answers = {name: {"type": "noul", "noul": self.sure} for name in asked}
            usage = {"input_tokens": 90, "output_tokens": 0}
            return httpx.Response(
                200, json={"model": "sarvam-prism", "answers": answers, "usage": usage}
            )
        assert path == "/text-to-speech"
        return httpx.Response(
            200, json={"request_id": "r", "audios": [base64.b64encode(MP3).decode()]}
        )

    def form(self, index: int = 0) -> list[tuple[str, str | None, bytes]]:
        request = self.requests[index]
        head = f"Content-Type: {request.headers['content-type']}\r\n\r\n".encode()
        return [
            (
                p.get_param("name", header="content-disposition"),
                p.get_filename(),
                p.get_payload(decode=True),
            )
            for p in message_from_bytes(head + request.content).get_payload()
        ]


@pytest.fixture(autouse=True)
def no_waiting(monkeypatch):
    monkeypatch.setattr("paisapilot_gateway.sarvam.POLL_SECONDS", 0)


@pytest.fixture
def capture() -> FakeCapture:
    return FakeCapture()


@pytest.fixture
def client(capture, make_app) -> TestClient:
    return TestClient(make_app(provider=capture), headers=bearer(CODE))


def extract(client, *files: bytes, kind="history", names=("my name.png",)):
    named = [("file", (names[i % len(names)], f, "image/png")) for i, f in enumerate(files)]
    return client.post("/v1/extract", data={"kind": kind}, files=named)


def dictate(client, **data):
    return client.post("/v1/dictate", data=data, files={"file": ("me.webm", WEBM, "audio/webm")})


def refused(reply) -> tuple[int, str]:
    return reply.status_code, reply.json()["error"]


EVERY = {
    "extract": lambda c: extract(c, PNG),
    "dictate": dictate,
    "tts": lambda c: c.post("/v1/tts", json={"text": "Chai ₹20", "language_code": "hi-IN"}),
    "decide": lambda c: c.post("/v1/decide", json={"pairs": [PAIR]}),
}
each_call = pytest.mark.parametrize("call", EVERY.values(), ids=EVERY.keys())


@pytest.mark.parametrize("kind", ["receipt", "history", "statement"])
def test_extract_sends_the_schema_as_a_string_and_no_model(client, capture, kind):
    if kind == "receipt":
        capture.result = {"status": "Successful", "amount_inr": 20, "payee_name": None}
    assert extract(client, PNG, PNG, kind=kind).status_code == 200
    parts = capture.form()
    assert [(name, data) for name, _, data in parts if name == "file"] == [("file", PNG)] * 2
    fields = {name: data.decode() for name, _, data in parts if name != "file"}
    assert json.loads(fields.pop("schema")) == RULES["extract"][kind]["schema"]
    assert fields == {
        "language": "en-IN",
        "mode": "basic",
        "output_format": "json",
        "instructions": RULES["extract"][kind]["instructions"],
    }


def test_file_names_are_replaced_with_numbers(client, capture):
    extract(client, PNG, PNG, names=("Asha at Gulmohar.png",))
    assert [name for _, name, _ in capture.form() if name] == ["1.png", "2.png"]
    assert b"Asha" not in capture.requests[0].content


@pytest.mark.parametrize("last", ["completed", "partially_completed"])
def test_extract_polls_until_done(client, capture, last):
    capture.statuses = ["pending", "running", last]
    reply = extract(client, PNG)
    assert reply.status_code == 200
    assert reply.json() == {
        "result": capture.result,
        "annotations": capture.annotations,
        "pages": 1,
    }
    assert [r.url.path.rsplit("/", 1)[1] for r in capture.requests] == [
        "extract",
        *["status"] * 3,
        "results",
    ]


def test_other_calls_are_not_repeated_after_a_503(client, capture):
    capture.refusals = [httpx.Response(503, headers={"retry-after": "0"}, json={})]
    assert refused(dictate(client)) == (502, "upstream_failed")
    assert len(capture.requests) == 1


def test_pages_that_failed_are_not_counted_as_read(client, capture, monkeypatch):
    monkeypatch.setitem(USAGE, "pages_total", 3)
    monkeypatch.setitem(USAGE, "pages_failed", 2)
    capture.statuses = ["partially_completed"]
    assert extract(client, PNG, PNG, PNG).json()["pages"] == 1


@pytest.mark.parametrize("last", ["failed", "rejected", "cancelled"])
def test_a_job_that_ends_badly_is_unreadable(client, capture, last):
    capture.statuses = [last]
    assert refused(extract(client, PNG)) == (502, "unreadable")


@pytest.mark.parametrize(
    "result", [None, [], "text", {"other": 1}, {"rows": "many"}, {"rows": [3]}]
)
def test_a_result_that_is_not_our_schema_is_not_passed_on(client, capture, result):
    capture.result = result
    assert refused(extract(client, PNG)) == (502, "invalid_model_output")


# Only Extract has a key that makes a repeat safe after a 503.
@pytest.mark.parametrize(("call", "status"), [("extract", 429), ("extract", 503), ("dictate", 429)])
def test_a_busy_sarvam_is_asked_again_once_after_the_wait_it_names(client, capture, call, status):
    capture.refusals = [httpx.Response(status, headers={"retry-after": "0"}, json={})]
    assert EVERY[call](client).status_code == 200
    posts = [r for r in capture.requests if r.method == "POST"]
    assert len(posts) == 2
    if call == "extract":
        keys = {r.headers["idempotency-key"] for r in posts}
        assert len(keys) == 1, "the same approval must not start two jobs"


@pytest.mark.parametrize(
    "refusals",
    [
        [httpx.Response(429, headers={"retry-after": "11"}, json={})],
        [httpx.Response(429, json={})],
        [httpx.Response(429, headers={"retry-after": "0"}, json={})] * 2,
    ],
    ids=["too long", "no wait named", "twice"],
)
def test_a_wait_that_is_long_unknown_or_repeated_is_refused(client, capture, refusals):
    capture.refusals = list(refusals)
    assert refused(extract(client, PNG)) == (429, "rate_limited")


@each_call
def test_a_timeout_is_never_sent_again(make_app, call):
    seen = []

    def slow(request):
        seen.append(request)
        raise httpx.ReadTimeout("slow")

    reply = call(TestClient(make_app(provider=slow), headers=bearer(CODE)))
    assert refused(reply) == (504, "timeout")
    assert len(seen) == 1


def test_dictate_sends_codemix_and_the_output_rules(client, capture):
    reply = dictate(client)
    assert reply.json() == {
        "text": "Chai 20",
        "transcript": "chai bees",
        "degraded": None,
        "output": '{"expenses":[]}',
        "language_code": "hi-IN",
        "seconds": 2.5,
    }
    parts = capture.form()
    assert [(name, data) for _, name, data in parts if name] == [("1.webm", WEBM)]
    assert {name: data.decode() for name, file, data in parts if not file} == {
        "language_code": "auto",
        "mode": "codemix",
        "output_rules": RULES["dictate"]["output_rules"],
        "model": "dictate-v1-2026-11-05",
    }


def test_dictate_can_be_told_the_language(client, capture):
    assert dictate(client, language_code="ta-IN").status_code == 200
    assert ("language_code", None, b"ta-IN") in capture.form()
    assert refused(dictate(client, language_code="fr-FR")) == (422, "invalid_request")


def test_a_degraded_dictation_is_passed_on(client, capture):
    capture.heard |= {"degraded": "llm_timeout", "output": None}
    reply = dictate(client).json()
    assert (reply["degraded"], reply["output"]) == ("llm_timeout", None)


def test_an_output_that_failed_on_its_own_is_left_out(client, capture):
    capture.heard["output"]["degraded"] = "llm_length"
    assert dictate(client).json()["output"] is None


def test_silence_is_an_answer(client, capture):
    capture.heard |= {"text": "", "transcript": "", "language_code": None}
    reply = dictate(client)
    assert (reply.status_code, reply.json()["text"]) == (200, "")


def test_tts_always_names_the_model(client, capture):
    reply = client.post("/v1/tts", json={"text": "Chai ₹20. Sahi hai?", "language_code": "hi-IN"})
    assert reply.json() == {"format": "mp3", "audio": base64.b64encode(MP3).decode()}
    assert json.loads(capture.requests[0].content) == {
        "text": "Chai ₹20. Sahi hai?",
        "language_code": "hi-IN",
        "model": "bulbul:v4-flash",
        "speaker": RULES["speech"]["voices"]["hi-IN"],
        "output_audio_codec": "mp3",
    }


def test_odia_changes_code_between_dictate_and_bulbul(client, capture):
    client.post("/v1/tts", json={"text": "ଚା ₹20", "language_code": "or-IN"})
    sent = json.loads(capture.requests[0].content)
    assert (sent["language_code"], sent["speaker"]) == ("od-IN", "ipsita_or_customer")


@pytest.mark.parametrize(
    "body",
    [
        {"text": "", "language_code": "hi-IN"},
        {"text": "a" * 501, "language_code": "hi-IN"},
        {"text": "a\x07b", "language_code": "hi-IN"},
        {"text": "chai", "language_code": "ur-IN"},
        {"text": "chai", "language_code": "hi-IN", "speaker": "shubh"},
        {"text": "chai"},
    ],
)
def test_only_short_text_in_a_language_with_a_voice_is_read(client, capture, body):
    assert refused(client.post("/v1/tts", json=body)) == (422, "invalid_request")
    assert capture.requests == []


def test_decide_asks_one_question_for_each_pair(client, capture):
    reply = client.post("/v1/decide", json={"pairs": [PAIR, PAIR]})
    assert reply.json() == {"same": [0.93, 0.93]}
    [request] = capture.requests
    assert json.loads(request.content) == {
        "model": "sarvam-prism",
        "state": {"pair_1": PAIR, "pair_2": PAIR},
        "questions": {
            f"pair_{n}": {
                "type": "noul",
                "instructions": RULES["decide"]["instructions"].replace("{n}", f"pair_{n}"),
                "criteria": RULES["decide"]["criteria"],
            }
            for n in (1, 2)
        },
    }


@pytest.mark.parametrize(
    "change",
    [
        {"upi_reference": "123456789012"},
        {"amount_inr": 20},
        {"amount_inr": "20.5.1"},
        {"direction": "sideways"},
        {"date": "yesterday"},
        {"time": "9"},
        {"payee": "asha@upi"},
        {"payee": "Asha 9876543210"},
        {"payee": "a" * 61},
        {"source": "bank"},
    ],
    ids=str,
)
def test_decide_sends_only_the_listed_fields(client, capture, change):
    body = {"pairs": [{"a": {**RECORD, **change}, "b": RECORD}]}
    assert refused(client.post("/v1/decide", json=body)) == (422, "invalid_request")
    assert capture.requests == []


def test_decide_takes_one_to_ten_pairs(client, capture):
    for count in (0, 11):
        assert refused(client.post("/v1/decide", json={"pairs": [PAIR] * count}))[0] == 422
    assert client.post("/v1/decide", json={"pairs": [PAIR] * 10}).status_code == 200


@pytest.mark.parametrize("sure", [1.2, -0.1, None, "high"])
def test_a_probability_that_is_not_one_is_not_passed_on(client, capture, sure):
    capture.sure = sure
    reply = client.post("/v1/decide", json={"pairs": [PAIR]})
    assert refused(reply) == (502, "invalid_model_output")


def test_a_trial_can_capture_but_still_cannot_use_the_voice_samples(trial, capture):
    client = trial(capture)
    reply = client.post("/v1/decide", json={"pairs": [PAIR]})
    assert (reply.status_code, reply.headers["x-trial-left"]) == (200, "9")
    sample = client.post("/v1/voice/speak", json={"passage": "estimate_hindi"})
    assert refused(sample) == (403, "not_allowed")


def test_three_images_are_one_request_and_three_pages(trial, capture, ledger_of_calls):
    reply = extract(trial(capture), PNG, PNG, PNG)
    assert reply.headers["x-trial-left"] == "9"
    assert ledger_of_calls.read()[("budget", "total")] == 360


@pytest.mark.parametrize(("name", "allowed"), [("extract", 10), ("dictate", 20)])
def test_one_address_is_refused_after_its_share_and_not_charged(
    client, ledger_of_calls, name, allowed
):
    here = {"cf-connecting-ip": "203.0.113.7", "x-forwarded-for": "10.0.0.1"}
    client.headers.update(here)
    for _ in range(allowed):
        assert EVERY[name](client).status_code == 200
    spent = ledger_of_calls.read()[("budget", "total")]
    assert refused(EVERY[name](client)) == (429, "rate_limited")
    assert ledger_of_calls.read()[("budget", "total")] == spent
    client.headers["cf-connecting-ip"] = "203.0.113.8"
    assert EVERY[name](client).status_code == 200


def test_ip_counts_are_never_stored(client, ledger_of_calls):
    client.headers["x-forwarded-for"] = "203.0.113.7, 10.0.0.1"
    extract(client, PNG)
    scopes = {scope for scope, _ in ledger_of_calls.read()}
    assert scopes == {"budget", "calls:demo"}


def test_a_spent_budget_says_to_add_your_own_key(make_app, capture):
    app = make_app(replace(ROOMY, daily_paise=119), provider=capture)
    reply = extract(TestClient(app, headers=bearer(CODE)), PNG)
    assert reply.status_code == 429
    assert reply.json() == {
        "error": "budget_reached",
        "message": "Trial budget used. Add your own key.",
    }
    assert capture.requests == []


@each_call
def test_logs_never_contain_uploads_results_or_the_key(client, capture, caplog, call):
    caplog.set_level(logging.DEBUG)
    call(client)
    capture.refusals = [httpx.Response(500, json={"error": {"message": "Gulmohar 20"}})]
    assert refused(call(client)) == (502, "upstream_failed")
    for secret in ("Gulmohar", "hai", "PhonePe", FAKE_KEY, "my name", "me.webm"):
        assert secret not in caplog.text


def test_a_page_can_read_the_trial_count(client):
    reply = client.get("/v1/status", headers={"origin": "http://localhost:8080"})
    shown = reply.headers["access-control-expose-headers"].lower()
    assert "x-trial-left" in shown


def test_health_answers_under_both_names_without_a_code(make_app, capture):
    client = TestClient(make_app(provider=capture))
    assert client.get("/health").json() == client.get("/healthz").json()
    assert client.get("/health").json() == {"status": "ok", "ai": "configured"}


def test_reading_images_does_not_hold_up_anything_else(make_app, capture, monkeypatch):
    """Two slow jobs fill Extract's own slots, and a read-back still goes through."""
    # Without a pause the jobs spin, and can starve the thread that checks the budget.
    monkeypatch.setattr("paisapilot_gateway.sarvam.POLL_SECONDS", 0.01)
    app = make_app(provider=capture)
    capture.statuses = ["running"]
    headers = bearer(CODE)

    async def run():
        transport = httpx.ASGITransport(app=app)
        async with httpx.AsyncClient(
            transport=transport, base_url="http://t", headers=headers
        ) as web:

            def read():
                files = {"file": ("a.png", PNG, "image/png")}
                return web.post("/v1/extract", data={"kind": "receipt"}, files=files)

            jobs = [asyncio.create_task(read()) for _ in range(2)]
            while sum(r.url.path.endswith("/extract") for r in capture.requests) < 2:
                await asyncio.sleep(0.01)
            third = await read()
            body = {"text": "Chai", "language_code": "hi-IN"}
            heard = await web.post("/v1/tts", json=body)
            capture.statuses = ["completed"]
            capture.result = {"status": "Successful"}
            return third, heard, await asyncio.gather(*jobs)

    third, heard, done = asyncio.run(run())
    assert refused(third) == (429, "busy")
    assert heard.status_code == 200
    assert [r.status_code for r in done] == [200, 200]
