# PaisaPilot build plan

**Save More Money · 25–29 December 2026**

One Flutter app for Android and iOS, a browser demo with a sample week, and a small Python gateway for Sarvam. The app works fully without the gateway.

[Roadmap](ROADMAP.md) · [Screens](UI_UX_DESIGN.md) · [Product rules and test data](PRODUCT_SPEC.md) · [Research history](research-input.md)

## The idea

**Capture → Clarify → Save.** Most trackers stop at the list. PaisaPilot's job is the step after: settle what each payment really was, then show one change worth making.

1. **Capture.** Read a payment alert on the phone, or have Sarvam read a screenshot or recording the person approves. Keep the few fields that matter and drop the rest.
2. **Clarify.** Work out whether it was spending, whether it went through and whether it is already counted. Ask only when the rules can't tell.
3. **Save.** Turn a habit seen on three or more separate days into an estimate with plain arithmetic.

The first test of the whole path is an unknown shop. A ₹120 payment to a print shop raises the week from ₹1,788 to ₹1,908 as Uncategorised. Confirming Education moves the ₹120 and leaves the total alone. Undo puts it back.

## Where each part lives

| Folder | Responsibility | State |
|---|---|---|
| `shared/` | Purpose word list, strategy lists, voice samples, sample week and request contracts, used by both languages | Working |
| `app/lib/domain/` | Integer paise, IST dates, matching, categories, savings | Working, tested |
| `app/lib/capture/` | Alert text to entry, chosen apps only. CSV and Excel statements, shared screenshots and PDFs, recordings, the evening reminder and the Quick Settings tile | Working on made-up alerts, images and recordings |
| `app/lib/discovery/` | [Names of the UPI apps](upi-app-discovery.md) on an Android phone, including bank apps | Used by setup, Settings and Add expense; locally tested |
| `app/lib/data/` | Encrypted SQLite, device key | Encryption tested on a Mac, not yet on a phone |
| `app/lib/assistant/` | Connection, preview, approval and answer checks | Tested against a stand-in. The strategy flow ran live from the browser demo and from the [phone app's code](../README.md#live-gateway-evidence-26-december-2026) on a computer. So did a [free trial and a person's own key](../README.md#live-trial-and-own-key-evidence-26-december-2026). The voice samples ran live from the browser demo |
| `app/lib/ui/`, `app/lib/demo/` | Today, Transactions, Review, Insights, Save, sample week | Working in Chrome |
| `app/android/` | Kotlin `NotificationListenerService` with an app allowlist | Listener built and tested with made-up alerts, not with real ones. The debug APK and v0.1.0 signed beta launched on Moto Edge 70. v0.4.4 was tested on the same phone and v0.5.1 is installed there. A test build with the changes of v0.5.5 was tried there, but not the released file. [v0.6.0](../README.md#android-beta-v060) was installed there over v0.5.5 on 1 January and hasn't been tested on a phone |
| `app/ios/` | Manual entry and an import the person picks | Manual entry shared, import not started |
| `gateway/` | FastAPI and Pydantic service holding the Sarvam key | Working. The four routes for screenshots and recordings passed [one live check](../gateway/README.md#run-it-on-your-own-computer) and went online on 26 December, where a real request hasn't been checked yet. [Live 105B check](../README.md#live-sarvam-evidence-25-december-2026) passed on 25 December with fictional words, and the [strategy](../README.md#live-strategy-evidence-26-december-2026) and [voice](../README.md#live-voice-evidence-26-december-2026) checks on 26 December. Access codes and the spending cap are checked locally. [Online for the beta's free trial](../README.md#live-public-gateway-evidence-26-december-2026) since 26 December |
| `.github/workflows/` | Formatting, tests, web build, package audit, secret scan and commit check | Passing on `main` |

## What runs where

**On the phone.** Everything that touches a real payment: reading, matching, categories, totals, savings and storage. There is no account, central ledger, cloud backup or analytics.

**Android and iOS differ in one place.** Android can read alerts from payment apps the person selects, through its notification access setting. iOS does not let an app read other apps' notifications, so iPhones use manual entry and files the person chooses to import. Everything after capture is the same code.

**In the browser.** The phone app from its first launch, in memory and on a fixed date, with a sample week to load. Android and Sarvam are pretend and labelled. It never offers to store real spending.

**In the gateway.** One request at a time, for callers with an access code or free trial. It stores usage counters for its spending cap, hashes of trial passes and nothing about the request, and never logs request or response bodies. People who use their own Sarvam key don't go through it.

## What may leave the phone

Nothing from the ledger, a file or a recording leaves without a preview and a tap on **Send once**. There are three kinds of request. In a trial, the app also contacts the gateway to start or check the trial and to wake it, with nothing about the person.

The [privacy policy](https://priyanshu-iron.github.io/paisapilot/privacy/) is written for the people who use the app. It's in [`app/lib/privacy_policy.dart`](../app/lib/privacy_policy.dart), which the app shows offline. `dart run tool/privacy_page.dart` in `app/` writes the same words to the website, and a test fails if they differ. Raise `privacyVersion` there when the use of data changes. Everyone then sees a notice once, and anyone with payment alerts on is asked again.

**Fixed choices.** For a category, the person selects one to five distinct purpose words from a [fixed list](../shared/purpose_hints.json). For a plan, they make three choices from another. The pickers always start empty. The HTTP client refuses invalid selections before making a request.

**Rounded shares.** For [Ask your money](PRODUCT_SPEC.md#ask-your-money), added in v0.4.5, the phone works out shares of spending to the nearest 5%, and whether a category went up, repeats or was a one-off. Health, study, bills and anything the person leaves alone go as one share without a name. No amount, shop, payment app or date is in it. v0.4.1 to v0.4.4 ask an earlier question, which names every category that was spent on.

**Something of the person's own.** This was added after v0.3.1, for payments that no alert caught. The owner approved it on 26 December for real screenshots and recordings, one approval at a time.

| Request | What goes | What the sheet shows first |
|---|---|---|
| Read screenshots and PDF statements | The images or PDFs, with everything visible in them. A PDF that had a password goes unlocked. No file names and no password | Each thumbnail and its size, that we can't promise when Sarvam deletes them, or that it won't train on them |
| Write down a recording | Up to 30 seconds of sound | Its length and size |
| Read the list back | The list, with names and amounts | A switch on the recording's sheet, off until the person turns it on |
| Compare unclear pairs | Amount, direction, date, time, name and source of each record, including records that came from a payment alert | The whole message |

| Never sent | Why it can't be |
|---|---|
| Alert text, payment references from the ledger, installed or picked apps, the ledger as a whole | No request has a field for them, and extra fields are refused |
| Amounts, dates, shop names and people, in a request for a category, a plan or where to start | Those requests have no field for them, and no merchant field supplies words to the picker |
| A CSV or Excel statement, or any password | They are read on the phone and never join the files that can be sent |
| Words about health, faith or alcohol | Local-only words are excluded from the picker and rejected by both client and gateway |
| A screenshot or recording the person didn't approve | Shared images wait on the phone, for 7 days at most. A recording is dropped when the page is closed |

The rules on the phone go first. Sarvam 105B is asked only about shops they can't place, only if the assistant is switched on, and only one approval at a time. It returns codes for a category, a reason and whether to review. The app checks them again and shows a suggestion. The person still saves the category. If the assistant is off, offline, unsure, slow or wrong, the entry simply waits in Review.

The same lists and checks apply when a person uses their own Sarvam key. The phone then sends the approved message and fixed instructions straight to Sarvam.

**Tests and demos use fictional data only.** The gateway is online for a small free trial. Before any wider use, set the retention period and training option in the Sarvam dashboard, and finish the [phone checks](ROADMAP.md#26-dec--privacy-and-quality-on-a-real-phone).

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
- [x] Android debug APK and signed beta v0.1.0 installed and launched on a physical Moto Edge 70 (25 December). Persistence and notification capture not yet verified.
- [x] Kotlin notification listener with app selection, pause and revoke, tested with made-up alerts
- [x] Welcome, capture choice and savings goal screens, with Hindi for setup, goals, payment alerts, the menu and Today's main labels
- [x] [UPI app discovery](upi-app-discovery.md) in setup, Settings and Add expense. Apps without an alert reader are manual only
- [x] CI passing on both feature branches, with 469 Flutter and 45 Kotlin tests passing locally

### 25 Dec · First release, v0.1.0

- [x] Android beta APK built with a release key, signed and checked. Replaced by v0.2.0
- [x] Built without a gateway address, so Sarvam is disconnected in the APK and in the web demo
- [x] Combined website and demo check passed

The beta is for made-up entries only. Alerts from real payment and bank apps haven't been tested, and there was no iOS build at the time.

### 26 Dec · Second release, v0.2.0

- [x] Android beta APK with the new savings estimates and no internet permission, signed with the v0.1.0 key. Replaced by v0.3.0
- [x] Built without a gateway address, voice features or recordings

### 26 Dec · Third release, v0.3.0

- [x] Public gateway with a free trial of Sarvam 105B, capped at 10 trials, ₹75 a day and ₹300 in total
- [x] Eight review findings fixed before release, in credential handling, trial counts, refunds and savings explanations. CI passed with 711 Flutter, 387 gateway and 46 Kotlin tests
- [x] Android beta APK with a choice of free trial, own Sarvam key or offline. It starts offline and has the same signing key. Replaced by v0.3.1
- [x] No key, trial pass or access code in the APK, and no voice features or recordings

### 26 Dec · Fourth release, v0.3.1

- [x] Payment alerts corrected. Opposite payments stay separate, unclear ones wait for review, and the type can be changed later. CI passed with 728 Flutter, 387 gateway and 47 Kotlin tests, all using made-up alerts
- [x] Android beta APK with the same settings and signing key as v0.3.0. Replaced by v0.4.0

### 26 Dec · Fifth release, v0.4.0

- [x] Missed payments found from screenshots, voice and typing, with alerts from six bank apps, a daily view of sources, a balance check, a reminder and a tile
- [x] Nine findings from an independent review fixed first, five of them about counting a payment twice or losing one. CI passed with 1,057 Flutter, 541 gateway and 64 Kotlin tests
- [x] Android beta APK with the same settings and signing key. Installed over v0.3.1 on a Moto Edge 70, and the ledger was kept. Replaced by v0.4.1
- [ ] Try all three Sarvam choices on a phone, with the real Sarvam

### 27 Dec · Sixth release, v0.4.1

- [x] Statements from PDF, CSV and Excel files, also with a password. Editing, readable names, Insights and a welcome page
- [x] Ask Sarvam fills in a likely category, where it often seemed to do nothing
- [x] CI passed with 1,228 Flutter, 687 gateway and 70 Kotlin tests
- [x] Android beta APK with the same settings and signing key. [Tried on a Moto Edge 70](../README.md#v041-on-a-real-phone-27-december-2026) with made-up files. Replaced by v0.4.2

### 27 Dec · Seventh release, v0.4.2

- [x] Nine more [Indian languages](../README.md#languages) for the everyday screens, and Hindi for the rest of them. Not yet checked by anyone who reads them
- [x] The calendar and screen reader follow the language, and a typed date is read day first
- [x] CI passed with 1,337 Flutter, 687 gateway and 70 Kotlin tests
- [x] Android beta APK with the same settings and signing key. Replaced by v0.4.3

### 27 Dec · Eighth release, v0.4.3

- [x] Goal progress, how a total was worked out, and small payments that repeat
- [x] [One change a week](../README.md#one-change-a-week) on Save, in place of the caps. In no released APK yet
- [x] Statement and alert fixes, and help for blocked notification access
- [x] The encrypted ledger tested on a Moto Edge 70, in a separate test app
- [x] CI passed with 1,394 Flutter, 687 gateway and 70 Kotlin tests
- [x] Android beta APK with the same settings and signing key. Replaced by v0.4.4

### 28 Dec · Ninth release, v0.4.4

- [x] Money back from a shop is asked about, can be marked as a refund and finds its purchase. A big ledger stays quick
- [x] CI passed with 1,405 Flutter, 687 gateway and 70 Kotlin tests
- [x] Android beta APK with the same settings and signing key. Replaced by v0.4.5

### 28 Dec · Tenth release, v0.4.5

- [x] Ask your money: five questions answered on the phone, and four that Sarvam can weigh up from rounded facts
- [x] The public gateway updated with its route, and one real answer from Sarvam 105B
- [x] CI passed with 1,465 Flutter, 779 gateway and 70 Kotlin tests
- [x] Android beta APK with the same settings and signing key. Replaced by v0.5.0

### 28 Dec · Eleventh release, v0.5.0

- [x] One change a week on Save, in place of the monthly caps, and a choice of which order a refund was for
- [x] An independent review found nine problems, all fixed
- [x] CI passed with 1,544 Flutter, 779 gateway and 70 Kotlin tests
- [x] Android beta APK with the same settings and signing key. Replaced by v0.5.1
- [ ] A test on a phone. It was skipped for this release

### 29 Dec · Twelfth release, v0.5.1

- [x] Fixes for what a Moto showed: fuel shops, bank alerts named as another app, and other alerts counted as missed
- [x] A notification that asks what a payment was for, three home-screen widgets, and one payment message at a time by sharing or pasting
- [x] Filters on Transactions and Insights, and rings in place of bars
- [x] Independent reviews of the native code and the message reading. Everything they found that could count or lose a payment wrongly was fixed
- [x] CI passed with 1,719 Flutter, 779 gateway and 105 Kotlin tests
- [x] Android beta APK with the same settings and signing key. Replaced by v0.5.2
- [ ] A full test on a phone. It was installed on the Moto, which showed the voucher advert below

### 29 Dec · Thirteenth release, v0.5.2

- [x] Leave adverts for vouchers and rewards out, in Dart and Kotlin, without losing a real purchase, credit or cashback
- [x] **Not a transaction** for an alert that was never a payment, with undo
- [x] A short opening animation that waits for nothing, and a What's new page that shows once after an update
- [x] CI passed with 1,765 Flutter, 779 gateway and 105 Kotlin tests
- [x] Android beta APK with the same settings and signing key. Replaced by v0.5.3
- [ ] A test on a phone

### 29 Dec · Fourteenth release, v0.5.3

- [x] The logo on the full screen for about a second when the app starts, with no wait if animations are off
- [x] What's new shows only what came after the version somebody last read about
- [x] CI passed with 1,775 Flutter, 779 gateway and 105 Kotlin tests
- [x] Android beta APK with the same settings and signing key. Replaced by v0.5.4
- [ ] A test on a phone, and on a 90 or 120 Hz screen

### 29 Dec · Fifteenth release, v0.5.4

- [x] A privacy policy in English and Hindi, in the app offline and on the website
- [x] A full page that asks before any payment alert is read, and a one-time notice for people who update
- [x] How long Sarvam says it keeps things, from each of its pages, without promising any of them
- [x] CI passed with 1,823 Flutter, 779 gateway and 105 Kotlin tests
- [x] Android beta APK with the same settings and signing key. Replaced by v0.5.5
- [x] Its code in a separate test app on the Moto Edge 70, with made-up payments. Without real alerts, widgets or a restart of the phone

### 29 Dec · Sixteenth release, v0.5.5

- [x] An optional place for a payment that was read, offered again for the same payee
- [x] More food places and well-known apps known by name, also in a bank debit
- [x] Bank debits from a shop with an **Always** category count without asking
- [x] CI passed with 1,851 Flutter, 779 gateway and 105 Kotlin tests
- [x] Android beta APK with the same settings and signing key. Replaced by v0.6.0
- [ ] The released file on a phone

### 1 Jan · Seventeenth release, v0.6.0

- [x] A settled bank debit to a clearly named business counts in its category, also when the bank names no app
- [x] One purchase counted once across an alert, a message and a statement, and a refund matched to its purchase, also the next day
- [x] **Find missing payments** for the last 7 or 30 days of a CSV or Excel statement, with one undo
- [x] CI passed with 1,892 Flutter, 779 gateway and 107 Kotlin tests
- [x] [Built unsigned on GitHub](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/53154172641) and compared with v0.5.5: the same package, permissions and components. The test app ran on an emulator, and over v0.5.5's test
- [x] [The signed file, installed over the released v0.5.5](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/53155472087) on an offline emulator. It kept a made-up expense and said once what is new
- [x] Android beta APK with the same settings and signing key. Download, requirements and warnings are in the [main README](../README.md#android-beta-v060)
- [ ] The released file on a phone

### 26–29 Dec · What's next

| Day | Milestone |
|---|---|
| **26 Dec** | Privacy and quality checks on a real phone, using made-up payments |
| **27 Dec** | Personalised savings analysis that stays on the phone. Done on 26 December, with Sarvam strategy reasoning |
| **28 Dec** | Saaras and Bulbul, done on 26 December. Refund and large-ledger fixes, an iOS check, and claims compared with the code |
| **29 Dec** | Final APK, release checks and submission |

The [roadmap](ROADMAP.md) has the checklist for each day.

## Release checks

| Area | Evidence needed |
|---|---|
| Ledger | Every [golden scenario](../shared/golden/canonical_week.json) passes, to the paise |
| Network | Zero requests from launch, capture, review, planning and declined previews. One request per approval, matching the preview exactly |
| Gateway | Refuses callers without a code, unlisted words, extra fields and large bodies. The budget survives a restart where it is hosted. No bodies, codes or keys in logs |
| Storage | No readable text in the ledger file or its journal. A missing or wrong key never deletes or replaces it |
| Backups | Android backup and device transfer exclude the ledger. iOS exclusion checked on a device |
| Accessibility | TalkBack and VoiceOver, 200% text, 320 dp width, contrast and tap targets |
| Sarvam | Real responses, failures, response time and credits used, with sample content |

**If time runs short,** drop iPhone file import, then voice. Keep manual entry, review, savings, consent and honest labels.

## Three-minute walkthrough

| Time | Show |
|---|---|
| 0:00–0:40 | The sample week. Play the print shop alert and watch it count as Uncategorised |
| 0:40–1:20 | The possible duplicate, both totals, a decision and Undo |
| 1:20–2:00 | Ask Sarvam: the exact words, decline once, then approve and confirm the suggestion |
| 2:00–2:40 | Save, with **Try Save with a month of payments**: match the refund, start a week, skip to its end and answer **Yes**. ₹360 less than usual, and not called money saved |
| 2:40–3:00 | What stays on the phone, what was tested and what wasn't |
