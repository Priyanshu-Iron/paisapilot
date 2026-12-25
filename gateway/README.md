# PaisaPilot gateway

A small FastAPI service that keeps the Sarvam key off the phone. It has no database, stores nothing and does one job today: suggest a category for generic purpose words that a person has approved.

```bash
uv sync
uv run pytest
uv run uvicorn paisapilot_gateway.app:from_environment --factory --no-access-log
```

It starts without a key and reports `"ai": "disabled"`. To enable Sarvam, copy `.env.example` to `.env`, add your key there and run:

```bash
uv run --env-file .env python scripts/live_check.py
uv run --env-file .env uvicorn paisapilot_gateway.app:from_environment --factory --no-access-log
```

`live_check.py` sends three fictional examples and uses credits.

## What it accepts

`POST /v1/classify` with one to five words from [`purpose_hints.json`](../shared/purpose_hints.json):

```json
{"hints": ["mobile", "repair", "shop"]}
```

The reply has this shape. It is a suggestion for the person to confirm, never a decision:

```json
{"category": "shopping", "reason": "ambiguous", "needs_review": true}
```

Anything else is refused before Sarvam is called: unlisted words, amounts, names, payment addresses, extra fields and bodies over 1 KB. Errors return a code and never repeat the input. Each approval makes one provider request, with no automatic retry.

## Before putting it online

Run it on your own machine only for now. It has no caller authentication, rate limit or spending quota yet, so a public URL would let anyone use your Sarvam credits.

Sarvam's [retention docs](https://docs.sarvam.ai/api/platform/data-retention) say workspace data is kept until the owner sets a period. Set that, and the model training option, in the Sarvam dashboard.
