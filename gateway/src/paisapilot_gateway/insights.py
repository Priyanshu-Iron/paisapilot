"""What the Insights question and its answer may say.

The question is a rounded share and a direction for each listed category. There is no field for an
amount, a shop, a payment app, a date or free text. The answer is codes only.
"""

from typing import Annotated, Self

from pydantic import AfterValidator, BaseModel, ConfigDict, Field, model_validator

from .strategy import CATALOG, PROMPTS, describe, listed

RULES = CATALOG["insights"]
_FITTING: dict[str, list[str]] = {c["code"]: c["strategies"] for c in RULES["categories"]}


def _one_of(allowed: list[str]) -> AfterValidator:
    def check(code: str) -> str:
        if code not in allowed:
            raise ValueError("not a listed code")
        return code

    return AfterValidator(check)


class Share(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True, hide_input_in_errors=True)

    category: Annotated[str, _one_of(list(_FITTING))]
    share: Annotated[int, Field(ge=RULES["share_step"], le=100, multiple_of=RULES["share_step"])]
    trend: Annotated[str, _one_of([t["code"] for t in RULES["trends"]])]


class InsightRequest(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True, hide_input_in_errors=True)

    spending: Annotated[list[Share], Field(min_length=1, max_length=len(_FITTING))]

    @property
    def fitting(self) -> dict[str, list[str]]:
        """The categories asked about that have something to suggest, and what fits them."""
        return {s.category: _FITTING[s.category] for s in self.spending if _FITTING[s.category]}

    @model_validator(mode="after")
    def _can_be_answered(self) -> Self:
        if len({s.category for s in self.spending}) != len(self.spending):
            raise ValueError("repeated category")
        if not self.fitting:
            raise ValueError("nothing to choose from")
        return self


class InsightResult(BaseModel):
    """Where to start. Codes only, so no model prose or figure reaches the app."""

    model_config = ConfigDict(extra="forbid", strict=True, hide_input_in_errors=True)

    focus: Annotated[str, _one_of(list(_FITTING))]
    reason: Annotated[str, _one_of([r["code"] for r in RULES["reasons"]])]
    steps: Annotated[
        list[Annotated[str, listed("strategies")]],
        Field(min_length=RULES["steps"], max_length=RULES["steps"]),
    ]


def read_result(request: InsightRequest, content: str) -> InsightResult:
    """Raises ValueError unless it answers this question with steps that fit."""
    result = InsightResult.model_validate_json(content)
    if len(set(result.steps)) != len(result.steps):
        raise ValueError("repeated strategy")
    if not set(result.steps) <= set(request.fitting.get(result.focus, [])):
        raise ValueError("doesn't fit the question")
    return result


def instructions_for(request: InsightRequest) -> str:
    """Offers only what fits the question, so nothing unsuitable is there to pick."""
    offered = {code for codes in request.fitting.values() for code in codes}
    text = PROMPTS["insights"]["instructions"]
    for name, value in {
        "steps": str(RULES["steps"]),
        "trends": describe(RULES["trends"], "text"),
        "reasons": describe(RULES["reasons"], "text"),
        "strategies": describe([s for s in CATALOG["strategies"] if s["code"] in offered], "title"),
        "categories": "\n".join(f"- {c}: {', '.join(s)}" for c, s in request.fitting.items()),
    }.items():
        text = text.replace(f"{{{name}}}", value)
    return text
