# PaisaPilot product specification

**Quiet Ledger · Design and test targets**

[Build plan](README.md) · [Screen behavior](UI_UX_DESIGN.md) · [Research and source links](research-input.md)

## Product decision

For Android users who pay across several apps, the useful question is “What counted, and what could I change next month?” Start with a ledger the user can correct. Offer a single adjustable plan and a local explanation. Add optional Sarvam assistance for entering, understanding or hearing selected information.

The design replaces the earlier prohibition on Android networking. **The ledger and calculations stay on the device.** The user can send a specific clip, summary or text after reviewing it. There is no blanket authorization, remote ledger API or background analysis. The public browser demo remains fictional and separate.

The [research notes](research-input.md) cover Axio, Fold and MyUPI. The product hypothesis is that showing the effect of a correction and a spending decision together will help users act. Test whether people can identify excluded expenses, explain a projection and tell which actions send data. Avoid claims of complete coverage or uniqueness.

## Capture and storage

| Input | Accepted behavior | When unavailable or uncertain |
|---|---|---|
| Manual | User confirms amount, merchant, date/time, category and kind. Default to an expense. | Validate locally. Retain the draft during edits. Allow correction or discard. |
| Notification | Explain broad Android access, choose supported source packages, open system settings and recheck access on return. Filter by source before parsing in memory. | Ignore unselected, redacted, promotional, OTP and unrelated content. Pause or revoke stops ingestion. Surface gaps without claiming a backfill. |
| Voice | After approved Saaras transcription, present an editable draft in the same editor. | Unclear amount or merchant stays blank for confirmation. No implicit save on transcription or retry. |
| Fictional replay | Load a versioned scenario into a separate test context with a fixed clock. | Reset to the known starting state. Never mix sample transactions with personal records. |

No SMS reader, bank credentials, scraped screens, private UPI history, contacts or imported statements. Start with a synthetic notification sender and record source compatibility only after testing. Cash, other devices and missed alerts limit coverage. Label sums **recorded spend**.

### Local records

- **Event** — local source and ID, parser version, received time, normalized merchant alias, currency, amount in integer paise, direction, status, confidence and optional local reference for reconciliation. Discard the original notification. Exclude full payment addresses, account numbers and credentials.
- **Transaction** — local ID, source event links, occurrence time, kind, status, category, review state, refund or duplicate link and user corrections. Distinguish payment success from inclusion in spending.
- **Review decision** — compared IDs, user choice and prior normalized state needed for Undo. Record both sources even when only one expense counts.
- **Plan** — target month, activity, current cost per visit, proposed cap, visit count and confirmation state. Keep draft and confirmed values separate.
- **Summary** — derive period, coverage, gross, refunds, net, category totals and contributing IDs locally. The approved summary uses a separate, much smaller schema.

### Persistence and reset

Use Room with a compatible encrypted SQLite implementation. Test a random database key wrapped with an Android Keystore key using authenticated encryption and unique nonces. Keep wrapped material in app-private storage and exclude the database, keys and temporary data from backup and device transfer. Verify journals, migrations, restarts and locked-device behavior before any personal use. If incompatible, evaluate vetted authenticated record encryption using fictional data.

On missing or invalid keys, stop capture and ledger access, preserve existing files and offer explicit reset. Never silently recreate the database. Reset stops capture, cancels pending work, clears local records, preferences, clips, caches and key material, and returns to Welcome. Explain separately how to revoke Android access. No remote recovery. Local erasure cannot delete previously transmitted data at a provider.

## Accounting rules

Calculate with checked integer paise. Accept INR only, reject invalid or excessive precision and handle overflow before saving. Use Asia/Kolkata calendar boundaries, Monday through Sunday for Week and calendar months for Month. Include the start instant and exclude the next period's start. Format in Indian grouping. Use a fixed 22 November 2026 clock for the example.

| Situation | Decision |
|---|---|
| Successful, resolved expense | Include once on occurrence date. |
| Pending, failed or unknown status | Exclude. A later trusted success updates the same event once. Preserve user decisions on replay. |
| Same reliable reference or updated source event | Reconcile evidence, retaining one transaction. Conflicting fields require review. |
| Distinct reliable references, equal amounts | Keep distinct purchases. Amount alone never merges them. |
| Same merchant, amount and close timing without a reliable reference | Keep the existing record counted. Put the candidate in Review with zero contribution. Reevaluate after editing. |
| Confirmed refund or reversal | Subtract on its posting date in the original category. Cap cumulative credits at the original expense, avoid duplicate reversal credit and flag unmatched or excess amounts. |
| Income, internal transfer or wallet top-up | Exclude from expenses. Review ambiguous person-to-person payments. |
| Unknown merchant or category | Hold for review. Apply explicit edits first, then approved local merchant rules, then deterministic defaults. |
| Correction or Undo | Update affected records and derived totals together. Revalidate dependent links and invalidate stale assistant previews. |

