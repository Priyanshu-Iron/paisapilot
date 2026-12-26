"""What a person can pass on after approving it: a page to read, a recap to write down, a short
read-back, and pairs of records that may be one payment.

The instructions and schemas are fixed here, so a caller can't use the key for anything else.
"""

import json
import re
from importlib import resources
from typing import Annotated, Any, Literal, get_args

from pydantic import AfterValidator, BaseModel, ConfigDict, Field
from sarvamai.types import DictateLanguageCode

RULES = json.loads(resources.files("paisapilot_gateway").joinpath("capture.json").read_text())
LIMITS: dict[str, int] = RULES["limits"]
KINDS = frozenset({"receipt", "history", "statement"})
LANGUAGES = frozenset(get_args(get_args(DictateLanguageCode)[0]))
_VOICES: dict[str, str] = RULES["speech"]["voices"]


def voice_for(language: str) -> tuple[str, str] | None:
    """Bulbul's language code and stock voice. It and Dictate name Odia differently."""
    code = RULES["speech"]["language_codes"].get(language, language)
    return (code, _VOICES[code]) if code in _VOICES else None


def _has_voice(language: str) -> str:
    if voice_for(language) is None:
        raise ValueError("no voice")
    return language


def _speakable(text: str) -> str:
    if not text.strip() or not text.replace("\n", " ").isprintable():
        raise ValueError("not ordinary text")
    return text


def _name_only(text: str) -> str:
    if not text.isprintable() or "@" in text or re.search(r"\d{4}", text):
        raise ValueError("not a plain name")
    return text


class _Closed(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True, hide_input_in_errors=True)


class ReadAloud(_Closed):
    text: Annotated[
        str, Field(min_length=1, max_length=LIMITS["max_speech"]), AfterValidator(_speakable)
    ]
    language_code: Annotated[str, AfterValidator(_has_voice)]


class Record(_Closed):
    """One side of a pair. Has no field for a UPI ID, a reference or an account."""

    amount_inr: Annotated[str, Field(pattern=r"^\d{1,8}(\.\d{1,2})?$")]
    direction: Literal["debit", "credit"] | None
    date: Annotated[str, Field(pattern=r"^\d{4}-\d{2}-\d{2}$")]
    time: Annotated[str, Field(pattern=r"^\d{2}:\d{2}$")] | None
    payee: Annotated[str, Field(max_length=60), AfterValidator(_name_only)] | None
    source: Literal["alert", "screenshot", "statement", "voice", "manual"]


class Pair(_Closed):
    a: Record
    b: Record


class DecideRequest(_Closed):
    pairs: Annotated[list[Pair], Field(min_length=1, max_length=LIMITS["max_pairs"])]


class Extracted(BaseModel):
    result: dict[str, Any]
    annotations: dict[str, Any]
    # Pages that were read. Fewer than were sent means some failed.
    pages: int


class Dictation(BaseModel):
    text: str
    transcript: str
    degraded: str | None
    output: str | None
    language_code: str | None
    seconds: float


class Decided(BaseModel):
    same: list[float]


def _fits(found: object, schema: dict[str, Any]) -> bool:
    if found is None:
        return True
    if schema["type"] == "object":
        return isinstance(found, dict) and all(
            name in schema["properties"] and _fits(value, schema["properties"][name])
            for name, value in found.items()
        )
    if schema["type"] == "array":
        return isinstance(found, list) and all(
            row is not None and _fits(row, schema["items"]) for row in found
        )
    return isinstance(found, str | int | float)


def read_extracted(kind: str, result: object, annotations: object, pages: int) -> Extracted:
    """Raises ValueError unless the result has the shape that was asked for."""
    if not isinstance(result, dict) or not _fits(result, RULES["extract"][kind]["schema"]):
        raise ValueError("not our schema")
    return Extracted(
        result=result,
        annotations=annotations if isinstance(annotations, dict) else {},
        pages=pages,
    )
