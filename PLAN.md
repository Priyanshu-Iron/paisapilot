# Missed payments: implementation plan

> **Status, 28 December 2026: built, and kept as a record.** W1 to W6, W9 and the Quick Settings tile from W7 shipped in v0.4.0. From W8, the microphone text, the picker and the iOS check exist, but nothing has run on an iPhone. The boxes below were never ticked as the work went on. The [roadmap](docs/ROADMAP.md) says what is done and what isn't.

> **For agentic workers:** REQUIRED SUB-SKILL: use superpowers:executing-plans to work through this plan task by task. Steps use checkboxes (`- [ ]`).

**Goal:** Catch small UPI payments that send no alert, from shared screenshots and a short voice recap, without counting anything twice.

**Architecture:** The phone turns every source (alert, screenshot, voice, statement) into a `Candidate`, and pure Dart matches candidates to the ledger. The gateway gains four routes that pass one approved upload or message to Sarvam and keep nothing. Own-key phones make the same calls directly, from the same shared file of schemas and rules.

**Tech stack:** Flutter 3.50.4, Dart 3.14.4, Kotlin, Python 3.12, FastAPI 0.168, `sarvamai` 0.1.52. New: `flutter_sharing_intent` 3.1.1, `image_picker` 1.2.4, `record` 7.2.0, `flutter_local_notifications` 23.2.0, `python-multipart`, `pypdf`.

**Spec:** the owner's brief of 26 December 2026, workstreams W0–W9. Task numbers here match it.

**Baseline, run on 26 December at `db62a45`:** 751 Flutter and 387 gateway tests pass. The Kotlin tests were not run for this plan.

## Global constraints

