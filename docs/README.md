# PaisaPilot build plan

**Save More Money · 25–29 December 2026**

Build the [seven Quiet Ledger screens](design/PaisaPilot-Quiet-Ledger-Revised.png) and the [optional AI assistant](design/PaisaPilot-AI-Assistant-Opt-in.png) as one Android experience. A person can add an expense, settle a possible duplicate, change a spending cap and understand the result in English or Hindi, even in airplane mode. They can also choose to send one recording, one spending summary or selected text to Sarvam.

[Screen specifications](UI_UX_DESIGN.md) · [Product rules and test data](PRODUCT_SPEC.md) · [Wireframe](design/PaisaPilot-Wireframe.png) · [Research history](research-input.md)

## What to build first

The first end-to-end test starts with a ₹250 manual expense and a similar alert a minute later. The user sees **₹1,788 recorded**, previews **₹2,038** if both count, keeps one and tests a **₹200 December plan**. Changing four visits to two immediately changes the projection to **₹100**. Local coach explains the arithmetic. AI assistant offers to explain only the selection the user approves.

| Priority | Deliverable | Evidence of completion |
|---|---|---|
| P0 · Local journey | 01–07, manual editor, settings, encrypted persistence, corrections and Undo, bilingual copy | Complete the test above offline using fictional data. Restart and recover the decision and plan. |
| P0 · AI assistant | 08 with approval preview, a live 105B explanation from Android on a fictional summary, cancel and local fallback | Capture a successful validated response and prove zero requests on cancel. A sample response alone does not pass. |
| P0 · Judge access | Separate mobile web replay of the same example and a controlled live explanation | A judge can reproduce the totals without installing Android, granting permissions or supplying data. |
| P1 · Complete the design | Saaras voice draft, Bulbul playback, selected-source notification listener on a test device | Verify each independently. Label unavailable features and keep manual entry and readable text available. |
| P2 · After the core passes | Active-plan comparison, fictional receipt comparison with Document AI, reviewed Mayura translations of fixed education copy | Demonstrate only tested capabilities. Preserve the main plan as the single savings action. |

**Scope limits.** No central ledger, bank linking, payment initiation, balance estimates, SMS collection, automatic cancellations, sync, public uploads, ads or personal analytics. Use fictional data for development, judging and recordings. A real-data pilot is a separate decision after the privacy checks below.

## Architecture and build order

Proposed directories below describe work after kickoff. Only planning material exists today.