Use Food, Groceries, Transport, Shopping, Utilities, Health, Education, Entertainment, Other and Unknown. A category correction alone preserves net spend. If matched refunds exceed spending in a period, show a net credit with signed amounts and omit misleading proportional bars.

## Canonical week

The [revised Transactions screen](design/PaisaPilot-Quiet-Ledger-Revised.png) defines the primary test fixture. Times are IST. Rows are newest first. A positive refund in the interface reduces spend in the contribution column.

| ID | Nov 2026 | Merchant or event | Amount | State | Contribution |
|---|---|---|---:|---|---:|
| N1 | 22 · 18:43 | Neem Café alert | ₹250 | Possible duplicate of M1 | ₹0 |
| M1 | 22 · 18:42 | Neem Café manual | ₹250 | Food, recorded | ₹250 |
| T1 | 22 · 09:10 | Gulmohar Metro | ₹600 | Transport, recorded | ₹600 |
| G1 | 21 · 19:30 | Banyan Basket | ₹308 | Groceries, recorded | ₹308 |
| R1 | 21 · 19:22 | Banyan Basket | +₹20 | Groceries, matched refund | −₹20 |
| F1 | 21 · 13:05 | Amaltas Kitchen | ₹350 | Food, recorded | ₹350 |
| X1 | 20 · 16:20 | Own-account transfer | ₹500 | Excluded | ₹0 |
| P1 | 20 · 10:42 | Gulmohar Metro | ₹80 | Pending | ₹0 |
| E1 | 20 · 09:18 | Banyan Basket | ₹308 | Failed | ₹0 |
| F2 | 20 · 08:35 | Kadam Canteen | ₹300 | Food, recorded | ₹300 |

**Fixture assumption.** R1 precedes G1. Seed a confirmed ₹100 Banyan Basket grocery expense on 31 October outside the displayed period and link R1 to it. This preserves the mockup times without matching a future or failed purchase. With that link removed, R1 needs review and net spend becomes ₹1,808. No other November events are seeded.

| Assertion | Expected result |
|---|---|
| 16–22 Nov and November to date | ₹1,808 gross − ₹20 refund = **₹1,788** (178800 paise) |
| 22, 21 and 20 Nov | ₹850 + ₹638 + ₹300 = ₹1,788 |
| Food, Transport and Groceries | ₹900 + ₹600 + ₹288 = ₹1,788 |
| Decide later | N1 remains in Review. One unresolved alert, ₹1,788. |
| Mark as duplicate | N1 links to M1. Both records remain, no unresolved alert, ₹1,788. |
| Keep both expenses | Count N1 separately. Sunday ₹1,100, Food ₹1,150, week ₹2,038. |
| Undo either decision | Restore the original alert, status, count and ₹1,788. |
| Edit N1 to a distinct ₹200 expense and confirm both | Preview and commit ₹1,988. Never add the old ₹250 as well. |

## Savings and Local coach

Use **max(0, current cost − spending cap) × planned visits** for one named activity and month. Require nonnegative money and a positive whole visit count to set a plan. Allow zero visits to preview ₹0. If the cap meets or exceeds cost, show no projected reduction. Never imply a deposit or guarantee.

The fictional December draft uses M1 as a ₹250 example and explicit assumptions of a ₹200 cap and four planned visits. The ledger supplies only one confirmed café visit. Do not infer four historical visits or a habitual average. Without evidence, ask for assumptions. If a correction changes the example, refresh the draft with a notice and ask before changing a confirmed plan.

- Four visits give ₹50 × 4 = **₹200 potential savings**. Two give ₹100. A ₹225 cap over four visits also gives ₹100. Changing a draft leaves the ledger untouched.
- Local coach answers how spend was calculated, how the plan works and why review is needed using the same local values and bundled English/Hindi templates. Unsupported questions point to available choices.
- The first release says actual savings are unmeasured. Later, two confirmed visits costing ₹390 against a ₹400 cap could show “₹10 under your chosen cap.” Keep that comparison separate from the projection.

