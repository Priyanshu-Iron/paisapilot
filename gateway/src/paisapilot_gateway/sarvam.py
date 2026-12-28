"""Every call to Sarvam.

Sarvam 105B suggests a category or a strategy. Saaras transcribes a bundled sample recording and
Bulbul reads a passage aloud. Document AI reads a page, Dictate writes down a recap, and Prism says
how likely it is that two records are one payment.
"""

import asyncio
import json
import secrets
from collections.abc import Awaitable, Callable
from typing import Any

import httpx
from pydantic import ValidationError
from sarvamai import AsyncSarvamAI
from sarvamai.core.api_error import ApiError
from sarvamai.core.request_options import RequestOptions

from . import coach, insights
from .capture import (
    RULES,
    Decided,
    DecideRequest,
    Dictation,
    Extracted,
    ReadAloud,
    read_extracted,
    voice_for,
)
from .coach import CoachRequest, CoachResult
from .contract import ClassifyResult
from .errors import ClassifierError
from .insights import InsightRequest, InsightResult
from .strategy import PROMPTS, StrategyRequest, StrategyResult, instructions_for, read_result
from .uploads import Upload
from .voice import PASSAGES, SAMPLES, Speech, Transcript, read_speech, read_transcript, recording

MODEL = PROMPTS["model"]
TIMEOUT_SECONDS = 15
MAX_TOKENS = PROMPTS["classify"]["max_tokens"]

# Choosing a strategy is worth reasoning about, which takes thousands of tokens and some seconds.
STRATEGY_TIMEOUT_SECONDS = 40
STRATEGY_MAX_TOKENS = PROMPTS["strategy"]["max_tokens"]
INSIGHT_MAX_TOKENS = PROMPTS["insights"]["max_tokens"]
COACH_MAX_TOKENS = PROMPTS["coach"]["max_tokens"]

SPEECH_TO_TEXT_MODEL = "saaras:v4"
TEXT_TO_SPEECH_MODEL = "bulbul:v4-flash"
VOICE_TIMEOUT_SECONDS = 30
# Stock voices that come with the model.
SPEAKERS = {"en-IN": "ishita_en_numbers", "hi-IN": "ishita_hi_numbers"}

# Sending up to 20 MB takes a while. Reading usually takes seconds, and the queue adds to it.
EXTRACT_TIMEOUT_SECONDS = 40
EXTRACT_SECONDS = 90
POLL_SECONDS = 3
DECIDE_TIMEOUT_SECONDS = 15
# A longer wait than this is the person's to decide on.
LONGEST_WAIT_SECONDS = 10

_STATUS_CODES = {
    401: "ai_unavailable",
    402: "credits_exhausted",
    403: "ai_unavailable",
    429: "rate_limited",
}

_VOICE_OPTIONS: RequestOptions = {
    "max_retries": 0,
    "timeout_in_seconds": VOICE_TIMEOUT_SECONDS,
}


async def _once[T](call: Awaitable[T]) -> T:
    """Turns a failed call into a code, leaving the provider's text behind."""
    try:
        return await call
    except ApiError as error:
        raise ClassifierError(
            _STATUS_CODES.get(error.status_code or 0, "upstream_failed")
        ) from None
    except httpx.TimeoutException:
        raise ClassifierError("timeout") from None
    except httpx.HTTPError:
        raise ClassifierError("upstream_failed") from None
    except ValidationError:
        # The SDK couldn't read the reply. Its message would quote it.
        raise ClassifierError("invalid_model_output") from None
    except ValueError:
        # The reply wasn't readable text.
        raise ClassifierError("upstream_failed") from None


def _wait_named_in(error: ApiError) -> float | None:
    named = {k.lower(): v for k, v in (error.headers or {}).items()}.get("retry-after", "").strip()
    return float(named) if named.isascii() and named.isdecimal() else None


async def _patiently[T](call: Callable[[], Awaitable[T]], again_after: set[int]) -> T:
    """Makes the call, and once more if Sarvam turned it away and named a short wait.

    Never after a timeout, because the first call may have been carried out and billed.
    """
    try:
        return await call()
    except ApiError as error:
        wait = _wait_named_in(error)
        if error.status_code not in again_after or wait is None or wait > LONGEST_WAIT_SECONDS:
            raise
    await asyncio.sleep(wait)
    return await call()


