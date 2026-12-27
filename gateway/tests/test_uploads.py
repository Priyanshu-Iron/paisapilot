"""Files a person approved. They are held in memory, checked, passed on once and dropped."""

import asyncio
import io
import tempfile

import httpx
import pytest
from fastapi.testclient import TestClient
from pypdf import PdfWriter

from .conftest import CODE, TEXT_ONLY_CODE, bearer

PNG = b"\x89PNG\r\n\x1a\n" + bytes(200)
JPEG = b"\xff\xd8\xff\xe0" + bytes(200)
WEBM = b"\x1a\x45\xdf\xa3" + bytes(200)
MB = 1024 * 1024


def pdf(pages: int, password: str | None = None) -> bytes:
    writer = PdfWriter()
    for _ in range(pages):
        writer.add_blank_page(100, 100)
    if password is not None:
        writer.encrypt(password, algorithm="RC4-128")
    out = io.BytesIO()
    writer.write(out)
    return out.getvalue()


class Counting:
    """Stands in for Sarvam and refuses to answer, so only what got that far is counted."""

    def __init__(self) -> None:
        self.requests: list[httpx.Request] = []

    def __call__(self, request: httpx.Request) -> httpx.Response:
        self.requests.append(request)
        return httpx.Response(402, json={"error": {"message": "empty"}})


@pytest.fixture
def beyond() -> Counting:
    return Counting()


@pytest.fixture
def client(beyond, make_app) -> TestClient:
    return TestClient(make_app(provider=beyond), headers=bearer(CODE))


def send(client, *files: bytes, kind: str = "history", name: str = "x.png"):
    return client.post(
        "/v1/extract",
        data={"kind": kind},
        files=[("file", (name, data, "image/png")) for data in files],
    )


def refused(reply) -> tuple[int, str]:
    return reply.status_code, reply.json()["error"]


GOT_THROUGH = (503, "credits_exhausted")


@pytest.mark.parametrize("data", [PNG, JPEG, pdf(1), pdf(10)], ids=["png", "jpeg", "pdf", "10p"])
def test_images_and_short_pdfs_are_passed_on(client, beyond, data):
    assert refused(send(client, data)) == GOT_THROUGH
    assert len(beyond.requests) == 1


def test_an_upload_never_touches_the_disk(client, beyond, monkeypatch):
    def no_file(*_, **__):
        raise AssertionError("wrote an upload to disk")

    monkeypatch.setattr(tempfile, "TemporaryFile", no_file)
    monkeypatch.setattr(tempfile.SpooledTemporaryFile, "rollover", no_file)
    assert refused(send(client, PNG + bytes(4 * MB))) == GOT_THROUGH
    assert len(beyond.requests) == 1


@pytest.mark.parametrize(
    "files",
    [[PNG + bytes(5 * MB)], [PNG + bytes(4 * MB)] * 6],
    ids=["one over 5 MB", "over 20 MB together"],
)
def test_an_image_over_5_mb_is_refused(client, beyond, files):
    assert refused(send(client, *files)) == (413, "too_large")
    assert beyond.requests == []


def test_audio_over_1_mb_is_refused(client, beyond):
    big = {"file": ("a.webm", WEBM + bytes(MB), "audio/webm")}
    assert refused(client.post("/v1/dictate", files=big)) == (413, "too_large")
    assert beyond.requests == []


def test_an_upload_without_a_length_cannot_skip_the_limit(client, beyond):
    def chunks():
        yield b'--b\r\ncontent-disposition: form-data; name="file"; filename="a"\r\n\r\n'
        for _ in range(3):
            yield bytes(MB)

    reply = client.post(
        "/v1/dictate", content=chunks(), headers={"content-type": "multipart/form-data; boundary=b"}
    )
    assert refused(reply) == (413, "too_large")
    assert beyond.requests == []


@pytest.mark.parametrize("data", [b"GIF89a" + bytes(99), b"<html>", b"", b"%PDF-1.7 but broken"])
def test_a_file_is_judged_by_its_bytes(client, beyond, data):
    assert refused(send(client, data)) == (415, "unsupported_file")
    assert beyond.requests == []