- The ledger stays on the device. The gateway never stores or logs images, audio, text or results.
- Nothing is sent without a preview and **Send once**. One approval starts one job.
- Three modes keep working: trial through the gateway, own key straight to `api.sarvam.ai`, and offline.
- Uncertain items go to Review and are never silently counted.
- Money is whole paise. A JSON number becomes paise through its decimal text, never by multiplying a double.
- Test data is made up. No real receipts, names, UPI IDs or references.
- Existing tests stay. Four of them pin exact lists that this work extends; see [Tests that must change](#tests-that-must-change).
- One live check per Sarvam endpoint, with made-up content.
- Commits have no co-author line, because `tool/check_commits.sh` refuses them.

## What the docs say today

Checked on 26 December against docs.sarvam.ai, the live model list and the pinned SDK.

| Topic | Brief | Docs now | What we do |
|---|---|---|---|
| Extract model ID | `sarvam-vision` | Only `sarvam-vision-v1` works. `sarvam-vision` returns `400 MODEL_INVALID` | Leave `model` out |
| 105B price | ₹10/₹25 or ₹29.28/₹73.2 | The live model list and pricing page say ₹10 input, ₹0.25 cached, ₹25 output, introductory through 2026. The August entry is older | Keep today's reserve. Recheck in January |
| Dictate and WebM | Unknown | WebM, Opus, OGG and MP4/M4A are all accepted | Drop the WAV conversion in W9 |
| Dictate SDK | Pre-release only | `sarvamai` 0.1.52, already pinned, has `dictate`, `doc_ai` and `decisions` | No SDK change |
| Bulbul v4 Flash price | Unit unknown | ₹2.00 per 1,000 characters | 500 characters cost ₹1.00 before GST |
| Bulbul languages | 10 Indian + English | Confirmed. Dictate takes 23 codes, so 12 have no voice. Odia is `or-IN` in Dictate and `od-IN` in Bulbul | Map Odia. Show text only where there is no voice |
| Saaras keyterms | Limit unknown | 50 terms of up to 64 characters, `saaras:v4` only | Used only in the fallback |
| Password-protected PDFs | Assume no | Not documented | The gateway refuses them before calling Sarvam |
| Extract boxes | `bbox_norm` | Some sources carry `region_norm` instead | Read either |
| Extract retries | Not mentioned | `Idempotency-Key` makes a repeat safe | Send one per approval |
| Dictate numbers | Any Indian language | Digits outside Hindi are "best effort" and can be wrong | Always show the amounts for confirmation |
| Dictate output language | Speaker's words | Without a named language, values come back in the speaker's script | Accept both scripts |
| Document AI retention | Unknown | Three answers: 45 days by default, 8 days from the capabilities endpoint, and "indefinitely" until a workspace owner sets a period. No Document AI override yet | Say so in the README. Owner sets the period. Checked again on 29 December: Document AI's page says 45 days by default, the account settings page says no end date until an owner sets a period, and the privacy policy says 30 days after last access. The app gives all three and promises none |

Not in the docs: how long an Extract job takes. The first live check measures it.

## Where this plan differs from the brief

1. **The 36-hour rule is narrower.** As written, a ₹20 chai from the same stall at 9:00 every day is "ambiguous" every day. When both times are real payment times and more than 10 minutes apart, they are two payments. The wide window applies only when one side has no clock time.
2. **Voice also checks payments with a different name.** "Chai 20" and an alert from "Sharma Tea Stall" share no words, so the brief's rules would count both. Unless the person said cash or card, the same amount on the same day asks first.
3. **Each ledger entry can match only one row.** Otherwise two ₹20 rows could both merge into one alert.
4. **One approval covers the recap and its read-back.** The read-back text comes only from the audio just approved, and the sheet says so, with a switch to turn it off. A second sheet would break the four-tap flow.
5. **Prism gets its own approval.** It sends payee names and amounts, so the exact message is shown. All unclear pairs go in one request, without references or UPI IDs.
6. **Per-IP limits stay in memory**, under a random salt made at each start. Nothing about an IP is stored, which keeps the README's promise.
7. **The live web version gets its own address,** `/paisapilot/live/`. `/demo/` stays pretend and self-contained, as `site/check.py` requires, and is the fallback if the gateway is down.
8. **`/health` is added beside `/healthz`,** which Render already uses.

## Risks

| Risk | What we do |
|---|---|
| **The live budget is too small.** A full judge run (1 receipt, 3 history images, voice, read-back, Prism) reserves ₹6.35. The gateway allows ₹5 a day and ₹20 in total | Owner decision 1 |
| Extract may be slow, on a host that sleeps | Warm up with `/health`, show progress, wait up to 90 s. The image stays queued if it fails |
| Starlette writes uploads over 1 MB to a temporary file | Raise the in-memory limit above our cap, with a test that no file is made |
| Trials run out before judging | Owner issues access codes with the `capture` scope for judges. They don't use up trials |
| No Xcode on this Mac | Compile iOS in GitHub Actions on macOS |
| No emulator installed and no phone attached | Owner tests on the Moto Edge 70. Until then the README says "not run on a phone" |
| New permissions: microphone, notifications, start after reboot | Only in the `online` manifest, so an offline-only build still asks for none |

## Review focus

1. **Overlapping screenshots.** The same row on two images is one payment. Two identical rows on one image are two. (W3)
2. **A voice item that an alert already caught under another name.** It asks, and isn't counted twice. (W3)
3. **"Yesterday" in a screenshot shared days later,** or a date with no year. It resolves from the screenshot's date, and the person sees the result before saving. (W2)
4. **Cash and card spending in the balance check.** They never touch the bank balance, so they stay out of the gap. (W5)
5. **The app is closed or offline between Share and Send once.** The image waits, is offered once, and is deleted after reading or 7 days. (W2)

## Files

| File | Job |
|---|---|
| `shared/capture.json` | Extract schemas and instructions, Dictate output rules, the Prism question, limits and thresholds. Copied by `tool/sync_shared.sh` |
| `gateway/src/paisapilot_gateway/capture.py` | What the four routes accept and return |
| `gateway/src/paisapilot_gateway/uploads.py` | In-memory multipart, file type and page checks |
| `gateway/src/paisapilot_gateway/ip_limit.py` | Salted hourly counts per IP |
| `gateway/src/paisapilot_gateway/{app,sarvam,quota,access}.py` | Routes, provider calls, cost per page, `capture` scope |
| `app/lib/domain/{candidate,matching,coverage}.dart` | Candidate, matching rules, coverage and balance sums |
| `app/lib/domain/{entry,ledger}.dart`, `app/lib/data/ledger_store.dart` | New sources and fields, balance checks |
| `app/lib/assistant/{connection,gateway,own_key}.dart` | `postForm` beside `post` |
| `app/lib/assistant/capture_client.dart` | The four calls, by either route |
| `app/lib/capture/{shared_intake,waiting_files,extract_reader,recap_reader}.dart` | Share intake, queue, and reading results into candidates |
| `app/lib/ui/{send_media_sheet,found_payments_screen,voice_recap_screen,coverage_card}.dart` | New screens |
| `app/lib/launch_live.dart`, `app/assets/samples/` | Live web version and made-up images |
| `app/android/.../AndroidManifest.xml` (main, online) | Share filters. Permissions |
| `README.md`, `gateway/README.md`, `docs/{README,ROADMAP,PRODUCT_SPEC}.md`, `site/` | Replace "sample content only" and "amounts and shops are never sent" with what is now true |

### Tests that must change

These assert complete lists. Each keeps an exact list, with the new items added.

- `ManifestTest`: "adds internet access and nothing else" gains the three permissions above. "Asks for no permissions" is unchanged.
- `ManifestTest`: "names only the four apps" follows `supportedSources` in W6.
- `test_quota.py`: the price test gains the four new calls.
- `site/check.py`: gains a check for `/live/`. The `/demo/` check is unchanged.

---

## W1. Gateway

**Interfaces it produces**

| Route | Accepts | Returns |
|---|---|---|
| `POST /v1/extract` | multipart `kind` (`receipt`, `history`, `statement`) and 1–10 `file` | `{"result", "annotations", "pages"}`. Files are renamed `1.png`, `2.png`, … |
| `POST /v1/dictate` | multipart `file`, optional `language_code` | `{"text", "transcript", "degraded", "output", "language_code", "seconds"}` |
| `POST /v1/tts` | `{"text", "language_code"}`, 1–500 characters | `{"format": "mp3", "audio"}` |
| `POST /v1/decide` | `{"pairs": [{"a", "b"}]}`, 1–10 pairs. Each record has only `amount_inr`, `direction`, `date`, `time`, `payee`, `source` | `{"same": [0.0–1.0, …]}` in the same order |

New error codes: `locked_pdf` 422, `unsupported_file` 415, `too_many_pages` 422, `unreadable` 502. A spent budget keeps `budget_reached` 429 and adds `"message": "Trial budget used. Add your own key."`

Reserved cost in paise, including GST: extract 120 a page, dictate 30, tts 120, decide 5.

### W1.1 Shared rules, scope, cost and limits

- [ ] Create `shared/capture.json` with the brief's two schemas, instructions and `output_rules` word for word, plus `account_last4`, `period_from` and `period_to` for statements. Add it to `tool/sync_shared.sh`.
- [ ] Write failing tests:
  - `test_packaged_capture_rules_match_the_shared_file`
  - `test_a_trial_can_capture_but_still_cannot_use_the_voice_samples`: `/v1/decide` gives 200, `/v1/voice/speak` gives 403
  - `test_extract_reserves_for_every_page`: 3 images reserve 360 paise
  - `test_the_eleventh_extract_in_an_hour_from_one_ip_is_refused` and the 21st dictate, both 429
  - `test_ip_counts_are_never_stored`: the store holds no scope beginning `ip`
- [ ] Add scope `capture` to `SCOPES` and `Pass.for_trial`. Change `Quota.reserve(operation, who, trial=None, units=1)`. Create `IpLimit(per_hour: dict[str, int], clock)` with `allow(operation, ip) -> bool`, keyed by HMAC-SHA256 with a per-process salt.
- [ ] Run `uv run --locked pytest`. Commit.

### W1.2 Uploads

- [ ] Write failing tests:
  - `test_an_upload_never_touches_the_disk`: 5 MB image with `tempfile` patched to raise
  - `test_an_image_over_5_mb_is_refused`, `test_audio_over_1_mb_is_refused`, also when chunked with no length
  - `test_a_file_is_judged_by_its_bytes`: a GIF named `.png` gives 415
  - `test_a_locked_pdf_is_refused_before_sarvam` and `test_an_eleven_page_pdf_is_refused`
  - `test_old_routes_still_refuse_more_than_1_kb`
- [ ] Implement `read_upload(request, *, max_files, max_bytes_each) -> list[Upload]` and `pages_in(upload) -> int`. Give `BodyLimit` a limit and time for each path, and collect into a `bytearray`.
- [ ] Run the tests. Commit.

### W1.3 The four calls

- [ ] Write failing tests, with Sarvam mocked at the HTTP layer as in `conftest.py`:
  - `test_extract_sends_the_schema_as_a_string_and_no_model`
  - `test_extract_polls_until_done` for `completed` and `partially_completed`, and `unreadable` for `failed` and `rejected`
  - `test_a_429_is_retried_once_after_retry_after` with the same `Idempotency-Key`, and no retry above 10 s or after a timeout
  - `test_dictate_sends_codemix_and_the_output_rules`, `test_a_degraded_dictation_is_passed_on`
  - `test_tts_always_names_the_model`, `test_odia_changes_code_between_dictate_and_bulbul`
  - `test_decide_sends_only_the_listed_fields`: an extra `upi_reference` gives 422
  - `test_logs_never_contain_uploads_results_or_the_key`
  - `test_the_trial_count_can_be_read_by_a_browser`: `access-control-expose-headers` includes `x-trial-left`
  - `test_a_spent_budget_says_to_add_your_own_key`
- [ ] Add `extract`, `dictate`, `read_aloud` and `decide` to `SarvamClassifier`. Poll every 3 s for up to 90 s. Give extract its own two slots so it can't block the rest. Pin `dictate-v1-2026-11-05`.
- [ ] Add the routes and `/health`. Allow `https://priyanshu-iron.github.io` as an origin in `render.yaml`.
- [ ] Run the tests. Commit.
- [ ] Write `scripts/live_capture_check.py`: one made-up image, one computer-voice clip, one read-back and one pair. Run it once. Record latency and usage in `gateway/README.md`. Commit.

## W6. Bank app alerts. Required before release, straight after W1

**Why.** A Kotak811 debit alert was missed on a real phone. `supportedSources` in Kotlin, `AlertParser.platforms` in Dart and `<queries>` in the manifest list only four UPI apps. The app list in Setup comes from a separate lookup of apps that open UPI links, so a bank app can be shown there while its alerts are never read.

**Limits set by the owner on 26 December**

- Only package IDs confirmed on the bank's own Google Play listing. Leave out any that can't be confirmed.
- Each bank app has its own switch, off by default, with its own explanation of what is read.
- No Messages or Gmail reading. The Gmail part of this workstream is dropped.
- No real person's information in tests or in any request. Tests use the title `₹73.00 paid to MIRA FERN` and body `Amount debited from XX1234. Check out details.`
- Real receipt data stays on the phone unless the owner says otherwise.

- [ ] Failing tests, then code:
  - Kotlin, Dart and the manifest hold the same list of packages. A package added to only one of them fails.
  - A bank app is off until the person turns on that app. Turning on one doesn't turn on another. An update keeps earlier choices and adds none.
  - The synthetic debit goes from the listener to the ledger as one ₹73 payment to Mira Fern, with no account digits kept.
  - Bank marketing, loan offers, balance alerts, passwords, collect requests and future debits create nothing.
  - The same payment seen from a bank app and a UPI app is not counted twice. A repeated or updated bank notification stays one entry.
  - Alerts that arrive while the app is closed wait in the queue. If the queue drops one, the count of missed alerts says so.
- [ ] Run the Kotlin, Flutter and gateway tests. Commit.

---

## W2. Share, approve, read

**Consumes:** the W1 routes. **Produces:**

```dart
enum EntrySource { manual, alert, import, screenshot, voice, statement }

class Candidate {
  final int? amountPaise;           // null when unreadable
  final PaymentDirection direction;
  final DateTime at;                // noon IST when timeKnown is false
  final bool timeKnown;
  final String payee;
  final String? reference;
  final EntrySource source;
  final EntryStatus status;
  final PaymentPlatform platform;
  final bool shaky;                 // amount or date below 0.8
  final String batch;               // one share or recap
  final int page;
}

Future<T> postForm<T extends Object>(String path, List<FormPart> parts, {...}); // on Connection
Future<CaptureOutcome<Extracted>> extract(ExtractKind kind, List<MediaFile> files);
List<Candidate> readExtract(Extracted from, {required DateTime takenAt, required String batch});
```

`Entry` gains `timeKnown`, `batch`, `needsCheck` and `alsoFrom` (a set of sources). All are optional in JSON, so an existing ledger opens unchanged.

### W2.1 Reading results

- [ ] Write failing tests in `extract_reader_test.dart`:
  - `yesterday counts back from the screenshot, not from today`
  - `a date with no year is the latest one that has already passed`
  - `140.5 becomes 14050 paise`. Zero, negative, over ₹1 crore and missing give null
  - `an amount or date below 0.8 is shaky, 0.8 is not`
  - `a box is read from bbox_norm or region_norm`
  - `failed and pending words in English and Hindi set the status`
  - `an old ledger file still opens`
- [ ] Implement `readExtract`. Commit.

### W2.2 Both routes

- [ ] Write failing tests: `both routes send the same schema and files`, `the own key goes only to api.sarvam.ai`, `file names never leave the phone`, `an answer after going offline is dropped`, `each new gateway code has its own message`.
- [ ] Implement `postForm` and `CaptureClient`. The own-key route submits, polls every 4 s and fetches the result. Commit.

### W2.3 Intake, queue and screens

- [ ] Write failing tests:
  - Kotlin `ManifestTest`: SEND and SEND_MULTIPLE accept `image/*` and `application/pdf` and nothing else
  - `waiting_files_test.dart`: `kept offline`, `offered once after a restart`, `deleted after reading`, `deleted after 7 days`, `erase everything empties it`
  - `send_media_sheet_test.dart`: shows each thumbnail, size and "Will send 3 images to Sarvam Vision once". Closing the sheet sends nothing
  - `found_payments_test.dart`: `a weak amount is highlighted and must be confirmed`, `the screenshot date can be changed and moves the rows`, `Save adds only ticked rows`, `undo removes the whole batch`
  - `ledger_test.dart`: `needsCheck holds an entry until the person confirms it`
- [ ] Implement with `flutter_sharing_intent` and `image_picker`. Add `ReviewReason.shakyReading`, and **Add from screenshot** on Today.
- [ ] Run Flutter and Kotlin tests and build a debug APK. Commit.

## W3. Matching

**Produces:**

```dart
sealed class Match {}   // NewPayment, SamePayment(Entry known), MaybeSame(Entry known), Excluded()
List<(Candidate, Match)> matchCandidates(List<Candidate> found, List<Entry> ledger);
const shakyBelow = 0.8, sameAtLeast = 0.9;
```

Rules, in order. Each ledger entry matches at most one candidate, nearest in time first.

1. Failed or pending: excluded.
2. Same reference: same payment.
3. Two different references: different payments.
4. Different amount or direction: different payments.
5. Same batch: different payments, unless the payee, date and minute are equal and the images differ. Then it is overlap.
6. Voice paid by cash or card: never matched to a UPI payment.
7. Both clock times known: same within 10 minutes, otherwise different.
8. One time unknown, dates within 36 hours and payees overlap: maybe the same.
9. Voice not paid by cash or card, same day: maybe the same, whatever the name.

- [ ] Write at least 30 failing tests in `matching_test.dart`, covering each rule on both sides of its limit (10:00 and 10:01 minutes, 36 and 37 hours), and these by name:
  - `chai at 9 and chai at 5 stay two payments`, with and without times
  - `the same stall every morning is never questioned`
  - `two rows cannot both match one alert`
  - `an overlapping screenshot row is one payment`, `identical rows on one image are two`
  - `voice chai 20 asks about Sharma Tea Stall 20`, `cash chai 20 does not`
  - `store, shop and upi don't count as a shared word`
- [ ] Implement. In `Ledger.resolve`, skip the 10-minute check for two entries from one batch.
- [ ] Write failing tests for Prism: `asks once for all pairs`, `shows the exact message first`, `0.90 merges and 0.89 goes to Review`, `offline always goes to Review`, `a merge can be undone and records both sources`.
- [ ] Implement `addFound(List<(Candidate, Match)>)` and `askSame(...)` in `LedgerController`. A maybe is saved with `maybeSameAs`, which already holds it in Review. Commit.

## W4. Voice recap

**Produces:** `Recap readRecap(String output, {required DateTime now, required String batch})`, with `candidates`, `unclear` and `failed`.

- [ ] Write failing tests in `recap_reader_test.dart`: plain JSON, JSON in a code fence, prose around it, cut-off JSON, a text amount "₹20", a negative amount, `yesterday`, an unknown `when`, Devanagari `what`, and an empty list. Bad items go to `unclear` and never become an amount.
- [ ] Write failing widget tests: recording stops at 30 s, the sheet shows the length and the read-back switch, `degraded` shows the transcript to edit, Confirm saves as `voice`, and no microphone permission leads to typing.
- [ ] Implement with `record` (AAC, mono, 16 kHz). The reminder uses an inexact daily notification in Asia/Kolkata and asks for permission only when switched on. Tapping it opens the recorder.
- [ ] The gateway sends no vocabulary. With an own key, frequent payees are listed in the sheet before they go.
- [ ] Run the tests. Commit.

## W5. Coverage

**Produces:** `Coverage coverageOf(Ledger ledger, IstDay day)` and `int unexplainedPaise({required BalanceCheck before, required BalanceCheck now, required Ledger ledger})`.

- [ ] Write failing tests: a merged payment counts once under its first source, held entries are listed apart from the total, cash and card stay out of the gap, transfers and top-ups stay in, a negative gap reads "more came in than recorded", and no entry is ever created.
- [ ] Implement, store the last balance in `LedgerData`, and put the card on Today. Commit.

## W9. Web, for judges

Comes before W7–W8, as the brief ranks it above them.

- [ ] Make four images with invented apps and names, each marked **Sample, not real**, plus a saved result for each, labelled **Saved example, not live**.
- [ ] Write failing tests: a sample goes from picker to saved entry, the microphone recap does too, a sleeping server shows "Waking up the server (up to a minute)", and a spent budget offers the saved example.
- [ ] Add `launch_live.dart` and the **Missed payments** page. `/demo/` shows the same page with saved results only.
- [ ] Extend `site/build.sh` to build `/live/`. Its CSP allows the page itself and `https://paisapilot-gateway.onrender.com`. `site/check.py` fails on any other address or anything shaped like a key.
- [ ] Time one run in Chrome after warm-up. The target is under a minute. Commit.

## W7–W8. If time allows

- [ ] **W7, Quick Settings tile.** A `TileService` that opens the recorder, with a manifest test. The home widget only after that.
- [ ] **W8, iOS.** Microphone text in `Info.plist`, the in-app picker and recap, a macOS job running `flutter build ios --no-codesign`, and README steps for the Shortcuts automation, marked unverified.

## Finish

- [ ] README: flows with tap counts, products and where each is used, privacy with the retention answers above, the 1 January 2027 rule, and "Not yet verified".
- [ ] Run all three test suites, `flutter analyze`, `dart format`, `ruff` and `site/check.py`.
- [ ] Report what was built, test counts, what was checked live, and what wasn't.

## Owner decisions and steps

1. **Budget.** Recommended: ₹75 a day and ₹300 in total, about 11 full runs a day. This also raises the ₹100 ceiling in `quota.py`.
2. **Retention.** In the Sarvam dashboard, under Settings → Workspace → Data policy, choose the shortest period and turn model training off.
3. **Render.** After W1, deploy the branch, set the new budget and set `PAISAPILOT_ALLOWED_ORIGINS=https://priyanshu-iron.github.io`. Automatic deploys are off.
4. **Judges.** Make a few access codes with the `text`, `voice` and `capture` scopes, and send them with the submission, not in the repo. A full run is 5 calls and each code allows 6 a minute and 40 a day, so judges shouldn't share one.
5. **Phone.** Install the APK on the Moto Edge 70 and run the share and voice flows with made-up images.
