"""The made-up screenshots and recordings that anyone may have read live, without a code.

A request names one of them. The file it stands for ships inside this package, and a list is only
read back if it is made of that recording's own words. So a stranger can't use the key for
anything else, whatever they send.
"""

import json
from importlib import resources
from typing import Annotated

from pydantic import AfterValidator, BaseModel, ConfigDict, model_validator

from .capture import ReadAloud
from .uploads import Upload

_PACKAGE = resources.files("paisapilot_gateway")
_CATALOG = json.loads(_PACKAGE.joinpath("samples", "samples.json").read_text("utf-8"))
_IMAGES = {image["code"]: image for image in _CATALOG["images"]}
_RECORDINGS = {recording["code"]: recording for recording in _CATALOG["recordings"]}

# How the app puts a list of one expense, in the two languages of the recordings.
_AROUND = {
    "hi-IN": ("1 kharcha: ", ". Sahi hai?"),
    "en-IN": ("1 expense: ", ". Is that right?"),
}
_MOST_WORDS = 8


def _one_of(codes: dict[str, dict]) -> AfterValidator:
    def check(code: str) -> str:
        if code not in codes:
            raise ValueError("not a sample")
        return code

    return AfterValidator(check)


class _Closed(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True, hide_input_in_errors=True)


class SampleImage(_Closed):
    sample: Annotated[str, _one_of(_IMAGES)]


class SampleRecording(_Closed):
    sample: Annotated[str, _one_of(_RECORDINGS)]


class SampleReadBack(SampleRecording):
    text: str
    language_code: str

    @model_validator(mode="after")
    def _only_its_own_words(self) -> "SampleReadBack":
        start, end = _AROUND.get(self.language_code, ("", ""))
        if not start or not (self.text.startswith(start) and self.text.endswith(end)):
            raise ValueError("not a list")
        said = self.text[len(start) : -len(end)].replace(",", " ").casefold().split(" ")
        words = [word for word in said if word]
        known = _RECORDINGS[self.sample]["words"]
        if not 0 < len(words) <= _MOST_WORDS or not set(words) <= set(known):
            raise ValueError("not the sample's words")
        return self

    def approved(self) -> ReadAloud:
        return ReadAloud(text=self.text, language_code=self.language_code)


def images(sample: str) -> tuple[str, list[Upload]]:
    """What kind of page the sample is, and its files."""
    found = _IMAGES[sample]
    return found["kind"], [
        Upload(_PACKAGE.joinpath("samples", name).read_bytes(), "png") for name in found["files"]
    ]


def recorded(sample: str) -> Upload:
    return Upload(_PACKAGE.joinpath("voice", _RECORDINGS[sample]["file"]).read_bytes(), "mp3")
