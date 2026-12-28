"""HTTP surface of the gateway. Holds the Sarvam key, and keeps nothing but usage counters.

A request passes these in order: an access code, a size limit, the closed contract, a free slot,
and the spending cap. Only then is Sarvam called, once.
"""

import asyncio
import logging
import os
from collections import deque
from collections.abc import Awaitable, Callable, Sequence
from datetime import UTC, datetime
from typing import Annotated, Protocol

from fastapi import Depends, FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from pydantic import BaseModel, ConfigDict
from starlette.datastructures import Headers, MutableHeaders
from starlette.types import ASGIApp, Message, Receive, Scope, Send

from .access import Access, Pass, new_trial, trial_in
from .capture import (
    KINDS,
    LANGUAGES,
    LIMITS,
    RULES,
    Decided,
    DecideRequest,
    Dictation,
    Extracted,
    ReadAloud,
)
from .coach import CoachRequest, CoachResult
from .contract import ClassifyRequest, ClassifyResult
from .errors import ClassifierError
from .insights import InsightRequest, InsightResult
from .ip_limit import IpLimit
from .quota import INDIA, TRIAL_CALLS, Limits, Quota, store_from
from .samples import SampleImage, SampleReadBack, SampleRecording, images, recorded
from .sarvam import SarvamClassifier
from .strategy import StrategyRequest, StrategyResult
from .uploads import AUDIO, IMAGES_AND_PDF, Upload, pages_in, read_upload
from .voice import SpeakRequest, Speech, TranscribeRequest, Transcript

MAX_BODY_BYTES = 1024
BODY_SECONDS = 10
# Bytes and seconds for the routes that need more. The extra 64 KB is for the multipart wrapping.
BODY_LIMITS = {
    "/v1/extract": (LIMITS["max_upload_bytes"] + 65_536, 60),
    "/v1/dictate": (LIMITS["max_audio_bytes"] + 65_536, 20),
    "/v1/tts": (8_192, BODY_SECONDS),
    "/v1/decide": (16_384, BODY_SECONDS),
}
# Each can hold 20 MB or more, and the free host has 512 MB.
MAX_LARGE_BODIES = 3
MAX_CALLS_AT_ONCE = 2
CAPTURE_PATHS = frozenset(BODY_LIMITS)
OPEN_PATHS = frozenset({"/healthz", "/health"})
# Open to everyone too, but only while the owner says so and only for the packaged samples.
SAMPLE_PATHS = frozenset({"/v1/samples/extract", "/v1/samples/dictate", "/v1/samples/tts"})
# Whole calls, a little above the timeouts in sarvam.py. Those restart with each byte received.
CALL_SECONDS = {
    "classify": 18,
    "strategy": 43,
    "insights": 43,
    "coach": 43,
    "transcribe": 33,
    "speak": 33,
    "extract": 180,
    "dictate": 73,
    "tts": 73,
    "decide": 43,
}
LOCAL_DEMO_ORIGINS = ("http://localhost:8080", "http://127.0.0.1:8080")

_HTTP_STATUS = {
    "ai_disabled": 503,
    "budget_reached": 429,
    "busy": 429,
    "invalid_request": 422,
    "locked_pdf": 422,
    "too_large": 413,
    "too_many_pages": 422,
    "unsupported_file": 415,
    "quota_unavailable": 503,
    "ai_unavailable": 503,
    "credits_exhausted": 503,
    "rate_limited": 429,
    "samples_used": 429,
    "timeout": 504,
    "trial_used": 403,
    "trial_ended": 403,
    "trials_gone": 403,
}
TRIAL_PATH = "/v1/trial"
# Sent with every reply to a trial, so the app never has to count for itself.
TRIAL_LEFT = "x-trial-left"

_log = logging.getLogger("paisapilot.gateway")


