"""HTTP surface of the gateway. Holds the Sarvam key, and keeps nothing but usage counters.

A request passes these in order: an access code, a size limit, the closed contract, a free slot,
and the spending cap. Only then is Sarvam called, once.
"""

import asyncio
import logging
import os
from collections.abc import Awaitable, Callable, Sequence
from datetime import UTC, datetime
from typing import Annotated, Protocol

from fastapi import Depends, FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from starlette.datastructures import Headers, MutableHeaders
from starlette.types import ASGIApp, Message, Receive, Scope, Send

from .access import Access, Pass
from .contract import ClassifyRequest, ClassifyResult
from .quota import INDIA, Limits, Quota, store_from
from .sarvam import ClassifierError, SarvamClassifier
from .strategy import StrategyRequest, StrategyResult
from .voice import SpeakRequest, Speech, TranscribeRequest, Transcript

MAX_BODY_BYTES = 1024
BODY_SECONDS = 10
MAX_CALLS_AT_ONCE = 2
# Whole calls, a little above the timeouts in sarvam.py. Those restart with each byte received.
CALL_SECONDS = {"classify": 18, "strategy": 43, "transcribe": 33, "speak": 33}
LOCAL_DEMO_ORIGINS = ("http://localhost:8080", "http://127.0.0.1:8080")

_HTTP_STATUS = {
    "ai_disabled": 503,
    "budget_reached": 429,
    "busy": 429,
    "quota_unavailable": 503,
    "ai_unavailable": 503,
    "credits_exhausted": 503,
    "rate_limited": 429,
    "timeout": 504,
}

_log = logging.getLogger("paisapilot.gateway")


class Classifier(Protocol):
    async def classify(self, hints: list[str]) -> ClassifyResult: ...
    async def suggest(self, request: StrategyRequest) -> StrategyResult: ...
    async def transcribe(self, sample: str) -> Transcript: ...
    async def speak(self, passage: str) -> Speech: ...


def _error(code: str, status: int) -> JSONResponse:
    return JSONResponse({"error": code}, status_code=status)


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
    """Refuses everything under /v1 without a valid code, before reading any of the body."""

    def __init__(self, app: ASGIApp, access: Access, clock: Callable[[], datetime]) -> None:
        self._app = app
        self._access = access
        self._clock = clock

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] == "http" and scope["path"] != "/healthz":
            header = Headers(scope=scope).get("authorization", "")
            holder = self._access.check(header, self._clock().astimezone(INDIA).date())
            if holder is None:
                refusal = _error("unauthorised", 401)
                refusal.headers["www-authenticate"] = "Bearer"
                await refusal(scope, receive, send)
                return
            needed = "voice" if scope["path"].startswith("/v1/voice/") else "text"
            if needed not in holder.scopes:
                await _error("not_allowed", 403)(scope, receive, send)
                return
            scope.setdefault("state", {})["holder"] = holder
        await self._app(scope, receive, send)


class BodyLimit:
    """Reads at most MAX_BODY_BYTES, whatever Content-Length claims."""

    def __init__(self, app: ASGIApp) -> None:
        self._app = app

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            await self._app(scope, receive, send)
            return
        body = b""
        more = True
        try:
            async with asyncio.timeout(BODY_SECONDS):
                while more:
                    message = await receive()
                    if message["type"] == "http.disconnect":
                        return
                    body += message.get("body", b"")
                    more = message.get("more_body", False)
                    if len(body) > MAX_BODY_BYTES:
                        break
        except TimeoutError:
            await _error("too_slow", 408)(scope, receive, send)
            return
        if len(body) > MAX_BODY_BYTES:
            await _error("too_large", 413)(scope, receive, send)
            return

        delivered = False

        async def replay() -> Message:
            nonlocal delivered
            if delivered:
                return await receive()
            delivered = True
            return {"type": "http.request", "body": body, "more_body": False}

        await self._app(scope, replay, send)


def create_app(
    classifier: Classifier | None,
    allowed_origins: Sequence[str] = LOCAL_DEMO_ORIGINS,
    *,
    access: Access | None = None,
    quota: Quota | None = None,
    clock: Callable[[], datetime] = lambda: datetime.now(UTC),
) -> FastAPI:
    """Leaving out [access] refuses everyone, and leaving out [quota] refuses every billed call."""
    access = access or Access([])
    app = FastAPI(title="PaisaPilot gateway", docs_url=None, redoc_url=None, openapi_url=None)
    # The last one added runs first.
    app.add_middleware(BodyLimit)
    app.add_middleware(AccessGate, access=access, clock=clock)
    app.add_middleware(
        CORSMiddleware,
        allow_origins=list(allowed_origins),
        allow_methods=["GET", "POST"],
        allow_headers=["authorization", "content-type"],
    )
    app.add_middleware(ReplyHeaders)
    slots = asyncio.Semaphore(MAX_CALLS_AT_ONCE)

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
        operation: str, request: Request, call: Callable[[Classifier], Awaitable[T]]
    ) -> T:
        """The only way to Sarvam. Never waits in line, and pays before it calls."""
        assistant, budget = ready()
        holder: Pass = request.state.holder
        if slots.locked():
            raise ClassifierError("busy")
        async with slots:
            await budget.reserve(operation, holder.name)
            try:
                async with asyncio.timeout(CALL_SECONDS[operation]):
                    return await call(assistant)
            except TimeoutError:
                raise ClassifierError("timeout") from None

    @app.get("/healthz")
    async def health() -> dict[str, str]:
        able = classifier is not None and quota is not None and access
        return {"status": "ok", "ai": "configured" if able else "disabled"}

    @app.get("/v1/status")
    async def status(parts: Annotated[tuple[Classifier, Quota], Depends(ready)]) -> dict[str, str]:
        """Lets a person check their code. Free, and never reaches Sarvam."""
        await parts[1].check()
        return {"assistant": "ready"}

    @app.post("/v1/classify")
    async def classify(approved: ClassifyRequest, request: Request) -> ClassifyResult:
        return await billed("classify", request, lambda ai: ai.classify(approved.hints))

    @app.post("/v1/strategy")
    async def strategy(approved: StrategyRequest, request: Request) -> StrategyResult:
        return await billed("strategy", request, lambda ai: ai.suggest(approved))

    @app.post("/v1/voice/transcribe")
    async def transcribe(approved: TranscribeRequest, request: Request) -> Transcript:
        return await billed("transcribe", request, lambda ai: ai.transcribe(approved.sample))

    @app.post("/v1/voice/speak")
    async def speak(approved: SpeakRequest, request: Request) -> Speech:
        return await billed("speak", request, lambda ai: ai.speak(approved.passage))

    return app


def _paise(name: str, default: int) -> int:
    text = os.environ.get(name, "").strip()
    if not text:
        return default
    if not text.isdecimal() or not text.isascii():
        raise ValueError(f"{name} must be a whole number of paise")
    return int(text)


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
    )
    return create_app(
        SarvamClassifier(key) if key else None,
        _origins(os.environ.get("PAISAPILOT_ALLOWED_ORIGINS", "")),
        access=Access.parse(os.environ.get("PAISAPILOT_ACCESS", "")),
        quota=Quota(store, limits) if store else None,
    )
