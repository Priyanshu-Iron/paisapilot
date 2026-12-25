import json
from importlib import resources

import pytest
from pydantic import ValidationError

from paisapilot_gateway.contract import Category, ClassifyRequest, ClassifyResult, Reason

from .conftest import SHARED


def cases(group: str) -> list:
    data = json.loads((SHARED / "golden" / "classification_contract.json").read_text())
    return [pytest.param(case["body"], id=case["name"]) for case in data[group]]


def test_packaged_vocabulary_matches_the_shared_file():
    packaged = resources.files("paisapilot_gateway").joinpath("purpose_hints.json").read_bytes()
    assert packaged == (SHARED / "purpose_hints.json").read_bytes()


def test_enums_match_the_shared_contract(contract):
    assert [c.value for c in Category] == contract["categories"]
    assert [r.value for r in Reason] == contract["reasons"]


@pytest.mark.parametrize("body", cases("valid_requests"))
def test_accepts_generic_hints(body):
    assert ClassifyRequest.model_validate(body).model_dump() == body


@pytest.mark.parametrize("body", cases("invalid_requests"))
def test_rejects_anything_beyond_generic_hints(body):
    with pytest.raises(ValidationError):
        ClassifyRequest.model_validate(body)


@pytest.mark.parametrize("body", cases("valid_results"))
def test_accepts_structured_results(body):
    assert ClassifyResult.model_validate_json(json.dumps(body)).model_dump(mode="json") == body


@pytest.mark.parametrize("body", cases("invalid_results"))
def test_rejects_results_outside_the_contract(body):
    with pytest.raises(ValidationError):
        ClassifyResult.model_validate_json(json.dumps(body))