class Classifier(Protocol):
    async def classify(self, hints: list[str]) -> ClassifyResult: ...
    async def suggest(self, request: StrategyRequest) -> StrategyResult: ...
    async def insight(self, request: InsightRequest) -> InsightResult: ...
    async def coach(self, request: CoachRequest) -> CoachResult: ...
    async def transcribe(self, sample: str) -> Transcript: ...
    async def speak(self, passage: str) -> Speech: ...
    async def extract(self, kind: str, files: list[Upload]) -> Extracted: ...
    async def dictate(self, recap: Upload, language: str) -> Dictation: ...
    async def read_aloud(self, approved: ReadAloud) -> Speech: ...
    async def decide(self, approved: DecideRequest) -> Decided: ...


class TrialRequest(BaseModel):
    """Empty. There is nowhere to say who is asking or from which phone."""

    model_config = ConfigDict(extra="forbid", hide_input_in_errors=True)


class Trial(BaseModel):
    token: str
    left: int
    expires: str


def _error(code: str, status: int) -> JSONResponse:
    body = {"error": code}
    if code == "budget_reached":
        body["message"] = "Trial budget used. Add your own key."
    return JSONResponse(body, status_code=status)


def _address_of(request: Request) -> str:
    """Render's edge sets the header itself, so a caller can't choose it there."""
    direct = request.client.host if request.client else "unknown"
    return request.headers.get("cf-connecting-ip", direct)


_REPLY_HEADERS = {
    "cache-control": "no-store",
    "content-security-policy": "default-src 'none'; frame-ancestors 'none'",
    "referrer-policy": "no-referrer",
    "strict-transport-security": "max-age=31536000",
    "x-content-type-options": "nosniff",
}


class ReplyHeaders:
    """Adds the same protective headers to every reply, refusals included."""

    def __init__(self, app: ASGIApp) -> None:
        self._app = app

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        async def with_headers(message: Message) -> None:
            if message["type"] == "http.response.start":
                MutableHeaders(scope=message).update(_REPLY_HEADERS)
            await send(message)

        await self._app(scope, receive, with_headers)


class AccessGate:
    """Refuses everything under /v1 without a valid code, before reading any of the body.

    The exceptions are asking for a free trial, only while [trials] is set, and naming one of the
    made-up samples, only while [samples] is true.
    """

    def __init__(
        self,
        app: ASGIApp,
        access: Access,
        clock: Callable[[], datetime],
        trials: Quota | None,
        samples: bool,
    ) -> None:
        self._app = app
        self._access = access
        self._clock = clock
        self._trials = trials
        self._samples = samples

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":  # Such as the server starting up, which has no path.
            await self._app(scope, receive, send)
            return
        asking = self._trials and (scope["method"], scope["path"]) == ("POST", TRIAL_PATH)
        if self._samples and scope["method"] == "POST" and scope["path"] in SAMPLE_PATHS:
            scope.setdefault("state", {})["holder"] = Pass.for_samples()
        elif scope["path"] not in OPEN_PATHS and not asking:
            header = Headers(scope=scope).get("authorization", "")
            today = self._clock().astimezone(INDIA).date()
            holder = self._access.check(header, today)
            state = scope.setdefault("state", {})
            if self._trials and (digest := trial_in(header)):
                try:
                    found = await self._trials.trial(digest)
                except ClassifierError as error:
                    await _error(error.code, _HTTP_STATUS[error.code])(scope, receive, send)
                    return
                if found:
                    state["trial_left"], expires = found
                    if today > expires:
                        await _error("trial_ended", 403)(scope, receive, send)
                        return
                    holder = Pass.for_trial(digest, expires)
                    send = self._with_count(state, send)
            if holder is None:
                refusal = _error("unauthorised", 401)
                refusal.headers["www-authenticate"] = "Bearer"
                await refusal(scope, receive, send)
                return
            needed = "text"
            if scope["path"].startswith("/v1/voice/"):
                needed = "voice"
            elif scope["path"] in CAPTURE_PATHS:
                needed = "capture"
            if needed not in holder.scopes:
                await _error("not_allowed", 403)(scope, receive, send)
                return
            state["holder"] = holder
        await self._app(scope, receive, send)

    @staticmethod
    def _with_count(state: dict, send: Send) -> Send:
        async def counted(message: Message) -> None:
            if message["type"] == "http.response.start":
                MutableHeaders(scope=message)[TRIAL_LEFT] = str(state["trial_left"])
            await send(message)

        return counted


