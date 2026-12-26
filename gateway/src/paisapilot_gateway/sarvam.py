"""Every call to Sarvam.

Sarvam 105B suggests a category or a strategy. Saaras transcribes a bundled sample recording and
Bulbul reads a prepared passage aloud.
"""

import json
from collections.abc import Awaitable
from typing import Any

import httpx
from pydantic import ValidationError
from sarvamai import AsyncSarvamAI
from sarvamai.core.api_error import ApiError
from sarvamai.core.request_options import RequestOptions

from .contract import ClassifyResult
from .strategy import PROMPTS, StrategyRequest, StrategyResult, instructions_for, read_result
from .voice import PASSAGES, SAMPLES, Speech, Transcript, read_speech, read_transcript, recording

MODEL = PROMPTS["model"]
TIMEOUT_SECONDS = 15
MAX_TOKENS = PROMPTS["classify"]["max_tokens"]

# Choosing a strategy is worth reasoning about, which takes thousands of tokens and some seconds.
STRATEGY_TIMEOUT_SECONDS = 40
STRATEGY_MAX_TOKENS = PROMPTS["strategy"]["max_tokens"]

SPEECH_TO_TEXT_MODEL = "saaras:v4"
TEXT_TO_SPEECH_MODEL = "bulbul:v4-flash"
VOICE_TIMEOUT_SECONDS = 30
# Stock voices that come with the model.
SPEAKERS = {"en-IN": "ishita_en_numbers", "hi-IN": "ishita_hi_numbers"}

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


class ClassifierError(Exception):
    """A failure the app can act on. Carries a code, never provider text or the request."""

    def __init__(self, code: str) -> None:
        super().__init__(code)
        self.code = code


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