def test_a_locked_pdf_is_refused_before_sarvam(client, beyond):
    assert refused(send(client, pdf(1, "secret"), kind="statement")) == (422, "locked_pdf")
    assert beyond.requests == []


@pytest.mark.parametrize("algorithm", ["RC4-128", "AES-128", "AES-256"])
def test_a_pdf_that_only_restricts_editing_is_fine(client, algorithm):
    writer = PdfWriter()
    writer.add_blank_page(100, 100)
    writer.encrypt("", owner_password="owner", algorithm=algorithm)
    out = io.BytesIO()
    writer.write(out)
    assert refused(send(client, out.getvalue(), kind="statement")) == GOT_THROUGH


@pytest.mark.parametrize("files", [[pdf(11)], [PNG] * 11, [pdf(6), pdf(5)]])
def test_more_than_ten_pages_are_refused(client, beyond, files):
    assert refused(send(client, *files)) == (422, "too_many_pages")
    assert beyond.requests == []


@pytest.mark.parametrize(
    "form",
    [
        {"data": {"kind": "history"}},
        {"files": {"file": ("a.png", PNG)}},
        {"data": {"kind": "selfie"}, "files": {"file": ("a.png", PNG)}},
        {"data": {"kind": "history", "schema": "{}"}, "files": {"file": ("a.png", PNG)}},
        {"data": {"kind": "history"}, "files": {"other": ("a.png", PNG)}},
        {"json": {"kind": "history"}},
        {"content": b"--b", "headers": {"content-type": "multipart/form-data; boundary=b"}},
        {"content": b"x", "headers": {"content-type": "multipart/form-data"}},
    ],
)
def test_only_the_listed_parts_are_accepted(client, beyond, form):
    assert refused(client.post("/v1/extract", **form)) == (422, "invalid_request")
    assert beyond.requests == []


def test_audio_must_be_audio(client, beyond):
    for data in (PNG, b"", b"hello"):
        reply = client.post("/v1/dictate", files={"file": ("a.webm", data, "audio/webm")})
        assert refused(reply) == (415, "unsupported_file")
    assert beyond.requests == []


@pytest.mark.parametrize(
    "path", ["/v1/classify", "/v1/strategy", "/v1/insights", "/v1/voice/speak"]
)
def test_old_routes_still_refuse_more_than_1_kb(client, beyond, path):
    assert refused(client.post(path, content=bytes(1025))) == (413, "too_large")
    assert beyond.requests == []


def test_only_a_few_large_uploads_are_held_at_once(make_app, beyond):
    """Each can take 20 MB, and the free host has 512 MB."""
    app = make_app(provider=beyond)

    async def run():
        release = asyncio.Event()

        async def slowly():
            yield b"--b"
            await release.wait()

        transport = httpx.ASGITransport(app=app)
        headers = {**bearer(CODE), "content-type": "multipart/form-data; boundary=b"}
        async with httpx.AsyncClient(transport=transport, base_url="http://t") as web:
            held = [
                asyncio.create_task(web.post("/v1/extract", content=slowly(), headers=headers))
                for _ in range(3)
            ]
            for _ in range(50):
                await asyncio.sleep(0)
            fourth = await web.post("/v1/extract", content=b"--b", headers=headers)
            status = await web.get("/v1/status", headers=headers)
            release.set()
            await asyncio.gather(*held)
            fifth = await web.post("/v1/extract", content=b"--b", headers=headers)
            return fourth, status, fifth

    fourth, status, fifth = asyncio.run(run())
    assert refused(fourth) == (429, "busy")
    assert status.status_code == 200
    assert refused(fifth) == (422, "invalid_request")


def test_a_code_without_the_scope_is_refused_before_the_upload_is_read(make_app, beyond):
    client = TestClient(make_app(provider=beyond), headers=bearer(TEXT_ONLY_CODE))
    assert refused(send(client, PNG)) == (403, "not_allowed")