class BodyLimit:
    """Reads at most what the route allows, whatever Content-Length claims."""

    def __init__(self, app: ASGIApp) -> None:
        self._app = app
        self._large = 0

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            await self._app(scope, receive, send)
            return
        if scope["path"] != "/v1/extract":
            await self._limited(scope, receive, send)
        elif self._large >= MAX_LARGE_BODIES:
            await _error("busy", 429)(scope, receive, send)
        else:
            self._large += 1
            try:
                await self._limited(scope, receive, send)
            finally:
                self._large -= 1

    async def _limited(self, scope: Scope, receive: Receive, send: Send) -> None:
        most, seconds = BODY_LIMITS.get(scope["path"], (MAX_BODY_BYTES, BODY_SECONDS))
        parts: deque[bytes] = deque()
        size = 0
        more = True
        try:
            async with asyncio.timeout(seconds):
                while more:
                    message = await receive()
                    if message["type"] == "http.disconnect":
                        return
                    part = message.get("body", b"")
                    more = message.get("more_body", False)
                    size += len(part)
                    if size > most:
                        break
                    parts.append(part)
        except TimeoutError:
            await _error("too_slow", 408)(scope, receive, send)
            return
        if size > most:
            await _error("too_large", 413)(scope, receive, send)
            return

        async def replay() -> Message:
            # Hands each part over and forgets it, so an upload isn't held twice.
            if not parts:
                return await receive()
            part = parts.popleft()
            return {"type": "http.request", "body": part, "more_body": bool(parts)}

        await self._app(scope, replay, send)