class SarvamClassifier:
    def __init__(self, api_key: str, http: httpx.AsyncClient | None = None) -> None:
        self._client = AsyncSarvamAI(
            api_subscription_key=api_key,
            timeout=TIMEOUT_SECONDS,
            # A redirect would repeat the call and take the key along.
            follow_redirects=False,
            httpx_client=http,
        )

    async def classify(self, hints: list[str]) -> ClassifyResult:
        content = await self._ask(
            PROMPTS["classify"]["instructions"],
            {"hints": hints},
            effort=PROMPTS["classify"]["reasoning_effort"],
            max_tokens=MAX_TOKENS,
            timeout=TIMEOUT_SECONDS,
            response_format=PROMPTS["classify"]["response_format"],
        )
        try:
            return ClassifyResult.model_validate_json(content)
        except ValidationError:
            raise ClassifierError("invalid_model_output") from None

    async def suggest(self, request: StrategyRequest) -> StrategyResult:
        # No response_format: with one, even plain JSON, Sarvam 105B answers without reasoning.
        # read_result does the checking.
        content = await self._ask(
            instructions_for(request),
            request.model_dump(),
            effort=PROMPTS["strategy"]["reasoning_effort"],
            max_tokens=STRATEGY_MAX_TOKENS,
            timeout=STRATEGY_TIMEOUT_SECONDS,
        )
        try:
            return read_result(request, content)
        except ValueError:
            raise ClassifierError("invalid_model_output") from None

    async def insight(self, request: InsightRequest) -> InsightResult:
        """Asks where to start. As in suggest, a response format would stop it reasoning."""
        content = await self._ask(
            insights.instructions_for(request),
            request.model_dump(),
            effort=PROMPTS["insights"]["reasoning_effort"],
            max_tokens=INSIGHT_MAX_TOKENS,
            timeout=STRATEGY_TIMEOUT_SECONDS,
        )
        try:
            return insights.read_result(request, content)
        except ValueError:
            raise ClassifierError("invalid_model_output") from None

    async def coach(self, request: CoachRequest) -> CoachResult:
        """Answers one listed question about rounded facts, or says they aren't enough."""
        content = await self._ask(
            coach.instructions_for(request),
            request.model_dump(),
            effort=PROMPTS["coach"]["reasoning_effort"],
            max_tokens=COACH_MAX_TOKENS,
            timeout=STRATEGY_TIMEOUT_SECONDS,
        )
        try:
            return coach.read_result(request, content)
        except ValueError:
            raise ClassifierError("invalid_model_output") from None

    async def transcribe(self, sample: str) -> Transcript:
        """Sends the bundled recording. Hindi comes back in English, so one parser reads both."""
        response = await _once(
            self._client.speech_to_text.transcribe(
                file=(SAMPLES[sample]["recording"], recording(sample), "audio/mpeg"),
                model=SPEECH_TO_TEXT_MODEL,
                mode="translate",
                language_code=SAMPLES[sample]["language"],
                request_options=_VOICE_OPTIONS,
            )
        )
        try:
            return read_transcript(response.transcript)
        except ValueError:
            raise ClassifierError("invalid_model_output") from None

    async def speak(self, passage: str) -> Speech:
        """Has the prepared passage read in a stock voice."""
        language = PASSAGES[passage]["language"]
        response = await _once(
            self._client.text_to_speech.convert(
                text=PASSAGES[passage]["text"],
                language_code=language,
                model=TEXT_TO_SPEECH_MODEL,
                speaker=SPEAKERS[language],
                output_audio_codec="mp3",
                request_options=_VOICE_OPTIONS,
            )
        )
        try:
            return read_speech(response.audios)
        except ValueError:
            raise ClassifierError("invalid_model_output") from None

    async def extract(self, kind: str, files: list[Upload]) -> Extracted:
        """Reads up to ten pages. The files lose their names, which can hold a person's."""
        rules = RULES["extract"]
        # The same key on both attempts, so one approval can't start two jobs.
        key = secrets.token_hex(16)
        job = await _once(
            _patiently(
                lambda: self._client.doc_ai.extract(
                    idempotency_key=key,
                    file=[(f"{n}.{f.kind}", f.data, f.mime) for n, f in enumerate(files, 1)],
                    schema=json.dumps(rules[kind]["schema"], ensure_ascii=False),
                    instructions=rules[kind]["instructions"],
                    language=rules["language"],
                    mode=rules["mode"],
                    output_format=rules["output_format"],
                    request_options={
                        "max_retries": 0,
                        "timeout_in_seconds": EXTRACT_TIMEOUT_SECONDS,
                    },
                ),
                {429, 503},
            )
        )
        # Asking how the job is going is free, so these may be repeated.
        asking: RequestOptions = {"max_retries": 2, "timeout_in_seconds": TIMEOUT_SECONDS}
        try:
            async with asyncio.timeout(EXTRACT_SECONDS):
                while True:
                    now = await _once(
                        self._client.doc_ai.get_status(job.job_id, request_options=asking)
                    )
                    if now.status in ("completed", "partially_completed"):
                        break
                    if now.status in ("failed", "rejected", "cancelled"):
                        raise ClassifierError("unreadable")
                    await asyncio.sleep(POLL_SECONDS)
        except TimeoutError:
            raise ClassifierError("timeout") from None
        found = await _once(self._client.doc_ai.get_results(job.job_id, request_options=asking))
        try:
            return read_extracted(
                kind,
                getattr(found, "result", None),
                getattr(found, "annotations", None),
                now.usage.pages_succeeded or 0,
            )
        except ValueError:
            raise ClassifierError("invalid_model_output") from None

    async def dictate(self, recap: Upload, language: str) -> Dictation:
        """Writes down up to 30 seconds. Sarvam refuses anything longer."""
        rules = RULES["dictate"]
        heard = await _once(
            _patiently(
                lambda: self._client.dictate.transcribe(
                    file=(f"1.{recap.kind}", recap.data, recap.mime),
                    language_code=language,
                    mode=rules["mode"],
                    output_rules=rules["output_rules"],
                    model=rules["model"],
                    request_options=_VOICE_OPTIONS,
                ),
                {429},
            )
        )
        written = heard.output
        try:
            return Dictation(
                text=heard.text,
                transcript=heard.transcript,
                degraded=heard.degraded,
                output=written.text if written and not written.degraded else None,
                language_code=heard.language_code,
                seconds=heard.usage.audio_duration_s,
            )
        except (AttributeError, ValidationError):
            raise ClassifierError("invalid_model_output") from None

    async def read_aloud(self, approved: ReadAloud) -> Speech:
        voice = voice_for(approved.language_code)
        if voice is None:
            raise ClassifierError("invalid_request")
        response = await _once(
            _patiently(
                lambda: self._client.text_to_speech.convert(
                    text=approved.text,
                    language_code=voice[0],
                    speaker=voice[1],
                    model=RULES["speech"]["model"],
                    output_audio_codec="mp3",
                    request_options=_VOICE_OPTIONS,
                ),
                {429},
            )
        )
        try:
            return read_speech(response.audios)
        except ValueError:
            raise ClassifierError("invalid_model_output") from None

    async def decide(self, approved: DecideRequest) -> Decided:
        """Asks one question for each pair, all in one request."""
        rules = RULES["decide"]
        pairs = {f"pair_{n}": pair.model_dump() for n, pair in enumerate(approved.pairs, 1)}
        response = await _once(
            _patiently(
                lambda: self._client.decisions.create(
                    model=rules["model"],
                    state=pairs,
                    questions={
                        name: {
                            "type": "noul",
                            "instructions": rules["instructions"].replace("{n}", name),
                            "criteria": rules["criteria"],
                        }
                        for name in pairs
                    },
                    request_options={
                        "max_retries": 0,
                        "timeout_in_seconds": DECIDE_TIMEOUT_SECONDS,
                    },
                ),
                {429},
            )
        )
        same = [getattr(response.answers.get(name), "noul", None) for name in pairs]
        if not all(type(sure) in (int, float) and 0 <= sure <= 1 for sure in same):
            raise ClassifierError("invalid_model_output")
        return Decided(same=same)

    async def _ask(
        self,
        instructions: str,
        approved: dict[str, Any],
        *,
        effort: str | None,
        max_tokens: int,
        timeout: int,
        **options: Any,
    ) -> str:
        """Sends one approved message once. Returns the answer, never the model's reasoning."""
        response = await _once(
            self._client.chat.completions_v2(
                model=MODEL,
                messages=[
                    {"role": "system", "content": instructions},
                    {"role": "user", "content": json.dumps(approved)},
                ],
                reasoning_effort=effort,
                temperature=0,
                max_tokens=max_tokens,
                # One approval is one request. The SDK would otherwise retry twice.
                request_options={"max_retries": 0, "timeout_in_seconds": timeout},
                **options,
            )
        )

        choice = response.choices[0] if response.choices else None
        if choice is None or choice.finish_reason != "stop" or not choice.message.content:
            raise ClassifierError("invalid_model_output")
        return choice.message.content
