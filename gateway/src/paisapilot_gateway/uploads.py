"""Files in a request. Held in memory, judged by their first bytes, and never written to disk."""

import asyncio
import io
import logging
from collections.abc import Collection
from dataclasses import dataclass

from fastapi import Request
from pypdf import PdfReader
from python_multipart.multipart import FormParserError
from starlette.datastructures import UploadFile
from starlette.formparsers import MultiPartException, MultiPartParser

from .errors import ClassifierError

# pypdf's warnings can quote the document.
logging.getLogger("pypdf").setLevel(logging.CRITICAL + 1)

IMAGES_AND_PDF = frozenset({"png", "jpg", "pdf"})
AUDIO = frozenset({"webm", "ogg", "wav", "mp3", "m4a", "aac"})
_MIME = {
    "png": "image/png",
    "jpg": "image/jpeg",
    "pdf": "application/pdf",
    "webm": "audio/webm",
    "ogg": "audio/ogg",
    "wav": "audio/wav",
    "mp3": "audio/mpeg",
    "m4a": "audio/mp4",
    "aac": "audio/aac",
}


@dataclass(frozen=True, repr=False)
class Upload:
    """One file, without the name it had on the person's phone."""

    data: bytes
    kind: str

    @property
    def mime(self) -> str:
        return _MIME[self.kind]


class _InMemory(MultiPartParser):
    # Starlette moves a part above this size to a temporary file. No request gets near it.
    spool_max_size = 1 << 30


def _kind_of(data: bytes) -> str | None:
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "png"
    if data.startswith(b"\xff\xd8\xff"):
        return "jpg"
    if data.startswith(b"%PDF-"):
        return "pdf"
    if data.startswith(b"\x1a\x45\xdf\xa3"):
        return "webm"
    if data.startswith(b"OggS"):
        return "ogg"
    if data.startswith(b"RIFF") and data[8:12] == b"WAVE":
        return "wav"
    if data[4:8] == b"ftyp":
        return "m4a"
    if len(data) > 1 and data[0] == 0xFF and data[1] & 0xF6 == 0xF0:
        return "aac"
    if data.startswith(b"ID3") or (len(data) > 1 and data[0] == 0xFF and data[1] & 0xE6 == 0xE2):
        return "mp3"
    return None


async def read_upload(
    request: Request, *, kinds: Collection[str], fields: Collection[str], max_bytes_each: int
) -> tuple[list[Upload], dict[str, str]]:
    """The files and the text fields. Refuses any part that isn't a `file` or one of [fields]."""
    if not request.headers.get("content-type", "").startswith("multipart/form-data"):
        raise ClassifierError("invalid_request")
    try:
        form = await _InMemory(request.headers, request.stream()).parse()
    except (MultiPartException, FormParserError):
        raise ClassifierError("invalid_request") from None
    files: list[Upload] = []
    texts: dict[str, str] = {}
    try:
        for name, value in form.multi_items():
            if isinstance(value, UploadFile):
                if name != "file":
                    raise ClassifierError("invalid_request")
                if (value.size or 0) > max_bytes_each:
                    raise ClassifierError("too_large")
                data = await value.read()
                kind = _kind_of(data)
                if kind not in kinds:
                    raise ClassifierError("unsupported_file")
                files.append(Upload(data, kind))
            elif name in fields and name not in texts:
                texts[name] = value
            else:
                raise ClassifierError("invalid_request")
    finally:
        await form.close()
    if not files:
        raise ClassifierError("invalid_request")
    return files, texts


def _pdf_pages(data: bytes) -> int:
    try:
        reader = PdfReader(io.BytesIO(data))
        # Many statements open without a password and only restrict editing.
        if reader.is_encrypted and not reader.decrypt(""):
            raise ClassifierError("locked_pdf")
        return len(reader.pages)
    except ClassifierError:
        raise
    except Exception:  # A broken file can fail in any way, and the message may quote it.
        raise ClassifierError("unsupported_file") from None


async def pages_in(files: list[Upload]) -> int:
    """How many pages Sarvam will charge for."""
    pages = 0
    for file in files:
        pages += await asyncio.to_thread(_pdf_pages, file.data) if file.kind == "pdf" else 1
    return pages
