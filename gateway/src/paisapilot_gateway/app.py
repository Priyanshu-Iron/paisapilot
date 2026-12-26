"""HTTP surface of the gateway. Holds the Sarvam key, keeps nothing else."""

import logging
import os
from collections.abc import Sequence
from typing import Annotated, Protocol

from fastapi import Depends, FastAPI, Request, Response
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from starlette.types import ASGIApp, Message, Receive, Scope, Send

from .contract import ClassifyRequest, ClassifyResult
from .sarvam import ClassifierError, SarvamClassifier
from .strategy import StrategyRequest, StrategyResult
from .voice import SpeakRequest, Speech, TranscribeRequest, Transcript

MAX_BODY_BYTES = 1024
LOCAL_DEMO_ORIGINS = ("http://localhost:8080", "http://127.0.0.1:8080")

_HTTP_STATUS = {
    "ai_disabled": 503,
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
    return JSONResponse({"error": code}, status_code=status, headers={"cache-control": "no-store"})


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
        while more:
            message = await receive()
            if message["type"] == "http.disconnect":
                return
            body += message.get("body", b"")
            more = message.get("more_body", False)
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
    classifier: Classifier | None, allowed_origins: Sequence[str] = LOCAL_DEMO_ORIGINS
) -> FastAPI:
    app = FastAPI(title="PaisaPilot gateway", docs_url=None, redoc_url=None, openapi_url=None)
    app.add_middleware(BodyLimit)
    app.add_middleware(
        CORSMiddleware,
        allow_origins=list(allowed_origins),
        allow_methods=["POST"],
        allow_headers=["content-type"],
    )

    @app.exception_handler(RequestValidationError)
    async def invalid_request(_: Request, __: RequestValidationError) -> JSONResponse:
        # FastAPI's default handler repeats the input. Rejected input may be private.
        return _error("invalid_request", 422)

    @app.exception_handler(ClassifierError)
    async def classifier_failed(_: Request, error: ClassifierError) -> JSONResponse:
        _log.warning("assistant failed: %s", error.code)
        return _error(error.code, _HTTP_STATUS.get(error.code, 502))

    def available() -> Classifier:
        if classifier is None:
            raise ClassifierError("ai_disabled")
        return classifier

    @app.get("/healthz")
    async def health() -> dict[str, str]:
        return {"status": "ok", "ai": "disabled" if classifier is None else "configured"}

    @app.post("/v1/classify")
    async def classify(
        request: ClassifyRequest,
        response: Response,
        ready: Annotated[Classifier, Depends(available)],
    ) -> ClassifyResult:
        response.headers["cache-control"] = "no-store"
        return await ready.classify(request.hints)

    @app.post("/v1/strategy")
    async def strategy(
        request: StrategyRequest,
        response: Response,
        ready: Annotated[Classifier, Depends(available)],
    ) -> StrategyResult:
        response.headers["cache-control"] = "no-store"
        return await ready.suggest(request)

    @app.post("/v1/voice/transcribe")
    async def transcribe(
        request: TranscribeRequest,
        response: Response,
        ready: Annotated[Classifier, Depends(available)],
    ) -> Transcript:
        response.headers["cache-control"] = "no-store"
        return await ready.transcribe(request.sample)

    @app.post("/v1/voice/speak")
    async def speak(
        request: SpeakRequest,
        response: Response,
        ready: Annotated[Classifier, Depends(available)],
    ) -> Speech:
        response.headers["cache-control"] = "no-store"
        return await ready.speak(request.passage)

    return app


def from_environment() -> FastAPI:
    """Entry point for uvicorn: `uvicorn paisapilot_gateway.app:from_environment --factory`."""
    key = os.environ.get("SARVAM_API_KEY", "").strip()
    origins = os.environ.get("PAISAPILOT_ALLOWED_ORIGINS", "")
    return create_app(
        SarvamClassifier(key) if key else None,
        [o.strip() for o in origins.split(",") if o.strip()] or LOCAL_DEMO_ORIGINS,
    )