def create_app(
    classifier: Classifier | None,
    allowed_origins: Sequence[str] = LOCAL_DEMO_ORIGINS,
    *,
    access: Access | None = None,
    quota: Quota | None = None,
    clock: Callable[[], datetime] = lambda: datetime.now(UTC),
) -> FastAPI:
    """Leaving out [access] refuses everyone, and leaving out [quota] refuses every billed call.

    Free trials are on only if the quota's limits allow any, and so are the open samples.
    """
    access = access or Access([])
    trials = quota if quota and quota.limits.trials else None
    samples = bool(quota and quota.limits.sample_total_paise)
    app = FastAPI(title="PaisaPilot gateway", docs_url=None, redoc_url=None, openapi_url=None)
    # The last one added runs first.
    app.add_middleware(BodyLimit)
    app.add_middleware(AccessGate, access=access, clock=clock, trials=trials, samples=samples)
    app.add_middleware(
        CORSMiddleware,
        allow_origins=list(allowed_origins),
        allow_methods=["GET", "POST"],
        allow_headers=["authorization", "content-type"],
        expose_headers=[TRIAL_LEFT],
    )
    app.add_middleware(ReplyHeaders)
    slots = asyncio.Semaphore(MAX_CALLS_AT_ONCE)
    # Reading pages can take over a minute, so it has its own.
    page_slots = asyncio.Semaphore(MAX_CALLS_AT_ONCE)
    addresses = IpLimit(clock=clock)
    starting = asyncio.Semaphore(1)

    @app.exception_handler(RequestValidationError)
    async def invalid_request(_: Request, __: RequestValidationError) -> JSONResponse:
        # FastAPI's default handler repeats the input. Rejected input may be private.
        return _error("invalid_request", 422)

    @app.exception_handler(ClassifierError)
    async def classifier_failed(_: Request, error: ClassifierError) -> JSONResponse:
        _log.warning("assistant failed: %s", error.code)
        return _error(error.code, _HTTP_STATUS.get(error.code, 502))

    def ready() -> tuple[Classifier, Quota]:
        if classifier is None:
            raise ClassifierError("ai_disabled")
        if quota is None:
            raise ClassifierError("quota_unavailable")
        return classifier, quota

    async def billed[T](
        operation: str,
        request: Request,
        call: Callable[[Classifier], Awaitable[T]],
        pages: int = 1,
    ) -> T:
        """The only way to Sarvam. Never waits in line, and pays before it calls."""
        assistant, budget = ready()
        holder: Pass = request.state.holder
        free = page_slots if operation == "extract" else slots
        if free.locked():
            raise ClassifierError("busy")
        async with free:
            if not addresses.allow(operation, _address_of(request)):
                raise ClassifierError("rate_limited")
            left = await budget.reserve(
                operation,
                holder.name,
                holder.digest if holder.is_trial else None,
                pages,
                samples=holder.is_open,
            )
            if left is not None:
                request.state.trial_left = left
            try:
                async with asyncio.timeout(CALL_SECONDS[operation]):
                    return await call(assistant)
            except TimeoutError:
                raise ClassifierError("timeout") from None

    @app.get("/health")
    @app.get("/healthz")
    async def health() -> dict[str, str]:
        able = classifier is not None and quota is not None and (access or trials or samples)
        said = {"status": "ok", "ai": "configured" if able else "disabled"}
        # Whether they are open, not whether today's part of the budget is left.
        return said | ({"samples": "open"} if able and samples else {})

    @app.get("/v1/status")
    async def status(parts: Annotated[tuple[Classifier, Quota], Depends(ready)]) -> dict[str, str]:
        """Lets a person check their code. Free, and never reaches Sarvam."""
        await parts[1].check()
        return {"assistant": "ready"}

    if trials:

        @app.post(TRIAL_PATH)
        async def start_trial(_: TrialRequest) -> Trial:
            """Gives out one free trial. Free, and never reaches Sarvam."""
            ready()
            if starting.locked():
                raise ClassifierError("busy")
            async with starting:
                token, digest = new_trial()
                expires = await trials.issue_trial(digest)
            return Trial(token=token, left=TRIAL_CALLS, expires=expires.isoformat())

    @app.post("/v1/classify")
    async def classify(approved: ClassifyRequest, request: Request) -> ClassifyResult:
        return await billed("classify", request, lambda ai: ai.classify(approved.hints))

    @app.post("/v1/strategy")
    async def strategy(approved: StrategyRequest, request: Request) -> StrategyResult:
        return await billed("strategy", request, lambda ai: ai.suggest(approved))

    @app.post("/v1/insights")
    async def insights(approved: InsightRequest, request: Request) -> InsightResult:
        return await billed("insights", request, lambda ai: ai.insight(approved))

    @app.post("/v1/coach")
    async def coach(approved: CoachRequest, request: Request) -> CoachResult:
        return await billed("coach", request, lambda ai: ai.coach(approved))

    @app.post("/v1/voice/transcribe")
    async def transcribe(approved: TranscribeRequest, request: Request) -> Transcript:
        return await billed("transcribe", request, lambda ai: ai.transcribe(approved.sample))

    @app.post("/v1/voice/speak")
    async def speak(approved: SpeakRequest, request: Request) -> Speech:
        return await billed("speak", request, lambda ai: ai.speak(approved.passage))

    @app.post("/v1/extract")
    async def extract(request: Request) -> Extracted:
        files, fields = await read_upload(
            request,
            kinds=IMAGES_AND_PDF,
            fields={"kind"},
            max_bytes_each=LIMITS["max_file_bytes"],
        )
        kind = fields.get("kind")
        if kind not in KINDS:
            raise ClassifierError("invalid_request")
        if len(files) > LIMITS["max_pages"]:
            raise ClassifierError("too_many_pages")
        pages = await pages_in(files)
        if not 0 < pages <= LIMITS["max_pages"]:
            raise ClassifierError("too_many_pages" if pages else "unsupported_file")
        return await billed("extract", request, lambda ai: ai.extract(kind, files), pages)

    @app.post("/v1/dictate")
    async def dictate(request: Request) -> Dictation:
        files, fields = await read_upload(
            request,
            kinds=AUDIO,
            fields={"language_code"},
            max_bytes_each=LIMITS["max_audio_bytes"],
        )
        language = fields.get("language_code", RULES["dictate"]["language_code"])
        if len(files) != 1 or language not in LANGUAGES:
            raise ClassifierError("invalid_request")
        return await billed("dictate", request, lambda ai: ai.dictate(files[0], language))

    @app.post("/v1/tts")
    async def read_aloud(approved: ReadAloud, request: Request) -> Speech:
        return await billed("tts", request, lambda ai: ai.read_aloud(approved))

    @app.post("/v1/decide")
    async def decide(approved: DecideRequest, request: Request) -> Decided:
        return await billed("decide", request, lambda ai: ai.decide(approved))

    if samples:

        @app.post("/v1/samples/extract")
        async def extract_sample(named: SampleImage, request: Request) -> Extracted:
            kind, files = images(named.sample)
            return await billed("extract", request, lambda ai: ai.extract(kind, files), len(files))

        @app.post("/v1/samples/dictate")
        async def dictate_sample(named: SampleRecording, request: Request) -> Dictation:
            language = RULES["dictate"]["language_code"]
            clip = recorded(named.sample)
            return await billed("dictate", request, lambda ai: ai.dictate(clip, language))

        @app.post("/v1/samples/tts")
        async def read_sample_back(named: SampleReadBack, request: Request) -> Speech:
            return await billed("tts", request, lambda ai: ai.read_aloud(named.approved()))

    return app


