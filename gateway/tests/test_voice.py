import asyncio
import base64
import json
import logging
import re
from email import message_from_bytes
from importlib import resources

import httpx
import pytest
from fastapi.testclient import TestClient

from paisapilot_gateway.app import create_app
from paisapilot_gateway.sarvam import SPEAKERS, ClassifierError, SarvamClassifier
from paisapilot_gateway.voice import (
    CATALOG,
    MAX_AUDIO_BYTES,
    PASSAGES,
    SAMPLES,
    looks_like_mp3,
    read_speech,
    read_transcript,
)

from .conftest import CODE, FAKE_KEY, NOW, SHARED, access, bearer

CONTRACT = json.loads((SHARED / "golden" / "voice_contract.json").read_text())
MP3 = b"\xff\xf3\xc0\xc4" + bytes(60)
HEARD = "I paid ₹240 at Neem Cafe."
CALLS = [("transcribe", {"sample": "cafe_english"}), ("speak", {"passage": "estimate_hindi"})]


class FakeSpeech:
    """Stands in for Sarvam's two speech endpoints at the HTTP layer."""

    def __init__(self) -> None:
        self.requests: list[httpx.Request] = []
        self.status = 200
        self.raises: Exception | None = None
        self.heard: dict = {"request_id": "r", "transcript": HEARD, "language_code": "en-IN"}
        self.read: dict = {"request_id": "r", "audios": [base64.b64encode(MP3).decode()]}

    def __call__(self, request: httpx.Request) -> httpx.Response:
        self.requests.append(request)
        if self.raises is not None:
            raise self.raises
        if self.status != 200:
            return httpx.Response(self.status, json={"error": {"message": "provider text"}})
        listening = request.url.path == "/speech-to-text"
        return httpx.Response(200, json=self.heard if listening else self.read)

    def form(self) -> dict[str, bytes]:
        [request] = self.requests
        head = f"Content-Type: {request.headers['content-type']}\r\n\r\n".encode()
        parts = message_from_bytes(head + request.content).get_payload()
        return {
            p.get_param("name", header="content-disposition"): p.get_payload(decode=True)
            for p in parts
        }


@pytest.fixture
def speech() -> FakeSpeech:
    return FakeSpeech()


@pytest.fixture
def client(speech, make_app) -> TestClient:
    return TestClient(make_app(provider=speech), headers=bearer(CODE))


def test_packaged_files_match_the_shared_ones():
    packaged = resources.files("paisapilot_gateway").joinpath("voice")
    shared = {p.name: p.read_bytes() for p in (SHARED / "voice").iterdir()}
    assert {p.name: p.read_bytes() for p in packaged.iterdir()} == shared
    named = {item["recording"] for group in (SAMPLES, PASSAGES) for item in group.values()}
    assert shared.keys() == named | {"voice.json"}
    assert all(looks_like_mp3(shared[name]) for name in named)


def test_a_sample_sends_only_its_bundled_recording(client, speech):
    response = client.post("/v1/voice/transcribe", json={"sample": "metro_hindi"})
    assert response.status_code == 200
    assert response.json() == {"transcript": HEARD}
    assert response.headers["cache-control"] == "no-store"
    assert str(speech.requests[0].url) == "https://api.sarvam.ai/speech-to-text"
    assert speech.form() == {
        "file": (SHARED / "voice" / "sample_metro_hindi.mp3").read_bytes(),
        "model": b"saaras:v4",
        "mode": b"translate",
        "language_code": b"hi-IN",
        "keyterms": b"null",  # The SDK adds this. No hint about the answer is given.
    }


@pytest.mark.parametrize("code", PASSAGES)
def test_a_passage_sends_only_its_prepared_text_in_a_stock_voice(client, speech, code):
    response = client.post("/v1/voice/speak", json={"passage": code})
    assert response.status_code == 200
    assert response.json() == {"format": "mp3", "audio": base64.b64encode(MP3).decode()}
    assert response.headers["cache-control"] == "no-store"
    [request] = speech.requests
    assert str(request.url) == "https://api.sarvam.ai/text-to-speech"
    assert json.loads(request.content) == {
        "text": PASSAGES[code]["text"],
        "language_code": PASSAGES[code]["language"],
        "model": "bulbul:v4-flash",
        "speaker": SPEAKERS[PASSAGES[code]["language"]],
        "output_audio_codec": "mp3",
    }


@pytest.mark.parametrize("path", ["transcribe", "speak"])
@pytest.mark.parametrize("example", CONTRACT["invalid_requests"], ids=lambda e: e["name"])
def test_anything_else_is_refused_before_sarvam_and_not_echoed(client, speech, path, example):
    response = client.post(f"/v1/voice/{path}", json=example["body"])
    assert (response.status_code, response.json()) == (422, {"error": "invalid_request"})
    assert speech.requests == []


