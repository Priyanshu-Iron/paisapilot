# PaisaPilot gateway

A small FastAPI service that keeps the Sarvam key off the phone. It has no database, stores nothing and does four jobs: suggest a category for generic purpose words, suggest a strategy for a generic situation, transcribe a bundled sample recording and read a prepared passage aloud. A person approves each request.

```bash
uv sync
uv run pytest
uv run uvicorn paisapilot_gateway.app:from_environment --factory --no-access-log
```

It starts without a key and reports `"ai": "disabled"`. To enable Sarvam, copy `.env.example` to `.env`, add your key there and run:

```bash
uv run --env-file .env python scripts/live_check.py
uv run --env-file .env python scripts/live_strategy_check.py
uv run --env-file .env python scripts/live_voice_check.py
uv run --env-file .env uvicorn paisapilot_gateway.app:from_environment --factory --no-access-log
```

`live_check.py` sends three fictional examples, `live_strategy_check.py` sends four and `live_voice_check.py` sends five. All use credits. Strategy answers cost more, because the model reasons for a few thousand tokens first.

## What it accepts

`POST /v1/classify` with one to five words from [`purpose_hints.json`](../shared/purpose_hints.json):

```json
{"hints": ["mobile", "repair", "shop"]}
```

The reply has this shape. It is a suggestion for the person to confirm, never a decision:

```json
{"category": "shopping", "reason": "ambiguous", "needs_review": true}
```

`POST /v1/strategy` with one code from each list in [`strategies.json`](../shared/strategies.json):

```json
{"situation": "cafe_visits", "obstacle": "habit", "priority": "keep_enjoying"}
```

The reply has two or three steps, best first:

```json
{"steps": [{"strategy": "fixed_days", "reason": "handles_obstacle", "tradeoff": "less_flexible"}, {"strategy": "set_cap", "reason": "fits_priority", "tradeoff": "less_choice"}]}
```

This request sets no `response_format`, because Sarvam 105B then answers without reasoning. The gateway checks the answer itself and drops the reasoning text.

`POST /v1/voice/transcribe` with one sample code from [`voice.json`](../shared/voice/voice.json) returns what Saaras v4 heard, in English:

```json
{"sample": "metro_hindi"}
```

```json
{"transcript": "I paid ₹60 in Gulmohar Metro."}
```

`POST /v1/voice/speak` with one passage code returns a reading by Bulbul v4 Flash, as base64:

```json
{"passage": "estimate_hindi"}
```

```json
{"format": "mp3", "audio": "//PAxABV..."}
```

The recordings and text ship inside the gateway, so neither route can take audio, a file or text. `scripts/make_voice_recordings.py` made the recordings from the text in `voice.json`. To change one, delete its MP3 in `shared/voice`, run the script and then `tool/sync_shared.sh`.

Anything else is refused before Sarvam is called: unlisted words or codes, amounts, names, payment addresses, uploads, extra fields and bodies over 1 KB. Errors return a code and never repeat the input. Each approval makes one provider request, with no automatic retry.

## Before putting it online

Run it on your own machine only for now. It has no caller authentication, rate limit or spending quota yet, so a public URL would let anyone use your Sarvam credits.

Sarvam's [retention docs](https://docs.sarvam.ai/api/platform/data-retention) say workspace data is kept until the owner sets a period. Set that, and the model training option, in the Sarvam dashboard.