def _paise(name: str, default: int) -> int:
    text = os.environ.get(name, "").strip()
    if not text:
        return default
    if not text.isdecimal() or not text.isascii():
        raise ValueError(f"{name} must be a whole number of paise")
    return int(text)


def _trials() -> int:
    """How many free trials to allow. Zero unless PAISAPILOT_TRIAL says on, in that word."""
    offered = _switch("PAISAPILOT_TRIAL")
    text = os.environ.get("PAISAPILOT_TRIALS", "").strip() or "10"
    if not text.isdecimal() or not text.isascii() or not int(text):
        raise ValueError("PAISAPILOT_TRIALS must be a whole number above 0")
    return int(text) if offered else 0


def _switch(name: str) -> bool:
    """False unless the setting says on, in that word."""
    said = os.environ.get(name, "").strip()
    if said not in ("", "off", "on"):
        raise ValueError(f"{name} must be on or off")
    return said == "on"


def _origins(text: str) -> Sequence[str]:
    if text.strip() == "none":
        return ()
    return [o.strip() for o in text.split(",") if o.strip()] or LOCAL_DEMO_ORIGINS


def from_environment() -> FastAPI:
    """Entry point for uvicorn: `uvicorn paisapilot_gateway.app:from_environment --factory`.

    A missing setting turns billed calls off. One that can't be read stops the gateway.
    """
    key = os.environ.get("SARVAM_API_KEY", "").strip()
    if not (key.isascii() and key.isprintable()):
        raise ValueError("SARVAM_API_KEY has a character that a key can't have")
    store = store_from(os.environ.get("PAISAPILOT_QUOTA", "").strip())
    limits = Limits.checked(
        _paise("PAISAPILOT_TOTAL_PAISE", Limits.total_paise),
        _paise("PAISAPILOT_DAILY_PAISE", Limits.daily_paise),
        _trials(),
        _switch("PAISAPILOT_SAMPLES"),
    )
    return create_app(
        SarvamClassifier(key) if key else None,
        _origins(os.environ.get("PAISAPILOT_ALLOWED_ORIGINS", "")),
        access=Access.parse(os.environ.get("PAISAPILOT_ACCESS", "")),
        quota=Quota(store, limits) if store else None,
    )
