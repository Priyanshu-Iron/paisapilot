"""The complete set of data that may cross the gateway, in either direction.

A request is a short list of words from a fixed vocabulary. Merchant names, amounts, dates,
references and free text have no field to travel in, and unknown fields are rejected.
"""

import json
from enum import StrEnum
from importlib import resources
from typing import Annotated, Self

from pydantic import AfterValidator, BaseModel, ConfigDict, Field, StrictBool, model_validator

_VOCABULARY = json.loads(
    resources.files("paisapilot_gateway").joinpath("purpose_hints.json").read_text("utf-8")
)
SENDABLE_HINTS: frozenset[str] = frozenset(_VOCABULARY["sendable"])
MAX_HINTS: int = _VOCABULARY["max_hints"]


class Category(StrEnum):
    FOOD = "food"
    TRAVEL = "travel"
    GROCERIES = "groceries"
    SHOPPING = "shopping"
    UTILITIES = "utilities"
    HEALTH = "health"
    EDUCATION = "education"
    ENTERTAINMENT = "entertainment"
    OTHER = "other"
    UNCATEGORISED = "uncategorised"


class Reason(StrEnum):
    CLEAR_PURPOSE = "clear_purpose"
    LIKELY_PURPOSE = "likely_purpose"
    AMBIGUOUS = "ambiguous"
    NOT_ENOUGH_INFORMATION = "not_enough_information"


_UNSURE = {Reason.AMBIGUOUS, Reason.NOT_ENOUGH_INFORMATION}


def _generic_word(word: str) -> str:
    if word not in SENDABLE_HINTS:
        raise ValueError("not a generic purpose hint")
    return word


def _no_repeats(words: list[str]) -> list[str]:
    if len(set(words)) != len(words):
        raise ValueError("repeated hint")
    return words


class ClassifyRequest(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True, hide_input_in_errors=True)

    hints: Annotated[
        list[Annotated[str, AfterValidator(_generic_word)]],
        Field(min_length=1, max_length=MAX_HINTS),
        AfterValidator(_no_repeats),
    ]


class ClassifyResult(BaseModel):
    """A proposal for the person to confirm. Codes only, so no model prose reaches the app."""

    model_config = ConfigDict(extra="forbid", hide_input_in_errors=True)

    category: Category
    reason: Reason
    needs_review: StrictBool

    @model_validator(mode="after")
    def _unsure_answers_need_review(self) -> Self:
        unsure = self.category is Category.UNCATEGORISED or self.reason in _UNSURE
        if unsure and not self.needs_review:
            raise ValueError("an unsure answer must ask for review")
        return self