## Assistant contract

These are proposed internal relay operations. Check actual provider models, languages, limits, cost and retention before enabling them. Use one fixed purpose per request. Reject extra fields, arbitrary URLs, free-form chat, account identifiers, raw alerts, transaction lists and documents. Speech and selected text may themselves contain personal details. Explain that risk before approval.

| Android operation | Preview and allowed content | Result and guardrail |
|---|---|---|
| `POST /assistant/transcribe` · Saaras | User-recorded short clip, duration, format and selected language. Offer playback and discard. | Plain transcript → editable expense draft → explicit confirmation. Clear temporary audio on discard, completion or expiry. |
| `POST /assistant/explain` · Sarvam 105B | Language and one selected topic. Spend includes period, gross, refunds and net. Plan includes month, current cost, cap, visits and projection. Display every selected value. | Validate a structured explanation against the topic and allowed placeholders. Insert amounts locally. Reject unknown fields, invented numbers, commands and unsupported claims. Fall back to Local coach. |
| `POST /assistant/speak` · Bulbul | Exact selected passage from a displayed answer and language. Allow deselection and cancellation. | Validate bounded audio response, play with stop and retain readable text. Discard temporary playback data. |

For example, a December plan request may contain only the following application data. The approval sheet renders the amounts in rupees and shows the raw values on request.

```json
{
  "topic": "plan",
  "language": "en",
  "month": "2026-12",
  "currentPaise": 25000,
  "capPaise": 20000,
  "visits": 4,
  "potentialPaise": 20000
}
```

The relay uses a fixed instruction for the selected task and no additional ledger context. Disclose the relay and Sarvam processing, technical metadata and applicable retention before the first real-data send. Do not promise zero provider retention. Keep API keys server-side. Disable body, prompt, transcript and response logging throughout the relay. Retain only minimal operational status, timing and quota counters.

**Failure behavior.** Denial, cancellation and offline state keep the local workflow usable. Stop live calls on exhausted credits. Respect rate limits and show when another attempt is available. Require fresh approval for every retry. Reject malformed or stale responses and keep model output out of transaction mutations, calculations and plan confirmation. No paid upgrade as a fallback.

## Public demonstration

Use a visible **Fictional demo data** banner and a resettable replay. The browser sends only allowlisted scenario, action and language choices to a separate service. Rebuild results from server-owned fixtures in memory. Offer presets for both review outcomes and two or four visits. No login, microphone, personal fields, uploads, shared storage or relay access. Clearly label live responses, prerecorded examples and local fallback.

Keep two independent regression examples outside the main week.

- **Correction** — Move ₹250 from Groceries ₹1,150 to Dining ₹750. Resulting totals are ₹900 and ₹1,000 with Travel ₹550 unchanged. Net remains ₹2,450.
- **Receipt comparison, stretch** — If Document AI is available, extract two fictional receipts separately. Verify source lines, equivalent quantities, dates, taxes and fees. Flour ₹128 plus oil ₹160 costs ₹288. Alternative ₹112 + ₹150 + ₹10 travel costs ₹272, a potential ₹16 difference. At ₹30 travel the alternative costs ₹292. Withdraw the recommendation on missing evidence or higher cost.

## Test matrix

Minimum 40 fictional cases, with explicit inputs and expected state after each transition. Keep held-out parser examples separate from development samples.

| Family | Cases | Include |
|---|---:|---|
| Successful expenses and credits | 6 | Manual, alert, income and cross-period posting |
| Failed, pending and updates | 5 | Late success, repeated update, stale replay |
| Exact duplicates | 4 | Stable references and repeated delivery |
| Same amount, different purchases | 3 | Distinct references and similar merchants |
| Near matches | 3 | Both decisions and deferral, each with restart checks |
| Refunds and reversals | 5 | Partial, multiple, excess, unmatched and reversal |
| Transfers and top-ups | 3 | Own account, wallet, ambiguous recipient |
| Currency and formatting | 3 | Paise, Indian grouping, unsupported currency |
| Unknown merchants | 2 | Correction and Undo |
| OTP and unrelated messages | 3 | No retained records |
| Permission and lifecycle | 3 | Denial, pause, revocation |
| **Total** | **40** | |

Additionally test month boundaries, overflow, negative net periods, repeated taps, reset, invalid keys, bilingual rendering, approval expiry and provider failure. See [release checks](README.md#release-checks) for required evidence.
