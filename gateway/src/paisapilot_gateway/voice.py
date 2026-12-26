"""What the voice demo may send and get back.

A request is one code. The recording or passage it stands for ships inside this package, so there
is no field that could carry someone's voice, a file or text of their own.
"""

import base64
import binascii
import json
from importlib import resources
from typing import Annotated, Literal

from pydantic import AfterValidator, BaseModel, ConfigDict

_FILES = resources.files("paisapilot_gateway").joinpath("voice")
CATALOG = json.loads(_FILES.joinpath("voice.json").read_text("utf-8"))
MAX_TRANSCRIPT: int = CATALOG["max_transcript"]

# The longest passage is about 25 seconds, which is far below this as MP3.
MAX_AUDIO_BYTES = 2_000_000


def _by_code(group: str) -> dict[str, dict[str, str]]:
    return {item["code"]: item for item in CATALOG[group]}


SAMPLES = _by_code("samples")
PASSAGES = _by_code("passages")


def _listed(allowed: dict[str, dict[str, str]]) -> AfterValidator:
    def check(code: str) -> str:
        if code not in allowed:
            raise ValueError("not a listed code")
        return code

    return AfterValidator(check)


class TranscribeRequest(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True, hide_input_in_errors=True)

    sample: Annotated[str, _listed(SAMPLES)]


class SpeakRequest(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True, hide_input_in_errors=True)

    passage: Annotated[str, _listed(PASSAGES)]


class Transcript(BaseModel):
    """What Saaras heard. The app decides whether it describes an expense."""

    transcript: str


class Speech(BaseModel):
    format: Literal["mp3"] = "mp3"
    audio: str


def recording(code: str) -> bytes:
    return _FILES.joinpath(SAMPLES[code]["recording"]).read_bytes()


def read_transcript(text: object) -> Transcript:
    """Raises ValueError unless it is one short line of ordinary text."""
    if not isinstance(text, str):
        raise ValueError("no transcript")
    line = text.strip()
    if not line or len(line) > MAX_TRANSCRIPT or not line.isprintable():
        raise ValueError("not one short line")
    return Transcript(transcript=line)


def looks_like_mp3(audio: bytes) -> bool:
    return audio[:3] == b"ID3" or (len(audio) > 1 and audio[0] == 0xFF and audio[1] & 0xE6 == 0xE2)


def read_speech(audios: object) -> Speech:
    """Raises ValueError unless it is exactly one MP3 of a sensible size."""
    if not isinstance(audios, list) or len(audios) != 1 or not isinstance(audios[0], str):
        raise ValueError("expected one recording")
    if len(audios[0]) > MAX_AUDIO_BYTES * 4 // 3 + 4:
        raise ValueError("too large")
    try:
        audio = base64.b64decode(audios[0], validate=True)
    except binascii.Error:
        raise ValueError("not base64") from None
    if not looks_like_mp3(audio):
        raise ValueError("not an MP3")
    return Speech(audio=audios[0])
