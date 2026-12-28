"""What Ask your money may send, and what may come back.

The question is one listed code with rounded facts. Categories that can't be changed, and any the
person wants left alone, arrive only as one share without a name. There is no field for an amount,
a shop, a payment app, a date or free text. An answer is codes, and has to be true of what was sent.
"""

from collections.abc import Iterable
from typing import Annotated, Self

from pydantic import AfterValidator, BaseModel, ConfigDict, Field, model_validator

from .insights import RULES as INSIGHTS
from .strategy import CATALOG, PROMPTS, describe, listed

RULES = CATALOG["coach"]
REFUSAL: str = RULES["refusal"]
STRATEGIES: dict[str, list[str]] = {
    c["code"]: c["strategies"] for c in INSIGHTS["categories"] if c["strategies"]
}
_FINDINGS: dict[str, dict[str, str]] = {f["code"]: f["needs"] for f in RULES["findings"]}
_QUESTIONS: dict[str, dict] = {q["code"]: q for q in RULES["questions"]}


def _one_of(allowed: Iterable[str]) -> AfterValidator:
    known = frozenset(allowed)

    def check(code: str) -> str:
        if code not in known:
            raise ValueError("not a listed code")
        return code

    return AfterValidator(check)


_PART = _one_of(p["code"] for p in RULES["parts"])
_STEP: int = RULES["share_step"]


class _Closed(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True, hide_input_in_errors=True)


class Spending(_Closed):
    category: Annotated[str, _one_of(STRATEGIES)]
    share: Annotated[int, Field(ge=_STEP, le=100, multiple_of=_STEP)]
    trend: Annotated[str, _one_of(t["code"] for t in INSIGHTS["trends"])]
    repeats: Annotated[str, _PART]
    one_off: Annotated[str, _PART]


class Fact(_Closed):
    fact: Annotated[str, _one_of(f["code"] for f in RULES["facts"])]
    # Only a goal can be at zero. The rest are left out instead.
    share: Annotated[int, Field(ge=0, le=100, multiple_of=_STEP)]

    @model_validator(mode="after")
    def _says_something(self) -> Self:
        if self.share == 0 and self.fact != "goal":
            raise ValueError("nothing to say")
        return self


class CoachRequest(_Closed):
    question: Annotated[str, _one_of(_QUESTIONS)]
    spending: Annotated[list[Spending], Field(min_length=1, max_length=len(STRATEGIES))]
    facts: Annotated[list[Fact], Field(max_length=len(RULES["facts"]))]

    @property
    def choices(self) -> dict[str, list[str]]:
        """The categories that can be picked, and the findings that are true of each."""
        largest = max(s.share for s in self.spending)
        found = {}
        for s in self.spending:
            true = [
                code
                for code in _QUESTIONS[self.question]["findings"]
                if (code != "largest" or s.share == largest)
                and all(getattr(s, name) == value for name, value in _FINDINGS[code].items())
            ]
            if true:
                found[s.category] = true
        return found

    @property
    def sent(self) -> set[str]:
        return {s.category for s in self.spending} | {f.fact for f in self.facts}

    @model_validator(mode="after")
    def _can_be_answered(self) -> Self:
        if len(self.sent) != len(self.spending) + len(self.facts):
            raise ValueError("said twice")
        goal = next((f.share for f in self.facts if f.fact == "goal"), None)
        if self.question == "goal" and (goal is None or goal == 100):
            raise ValueError("no goal to help")
        if not self.choices:
            raise ValueError("nothing to choose from")
        return self


class CoachResult(_Closed):
    """Codes only, so no model prose or figure reaches the app."""

    focus: str | None
    finding: Annotated[str, _one_of(_FINDINGS)]
    evidence: Annotated[list[str], Field(max_length=RULES["max_evidence"])]
    steps: Annotated[list[Annotated[str, listed("strategies")]], Field(max_length=RULES["steps"])]


def read_result(request: CoachRequest, content: str) -> CoachResult:
    """Raises ValueError unless it is true of the question and rests on what was sent."""
    result = CoachResult.model_validate_json(content)
    if (
        len(set(result.evidence)) != len(result.evidence)
        or not set(result.evidence) <= request.sent
    ):
        raise ValueError("evidence that wasn't sent")
    if result.finding == REFUSAL:
        if result.focus is not None or result.steps:
            raise ValueError("a refusal that suggests something")
        return result
    if result.finding not in request.choices.get(result.focus or "", []):
        raise ValueError("a finding that isn't true")
    if result.focus not in result.evidence:
        raise ValueError("the choice isn't in the evidence")
    if len(set(result.steps)) != RULES["steps"]:
        raise ValueError("not enough different strategies")
    if not set(result.steps) <= set(STRATEGIES[result.focus]):
        raise ValueError("a strategy that doesn't fit")
    return result


def instructions_for(request: CoachRequest) -> str:
    """Offers only what fits the question and is true, so nothing else is there to pick."""
    choices = request.choices
    offered = {code for category in choices for code in STRATEGIES[category]}
    text = PROMPTS["coach"]["instructions"]
    for name, value in {
        "question": _QUESTIONS[request.question]["text"],
        "trends": describe(INSIGHTS["trends"], "text"),
        "parts": describe(RULES["parts"], "text"),
        "facts": describe(RULES["facts"], "text"),
        "refusal": REFUSAL,
        "steps": str(RULES["steps"]),
        "max_evidence": str(RULES["max_evidence"]),
        "findings": describe(RULES["findings"], "text"),
        "strategies": describe([s for s in CATALOG["strategies"] if s["code"] in offered], "title"),
        "choices": "\n".join(
            f"- {category}: findings {', '.join(findings)}; "
            f"strategies {', '.join(STRATEGIES[category])}"
            for category, findings in choices.items()
        ),
    }.items():
        text = text.replace(f"{{{name}}}", value)
    return text
