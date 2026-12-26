# PaisaPilot gateway

A small FastAPI service that keeps the Sarvam key off the phone. It does four jobs: suggest a category for generic purpose words, suggest a strategy for a generic situation, transcribe a bundled sample recording and read a prepared passage aloud. A person approves each request, and each caller needs an access code.

It stores usage counters and nothing else. **It isn't hosted anywhere yet.**

```bash
uv sync
uv run pytest
```

## Run it on your own computer

1. Copy `.env.example` to `.env`, which Git ignores, and add your Sarvam key.
2. Make an access code. Put the line it prints in `PAISAPILOT_ACCESS`, and keep the code for the app.

   ```bash
   uv run python -m paisapilot_gateway.admin new-code laptop --days 7 --voice
   ```

3. Set `PAISAPILOT_QUOTA` to a file outside the repository, such as `sqlite:/Users/you/paisapilot-quota.db`, and prepare it once:

   ```bash
   uv run --env-file .env python -m paisapilot_gateway.admin prepare-budget
   ```

4. Start it:

   ```bash
   uv run --env-file .env uvicorn paisapilot_gateway.app:from_environment --factory --no-access-log
   ```

If the key, codes or budget are missing, it starts, reports `"ai": "disabled"` and refuses every billed call. If a setting can't be read, it doesn't start.

These scripts call Sarvam directly with fictional examples. They skip the gateway's budget, so they only run where the key is. The last one is different: it runs the gateway as its own process with a small budget, and tries to get past the limits:

```bash
uv run --env-file .env python scripts/live_check.py
uv run --env-file .env python scripts/live_strategy_check.py
uv run --env-file .env python scripts/live_voice_check.py
uv run --env-file .env python scripts/live_gateway_check.py
```

`live_check.py` sends three fictional examples, `live_strategy_check.py` four, `live_voice_check.py` five and `live_gateway_check.py` at most four. All use credits. Strategy answers cost more, because the model reasons for a few thousand tokens first.

## What it accepts

Everything except `/healthz` needs `Authorization: Bearer <access code>`, which is checked before the body is read. `GET /v1/status` answers `{"assistant": "ready"}` if the code works and there is budget left. It costs nothing and doesn't contact Sarvam.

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

## Limits

| Control | How it works |
| --- | --- |
| Access codes | One per person or device, about 138 random bits. The settings hold only a SHA-256 of each. Codes last up to 90 days and cover `text`, or `text` and `voice` |
| Total budget | ₹20 by default, and never more than ₹100. It doesn't reset. Reserved before each call, and not returned if the call fails |
| Daily budget | ₹5 by default. Resets at midnight in India |
| Reserved per call | Category ₹0.05, strategy ₹1, transcription ₹0.25, reading ₹1.50. A test keeps each above the listed price of the longest possible call, including GST, as checked on 26 December 2026 |
| Rate | 6 calls a minute and 40 a day for each code |
| At once | 2 calls. More are refused rather than queued |
| Time | 18 seconds for a category, 43 for a strategy and 33 for voice |
| Models and length | Fixed in the code. A caller can't change them |

**The store has to be prepared by hand.** The counters live in SQLite or Postgres, so they survive a restart. The gateway never creates them. If the store is missing, wiped, expired or unreachable, it answers `quota_unavailable` and makes no billed call. Several gateways can share a Postgres store without passing the cap.

**What the store holds.** Paise reserved in total and today, and how often each code was used today and in each minute of today. Each code appears under the label you gave it, so use `phone` and not a person's name. The first call of a new day deletes the older counters. No request, answer, address or access code is stored or logged.

**What it can't do.** Reserved amounts are upper estimates, not Sarvam's bill. Sarvam calls 105B's current price introductory, through the end of 2026, so check `COST_PAISE` in `quota.py` against the [price list](https://docs.sarvam.ai/api/pricing) in January. We found no spending cap per key on that page, so keep the prepaid balance small. Anyone who has a code can use it until it expires or you remove it, within the same budget.

To turn everything off, remove `SARVAM_API_KEY`. To end one code, remove its entry from `PAISAPILOT_ACCESS`. Both need a restart.

## Putting it online

[`render.yaml`](render.yaml) describes a free Render web service with a free Postgres database for the counters. It has been checked against Render's schema but **never deployed**. Only the owner can do these steps, because they need a Render account:

1. In Render, make a Blueprint from this repository and give `gateway/render.yaml` as its path. Don't add a payment card. Render then suspends a service that passes the free limits, instead of charging.
2. Leave `SARVAM_API_KEY` empty for now. Run `new-code phone --days 14` on your own computer and paste the printed entry into `PAISAPILOT_ACCESS`.
3. Allow your own IP address in the database's settings. Copy its external address and prepare the budget. Then remove your IP address again.

   ```bash
   read -rs PAISAPILOT_QUOTA && export PAISAPILOT_QUOTA   # paste it, ending in ?sslmode=require
   uv run python -m paisapilot_gateway.admin prepare-budget
   ```

4. Check that a request without a code gets 401, and that one with your code gets `ai_disabled`.
5. Add the Sarvam key in Render's dashboard. Make one approved call, restart the service and run `show-budget`. **The total must still include that call.** If it doesn't, remove the key.

What free hosting means here:

- **The database expires 30 days after it's made.** The gateway then refuses billed calls until you prepare a new one, which starts a new total.
- **The first request can take about a minute,** because the service sleeps after 15 minutes without traffic. **Check connection** in the app waits for it.
- **The disk is wiped on every restart.** That's why the gateway refuses a SQLite store on Render.

Render's limits are from its [free tier page](https://render.com/docs/free), read on 26 December 2026.

Sarvam's [retention docs](https://docs.sarvam.ai/api/platform/data-retention) say workspace data is kept until the owner sets a period. Set that, and the model training option, in the Sarvam dashboard.