@pytest.mark.parametrize("path", ["transcribe", "speak"])
def test_uploads_are_refused(client, speech, path):
    small = client.post(f"/v1/voice/{path}", files={"file": ("me.mp3", MP3, "audio/mpeg")})
    large = client.post(f"/v1/voice/{path}", files={"file": ("me.mp3", MP3 * 40, "audio/mpeg")})
    assert (small.status_code, large.status_code) == (422, 413)
    assert speech.requests == []


@pytest.mark.parametrize("example", CONTRACT["invalid_transcripts"], ids=lambda e: e["name"])
def test_malformed_transcripts_are_not_passed_on(client, speech, example):
    with pytest.raises(ValueError):
        read_transcript(example["text"])
    speech.heard["transcript"] = example["text"]
    response = client.post("/v1/voice/transcribe", json={"sample": "cafe_english"})
    assert (response.status_code, response.json()) == (502, {"error": "invalid_model_output"})


@pytest.mark.parametrize(
    "audios",
    [
        None,
        [],
        ["not base64!"],
        [base64.b64encode(b"<html>sorry</html>").decode()],
        [base64.b64encode(b"RIFF1234WAVE").decode()],
        [base64.b64encode(MP3).decode()] * 2,
        [240],
        [""],
    ],
)
def test_malformed_audio_is_not_passed_on(client, speech, audios):
    speech.read["audios"] = audios
    response = client.post("/v1/voice/speak", json={"passage": "estimate_english"})
    assert (response.status_code, response.json()) == (502, {"error": "invalid_model_output"})


def test_oversized_audio_is_refused():
    huge = base64.b64encode(MP3 + bytes(MAX_AUDIO_BYTES)).decode()
    with pytest.raises(ValueError, match="too large"):
        read_speech([huge])


@pytest.mark.parametrize(("path", "body"), CALLS)
@pytest.mark.parametrize(
    ("status", "code", "answer"),
    [
        (403, "ai_unavailable", 503),
        (402, "credits_exhausted", 503),
        (429, "rate_limited", 429),
        (500, "upstream_failed", 502),
        (503, "upstream_failed", 502),
    ],
)
def test_outages_become_codes_and_are_not_retried(client, speech, path, body, status, code, answer):
    speech.status = status
    response = client.post(f"/v1/voice/{path}", json=body)
    assert (response.status_code, response.json()) == (answer, {"error": code})
    assert len(speech.requests) == 1


@pytest.mark.parametrize(("path", "body"), CALLS)
@pytest.mark.parametrize(
    ("raises", "code"),
    [(httpx.ReadTimeout("slow"), "timeout"), (httpx.ConnectError("down"), "upstream_failed")],
)
def test_network_failures_become_codes_and_are_not_retried(
    client, speech, path, body, raises, code
):
    speech.raises = raises
    assert client.post(f"/v1/voice/{path}", json=body).json() == {"error": code}
    assert len(speech.requests) == 1


@pytest.mark.parametrize(("path", "body"), CALLS)
def test_works_without_a_key_by_reporting_ai_disabled(path, body):
    response = TestClient(create_app(None, access=access(), clock=lambda: NOW)).post(
        f"/v1/voice/{path}", json=body, headers=bearer(CODE)
    )
    assert (response.status_code, response.json()) == (503, {"error": "ai_disabled"})


def test_logs_never_contain_the_words_or_the_key(client, speech, caplog):
    caplog.set_level(logging.DEBUG, logger="paisapilot")
    for path, body in CALLS:
        client.post(f"/v1/voice/{path}", json=body)
    speech.status = 500
    for path, body in CALLS:
        client.post(f"/v1/voice/{path}", json=body)
    assert "upstream_failed" in caplog.text
    for private in ("Neem", "₹", "cafe_english", "provider text", FAKE_KEY):
        assert private not in caplog.text


def test_provider_replies_the_sdk_cannot_read_stay_out_of_the_error(speech):
    speech.heard = {"transcript": {"private": "words"}}
    http = httpx.AsyncClient(transport=httpx.MockTransport(speech))
    with pytest.raises(ClassifierError) as error:
        asyncio.run(SarvamClassifier(FAKE_KEY, http).transcribe("cafe_english"))
    assert error.value.code == "invalid_model_output"
    assert "private" not in str(error.value)


def test_everything_that_can_be_sent_is_made_up_and_impersonal():
    text = json.dumps([*CATALOG["samples"], *CATALOG["passages"]], ensure_ascii=False)
    assert not re.search(r"@|\+91|\d{4,}|UPI|https?:", text)
    for passage in CATALOG["passages"]:
        assert len(passage["text"]) <= 2500
    assert "made-up example" in PASSAGES["estimate_english"]["text"]
    assert "काल्पनिक उदाहरण" in PASSAGES["estimate_hindi"]["text"]
