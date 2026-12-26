"""What a strategy question and its answer may say. Codes from one shared list, nothing else.

There is no field for an amount, a shop, a date or free text, in either direction. The list is
small enough that every possible question can be written out, and a test does so.
"""

import json
from collections.abc import Iterator
from importlib import resources
from itertools import product
from typing import Annotated, Self

from pydantic import AfterValidator, BaseModel, ConfigDict, Field, model_validator

CATALOG = json.loads(
    resources.files("paisapilot_gateway").joinpath("strategies.json").read_text("utf-8")
)
# The fixed part of each request. The phone app holds the same file, for people with their own key.
PROMPTS = json.loads(
    resources.files("paisapilot_gateway").joinpath("prompts.json").read_text("utf-8")
)
MIN_STEPS: int = CATALOG["min_steps"]
MAX_STEPS: int = CATALOG["max_steps"]
SUPPORTS_FIRST = "supports_first"


def codes(group: str) -> list[str]:
    return [item["code"] for item in CATALOG[group]]


def _listed(group: str) -> AfterValidator:
    allowed = frozenset(codes(group))

    def check(code: str) -> str:
        if code not in allowed:
            raise ValueError("not a listed code")
        return code

    return AfterValidator(check)


class StrategyRequest(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True, hide_input_in_errors=True)

    situation: Annotated[str, _listed("situations")]
    obstacle: Annotated[str, _listed("obstacles")]
    priority: Annotated[str, _listed("priorities")]

    @property
    def allowed_strategies(self) -> list[str]:
        """The strategies that make sense here. Nobody waits a day before buying a coffee."""
        return next(s for s in CATALOG["situations"] if s["code"] == self.situation)["strategies"]


class Step(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True, hide_input_in_errors=True)

    strategy: Annotated[str, _listed("strategies")]
    reason: Annotated[str, _listed("reasons")]
    tradeoff: Annotated[str, _listed("tradeoffs")]


class StrategyResult(BaseModel):
    """An ordered plan to consider. Codes only, so no model prose or figure reaches the app."""

    model_config = ConfigDict(extra="forbid", strict=True, hide_input_in_errors=True)

    steps: Annotated[list[Step], Field(min_length=MIN_STEPS, max_length=MAX_STEPS)]

    @model_validator(mode="after")
    def _steps_make_a_plan(self) -> Self:
        if len({step.strategy for step in self.steps}) != len(self.steps):
            raise ValueError("repeated strategy")
        if self.steps[0].reason == SUPPORTS_FIRST:
            raise ValueError("the first step can't support itself")
        return self


def read_result(request: StrategyRequest, content: str) -> StrategyResult:
    """Raises ValueError unless every step is listed and fits the situation asked about."""
    result = StrategyResult.model_validate_json(content)
    if not {step.strategy for step in result.steps} <= set(request.allowed_strategies):
        raise ValueError("strategy doesn't fit the situation")
    return result


def every_request() -> Iterator[StrategyRequest]:
    for situation, obstacle, priority in product(
        codes("situations"), codes("obstacles"), codes("priorities")
    ):
        yield StrategyRequest(situation=situation, obstacle=obstacle, priority=priority)


def _describe(items: list[dict], text: str) -> str:
    return "\n".join(f"- {item['code']}: {item[text]}" for item in items)


_LISTED = {
    "min_steps": str(MIN_STEPS),
    "max_steps": str(MAX_STEPS),
    "situations": _describe(CATALOG["situations"], "label"),
    "obstacles": _describe(CATALOG["obstacles"], "label"),
    "priorities": _describe(CATALOG["priorities"], "label"),
    "reasons": _describe(CATALOG["reasons"], "text"),
    "tradeoffs": _describe(CATALOG["tradeoffs"], "text"),
}


def instructions_for(request: StrategyRequest) -> str:
    """Offers only the strategies that fit, so an unsuitable one isn't there to pick."""
    allowed = request.allowed_strategies
    fitting = [s for s in CATALOG["strategies"] if s["code"] in allowed]
    text = PROMPTS["strategy"]["instructions"]
    for name, value in {**_LISTED, "strategies": _describe(fitting, "title")}.items():
        text = text.replace(f"{{{name}}}", value)
    return text
