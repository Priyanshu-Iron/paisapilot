# PaisaPilot build plan

**Save More Money · 25–29 December 2026**

One Flutter app for Android and iOS, a browser demo with a sample week, and a small Python gateway for Sarvam. The app works fully without the gateway.

[Screens](UI_UX_DESIGN.md) · [Product rules and test data](PRODUCT_SPEC.md) · [Research history](research-input.md)

## The idea

**Capture → Clarify → Save.** Most trackers stop at the list. PaisaPilot's job is the step after: settle what each payment really was, then show one change worth making.

1. **Capture.** Read a payment alert or an import on the phone, keep the few fields that matter and drop the rest.
2. **Clarify.** Work out whether it was spending, whether it went through and whether it is already counted. Ask only when the rules can't tell.
3. **Save.** Turn a repeated habit into a what-if with plain arithmetic.

The first test of the whole path is an unknown shop. A ₹120 payment to a print shop raises the week from ₹1,788 to ₹1,908 as Uncategorised. Confirming Education moves the ₹120 and leaves the total alone. Undo puts it back.

## Where each part lives

| Folder | Responsibility | State |
|---|---|---|
| `shared/` | Purpose word list, sample week and request contract, used by both languages | Working |
| `app/lib/domain/` | Integer paise, IST dates, matching, categories, savings | Working, tested |
| `app/lib/capture/` | Alert text to entry, chosen apps only | Parser working on made-up alerts |
| `app/lib/discovery/` | [Names of the UPI apps](upi-app-discovery.md) on an Android phone, including bank apps | Used by setup, Settings and Add expense; locally tested |
| `app/lib/data/` | Encrypted SQLite, device key | Encryption tested on a Mac, not yet on a phone |
| `app/lib/assistant/` | Preview, approval and answer checks | Working against a stand-in. The recorded live check covers the gateway only |
| `app/lib/ui/`, `app/lib/demo/` | Today, Transactions, Review, Save, sample week | Working in Chrome |
| `app/android/` | Kotlin `NotificationListenerService` with an app allowlist | Listener not started. Android debug APK built and launched on Moto Edge 70 |
| `app/ios/` | Manual entry and an import the person picks | Manual entry shared, import not started |
| `gateway/` | FastAPI and Pydantic service holding the Sarvam key | Working. [Live 105B check](../README.md#live-sarvam-evidence-25-december-2026) passed on 25 December with fictional words |
| `.github/workflows/` | Formatting, tests, web build, package audit, secret scan and commit check | Written, not yet run on GitHub |

## What runs where

**On the phone.** Everything that touches a real payment: reading, matching, categories, totals, savings and storage. There is no account, central ledger, cloud backup or analytics.

**Android and iOS differ in one place.** Android can read alerts from payment apps the person selects, through its notification access setting. iOS does not let an app read other apps' notifications, so iPhones use manual entry and files the person chooses to import. Everything after capture is the same code.

**In the browser.** A sample week in memory on a fixed date. It never offers to store real spending.

**In the gateway.** One stateless request at a time. It has no database and never logs request or response bodies.

## What may leave the phone

The person selects one to five distinct purpose words from a [fixed list](../shared/purpose_hints.json), previews the exact message and presses **Send once**. The picker always starts empty. The HTTP client refuses invalid selections before making a request.

| Never sent | Why it can't be |
|---|---|
| Alert text, amounts, dates, identifiers, payment platform, installed or picked apps, history | The request has no field for them and extra fields are refused |
| Shop names, people, payment addresses | No merchant field supplies words to the picker or the request |
| Words about health, faith or alcohol | Local-only words are excluded from the picker and rejected by both client and gateway |
| Real recordings, receipts or spending summaries | No such request exists |

The rules on the phone go first. Sarvam 105B is asked only about shops they can't place, only if the assistant is switched on, and only one approval at a time. It returns codes for a category, a reason and whether to review. The app checks them again and shows a suggestion. The person still saves the category. If the assistant is off, offline, unsure, slow or wrong, the entry simply waits in Review.

**Keep the gateway local and use fictional data only.** Before any wider use, set the retention period and training option in the Sarvam dashboard, add caller authentication, rate limits and a spending quota to the gateway, and finish the phone checks below.

## Schedule

The event closes at 12 AM IST on 30 December, so 29 December is the last full day. Items are ticked only when they have been run.

### 25 Dec · Core path

- [x] Shared sample week, word list and request contract
- [x] Ledger rules, savings maths and alert parser, with tests
- [x] Today, Transactions, Review and Save in a browser demo
- [x] Unknown → confirm → recompute → undo, in tests and in Chrome
- [x] Gateway with a strict request and answer schema
- [x] Encrypted storage tested on a development machine
- [x] First live Sarvam 105B calls: three fictional word sets through `live_check.py`, with [results recorded](../README.md#live-sarvam-evidence-25-december-2026)
- [x] Android debug APK built; installed and launched on a physical Moto Edge 70 (25 December). Persistence and notification capture not yet verified.
- [ ] iOS build and device run

### 26 Dec · On a phone

- [ ] Install the Android SDK and Xcode, then build and run on a device
- [ ] Prove encrypted write → restart → read on Android and iOS, and keep the iOS ledger file out of backups
- [ ] Kotlin notification listener with app selection, pause and revoke
- [ ] Pick from the UPI apps on the phone, then run the [discovery checks](upi-app-discovery.md#checks-to-run)
- [ ] Edit an entry's amount, shop, date and type
- [ ] First passing CI run on GitHub
- [ ] Device tests in CI, once the app has integration tests to run

### 27 Dec · Understand and save

- [ ] Welcome, capture choice and savings goal screens. Written with tests on 25 December, still to be checked on a phone
- [ ] Hindi, and larger text checked in both languages. Setup, goals, payment alerts, the menu and Today's main labels are written and need a Hindi reader's review
- [ ] Local coach: how a total was worked out, using figures already on the phone
- [ ] Progress toward a savings goal, and plan against recorded visits
- [ ] Import a file on iOS and Android

### 28 Dec · More of Sarvam, with sample content only

- [ ] Saaras on a bundled sample recording, shown as an editable draft
- [ ] Bulbul reading a prepared passage aloud
- [ ] Document AI on a made-up receipt, if time allows
- [ ] Host the browser demo and a protected gateway

### 29 Dec · Finish

- [ ] Run the release checks, fix what fails and list what wasn't tested
- [ ] Record the demo, check setup steps from a clean clone and submit

## Release checks

| Area | Evidence needed |
|---|---|
| Ledger | Every [golden scenario](../shared/golden/canonical_week.json) passes, to the paise |
| Network | Zero requests from launch, capture, review, planning and declined previews. One request per approval, matching the preview exactly |
| Gateway | Refuses unlisted words, extra fields and large bodies. No bodies or keys in logs |
| Storage | No readable text in the ledger file or its journal. A missing or wrong key never deletes or replaces it |
| Backups | Android backup and device transfer exclude the ledger. iOS exclusion checked on a device |
| Accessibility | TalkBack and VoiceOver, 200% text, 320 dp width, contrast and tap targets |
| Sarvam | Real responses, failures, response time and credits used, with sample content |

**If time runs short,** drop Document AI, then import, then voice. Keep manual entry, review, savings, consent and honest labels. If Android stays blocked, submit the browser demo and say so.

## Three-minute walkthrough

| Time | Show |
|---|---|
| 0:00–0:40 | The sample week. Play the print shop alert and watch it count as Uncategorised |
| 0:40–1:20 | The possible duplicate, both totals, a decision and Undo |
| 1:20–2:00 | Ask Sarvam: the exact words, decline once, then approve and confirm the suggestion |
| 2:00–2:40 | Save: four café visits at ₹50 less is ₹200, two is ₹100. An estimate, not money saved |
| 2:40–3:00 | What stays on the phone, what was tested and what wasn't |