| Location | Responsibility | Depends on |
|---|---|---|
| `fixtures/` | Versioned fictional events, decisions, plans, expected results and bilingual examples | [Canonical week](PRODUCT_SPEC.md#canonical-week) |
| `android/domain/` | Kotlin values in integer paise, reconciliation, period summaries, plan maths, evidence for Local coach | Fixture tests, no Android or network dependencies |
| `android/data/` | Room, encrypted SQLite, Keystore, atomic edits and local preferences | Domain interfaces and encryption feasibility test |
| `android/capture/` | Manual input and optional NotificationListenerService, transient normalization | Selected sources, access state and local repository |
| `android/app/` | Compose navigation, ViewModels, observable screen state, bilingual resources and accessibility | Domain, data and optional feature adapters |
| `android/assistant/` | Recording, previews, one-use approval, HTTPS client and result validation | A user-selected snapshot. No database handle or notification feed |
| `services/assistant/` | Restricted FastAPI/Pydantic relay for three typed Android operations, server-held credentials | Access control, limits and provider adapters |
| `demo/` | Isolated browser replay and fixture-only FastAPI service, Python reference calculations | Public fixtures and separately configured provider access |
| `tests/` | Cross-platform expected outputs, integration, consent and release checks | Reproducible builds and test doubles |

### Local path

1. Establish the fixture and pure Kotlin calculations before drawing totals. Run the same expected values against Python. Use fixed IST dates for replay and the selected real calendar period in ordinary use.
2. Create encrypted storage and exercise unlock, restart and reset with fictional records. Write normalized events, reconciliation decisions and corrections atomically. Recompute all affected views from the same committed state.
3. Build manual entry first. Route reviewed voice drafts through that editor. Feed selected test alerts through the same reconciliation rules. Keep raw alert text out of storage and the assistant.
4. Bind Today, Transactions, Review, Save plan and Local coach to one local source of truth. Preview decisions without committing. Recalculate on edits and Undo. Keep unsaved plan changes separate from the active plan.

### Optional cloud path

The assistant-enabled Android build needs network access. Keep network code in the assistant adapter. Opening the app, choosing notifications, editing a plan, reading Local coach or expanding an AI card must generate **zero requests**. No background sends, remote configuration, automatic retries or queued offline uploads.

1. The user chooses a task. Prepare a bounded snapshot in memory. Show the exact content, language, purpose, relay and Sarvam destination, including a playable preview for audio.
2. Bind one approval to that operation and snapshot. If the content, language, period or underlying calculation changes, require a new preview. Cancel, lock or leave before sending to discard approval.
3. On **Send once**, send only the approved input and required protocol fields over HTTPS to the restricted relay. Enforce short-lived access, per-operation schemas, quotas, size limits and timeouts. Keep provider credentials on the server. No public access to arbitrary assistant requests.
4. Validate the response against the [operation contract](PRODUCT_SPEC.md#assistant-contract). Show it only for the matching selection. Discard stale results. A transcript needs a second, explicit save. Playback requires its own approval.
5. On failure, return to the local alternative. Show when a request may already have reached the provider. A retry starts at preview. Clearing local data cannot recall sent content.

**Deployment decision.** Start with a restricted test relay and short-lived test access for fictional scenarios. Keep the public demo on a separate deployment with its own credentials, routes and quotas. It accepts fixture choices only and cannot forward requests to the Android relay. Verify production access controls, retention and disclosure before enabling personal use.

## Five-day delivery schedule

The event closes at 12 AM IST on 30 December, so 29 December is the last full day. Use it for final checks and submission. Dates follow the [recorded event brief](research-input.md). Confirm the official cutoff, deliverables, credits, permitted models and repository requirements at kickoff.

### 25 Dec · Prove the dependencies

- [ ] Check repository state and agree on a project-specific Android and Python environment. Keep existing tools from other projects untouched. Ignore local secrets, signing material, build products and test captures.
- [ ] Recheck the earlier inventory of JDK 21, SDK 36, cached Gradle 9.6.0, Python 3.12 and uv. Select compatible Kotlin, Compose, Room and encryption versions. Locate an emulator or dedicated device.
- [ ] Define the ten-row week, decision variants and expected paise outputs. Run Kotlin and Python tests. Start the wider 40-case suite.
- [ ] Time-box Android feasibility to half a day. Install a minimal build and prove encrypted write → restart → read. In parallel with planning the UI, test one authorized 105B call with a fictional summary through the relay.

**Exit** — Record build, device, encryption and provider results separately. If native work is blocked, preserve the browser replay path. Keep any unverified storage on fictional data only.

### 26 Dec · Capture and correct

- [ ] Build the theme, English and Hindi resources, 01 Welcome and 02 Capture choice. Make manual setup work with no permissions. Add the shared expense editor and capture controls.
- [ ] Build 03 Today, 04 Transactions and 05 Review. Implement period changes, search, filters, daily totals, refund matching, duplicate previews, correction and Undo.
- [ ] Replay fictional events through the parser. Add selected-source listener tests when a device is ready. Build the browser replay from the same fixtures.

**Exit** — Produce ₹850, ₹638 and ₹300 daily totals. Verify both review outcomes, Decide later, Undo, search and restart. Identify the source as replay or actual test notification.

### 27 Dec · Save, explain and approve

- [ ] Build 06 Save plan and 07 Local coach. Connect the Today shortcut and test all three controls, plan confirmation, changes and removal offline.
- [ ] Build 08 AI assistant, the approval sheet and 105B path end to end. Validate structured responses and reject unsupported claims. Add a separate fixture-only explanation to the judge demo.
- [ ] Exercise cancellation, changed selections, stale replies, quota failure and offline fallback with a recording test server using fictional inputs.

**Exit** — Demonstrate ₹200 → ₹100 locally. Show what 105B receives and a verified explanation. Confirm no call when approval is declined.

### 28 Dec · Voice, listening and capture

- [ ] Implement Saaras recording, local preview, discard, approval, editable transcript and manual confirmation. Test denied microphone access.
- [ ] Implement independent Bulbul text selection, approval, play, stop and text fallback. Check English and Hindi with at least five Hindi/Hinglish examples across the assistant.
- [ ] Finish listener pause, revoke and reconnect tests. Complete Settings, erase and invalid-key recovery. Add optional demo features only after P0 passes.

**Exit** — One voice draft produces at most one confirmed record. No automatic forwarding between services. Document which products returned real results.

### 29 Dec · Freeze and verify

- [ ] Freeze scope. Run the release checks below, lint, dependency and secret review. Compare the eight screens against the PNGs at ordinary and enlarged type.
- [ ] Rehearse the fictional walkthrough on a clean install and browser. Measure response time, usage, fallback and actual test results. Prepare a short recording, setup instructions and limitations.
- [ ] If deployment is authorized, verify public demo isolation and links from a fresh session. Keep restricted relay details and secrets out of the public artifacts.

**Exit** — Record pass, fail or untested for every gate. Remove unsafe paths from the build and disclose any missing scope.

### 29 Dec, evening · Submit

- [ ] Recheck the final event instructions and deadline. Distinguish progress updates from final submission.
- [ ] Verify repository visibility, license, reproducible commands, screenshots, demo URL, language coverage and actual integrations. Use genuine commits and measured evidence throughout the event.
- [ ] Complete authorized publication and submission for Save More Money before the confirmed cutoff. Retain the submission receipt.

## Release checks

| Area | Test and evidence required |
|---|---|
| Ledger | Run the [test matrix](PRODUCT_SPEC.md#test-matrix) on both engines. Compare exact paise, included IDs, review states and category totals after each action. |
| Device privacy | Inspect packaged permissions and dependencies. Search database, journals, backups, transfer files, logs, recents and temporary audio for fictional sentinel data. Exercise reset, missing keys and permission loss. |
| Network | Observe traffic from cold start through the full local journey, denied permissions, canceled previews and offline reconnection. Expect zero app requests. For each approved send, compare destination, count and payload against the preview. |
| Relay | Reject expired access, unknown fields, excessive inputs and unexpected content types. Check proxy, application and error logs for payloads or credentials. Test malformed replies, timeout and quota exhaustion. |
| Public demo | Reject unknown IDs, arbitrary prompts, uploads, URLs and extra fields. Verify no native storage or restricted relay access. Display live, example or fallback status accurately. |
| Accessibility | Run the [screen checks](UI_UX_DESIGN.md#acceptance-walkthrough) in both languages with TalkBack and keyboard navigation where applicable. Record observed issues and sample size. |
| Evidence | Report held-out parser precision/recall, category accuracy and unknown rate with denominators. Report tested devices, integration successes, latency and credit use. Mark unmeasured items explicitly. |

**Cut order if time runs short.** Drop receipt and translation experiments, then active-plan comparisons, then unverified voice, listening or listener paths. Preserve manual entry, review, deterministic plans, Local coach and consent. If Android is blocked, present the fictional web replay as a partial result. If live calls fail, label fallback and report the integration target as unmet. Never substitute plaintext storage or silent uploads.

## Three-minute judge walkthrough

| Time | Demonstration |
|---|---|
| 0:00–0:30 | Show the fictional label, select a language, take the manual path and replay the week. |
| 0:30–1:10 | Explain the refund and excluded alert. Preview both totals, mark the duplicate and show Undo. |
| 1:10–1:50 | Set the café cap, halve visits and open the local explanation. Show that the maths works offline. |
| 1:50–2:35 | Preview and cancel a summary, then explicitly approve the fictional example. Show the live status and validated wording. Use a tested voice path if available. |
| 2:35–3:00 | Distinguish phone storage, approved cloud content and fixture replay. Show limitations and the test report. |
