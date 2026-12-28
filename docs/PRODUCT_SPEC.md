# PaisaPilot product specification

**What the app must do, and how it is tested**

[Build plan](README.md) · [Screen behavior](UI_UX_DESIGN.md) · [Research and source links](research-input.md)

## Product decision

For people who pay across several apps, the useful question is "What counted, and what could I change next month?" PaisaPilot answers it in three steps: capture a payment, clarify what it was, and save by changing one habit.

One Flutter app runs on Android and iOS. **The ledger, the calculations and everything personal stay on the phone.** The only thing that can ever be sent is a few generic words or choices from fixed lists, after the person approves the exact message. The app is complete without that.

The [research notes](research-input.md) cover axio, Fold and MyUPI, and PennyWise already does much of the on-device tracking well. The idea to test is whether showing the effect of a correction next to a spending decision helps people act. Avoid claims of complete coverage or of being the only one.

## Capture and storage

| Input | Platform | Accepted behavior | When unavailable or uncertain |
|---|---|---|---|
| Manual | Android, iOS | Amount and shop, with optional category and **Paid via**. | Validate on the phone. Allow undo. |
| Payment alert (experimental; fictional fixtures tested) | Android | A Kotlin `NotificationListenerService` passes on alerts only from apps the person selected. Explain Android's broad access before opening its settings. | Ignore passwords, offers, requests, balances and future debits. Pausing or revoking stops capture. Don't claim to fill the gap. |
| Statement | Android | A CSV or Excel file is read on the phone. A PDF or picture goes to Sarvam after approval. See [Statements](#statements). | Show every payment before adding it, and say how many lines couldn't be read. |
| Import on iPhone (planned) | iOS | A file the person picks. iOS does not allow reading other apps' notifications. | Show what was read before adding it. |
| Sample week | Browser | A fixed week and made-up alerts, read by the same parser. | Never mixed with real records. |

The alert text exists only while it is being read. If the wording is unclear, the entry is kept as unknown for the person to settle.

No SMS reader, bank credentials, scraped screens or contacts. Start with made-up alerts and name a payment app as supported only after testing it. Cash, other devices and missed alerts limit coverage. Label sums **recorded spend**.

### Local records

- **Entry** — ID, source, payment platform, time, shop name, amount in integer paise, type, status and an optional payment reference for matching. No alert text, account digits, payment address or balance.
- **Payment apps** — package and name of each manual-only [UPI app the person picked](upi-app-discovery.md) from their phone, such as a bank's. Kept in the encrypted settings as `payment_apps`. Picking one never lets its alerts be read.
- **Paid via** — PhonePe, Google Pay, Paytm, BHIM, Other UPI, Card, Cash, Bank transfer, Other or Unknown. An Other UPI entry can also keep the name of a UPI app on the phone in `payment_app`, such as a bank's. The encrypted entry’s `payment_platform` defaults to Unknown for missing or unrecognised values. It is independent of `source` (manual, alert or import). The person can change it later, or set it once for every payment from a screenshot or statement that doesn't name one. Undo preserves it. Reconciliation keeps the first known platform. Only exact allowlisted package IDs can supply it in the parser. A bank app's alert leaves it Unknown, because the bank can't say which UPI app paid.
- **Recorded name and edited name** — a bank's line is kept as recorded, and a readable name is worked out from it, such as “Mira Fern” from `UPI/MIRA FERN/ABCD/UPI`. A name or **Paid via** the person typed is kept beside what was recorded and wins on every screen. Matching still uses what was recorded, so editing an entry never makes the same payment count again.
- **Decisions** — stored on the entry they belong to: category, type, status, duplicate or separate, and whether it was a one-off.
- **Remembered shops** — a shop name and category, only if the person ticked the box. Never leaves the phone.
- **Plan** — shop, current cost, cap, planned visits, month, and whether the numbers came from recorded visits or were typed. A plan saved before that was recorded is marked unconfirmed.
- **Goal** — an optional name and a target in integer paise, with the dated amounts the person says they put aside. Those amounts are the only progress. They never change an entry or a total, and are never worked out from spending or an estimate. If one can't be read, keep the whole goal as it was stored and ask for a new one.
- **Language and setup** — English or one of ten Indian languages, and whether first-launch setup is new, started or done. A ledger without this field was saved by an older version. If anything was ever saved in it, it counts as done.

Everything above is in the encrypted ledger. The apps whose alerts are on and the pause switch are kept separately, in Android's private app storage, because the listener checks them before it reads a notification.

Totals, categories and review reasons are never stored. They are worked out from the entries after every change, so a correction or undo reaches every screen at once.

### Persistence and reset

SQLite3 Multiple Ciphers encrypts the ledger file with a random 256-bit key. The key is kept in Android Keystore-backed storage or the iOS Keychain, on this device only. Android backup and device transfer exclude the app's data. On iOS, the app marks the ledger folder and its files as excluded from backups and reads the setting back before it opens or saves the ledger. If that fails, the ledger isn't opened or changed. The iOS code and its native test are written but unverified, and no iPhone backup has been checked. Both platforms need testing on a phone before personal use.

If the key is missing or wrong, show no amounts, keep the file and explain. Erase only when asked, after a confirmation. Erasing removes the ledger, journal and key, and the app starts again from the welcome. It cannot recall words already sent.

## Accounting rules

Calculate with checked integer paise. Accept INR only, reject invalid or excessive precision and handle overflow before saving. Use Asia/Kolkata calendar boundaries, Monday through Sunday for Week and calendar months for Month. Include the start instant and exclude the next period's start. Format in Indian grouping. Use a fixed 22 November 2026 clock for the example.

| Situation | Decision |
|---|---|
| Successful, resolved expense | Include once on occurrence date. |
| Pending, failed or unknown status | Exclude. A later trusted success updates the same event once. Preserve user decisions on replay. |
| Same reliable reference or updated source event | Reconcile evidence, retaining one transaction. Conflicting fields require review. |
| Distinct reliable references of one kind, equal amounts | Keep distinct purchases. Amount alone never merges them. A UPI reference and a bank's own number don't show that there were two. |
| Same merchant, amount and close timing without a reliable reference | Keep the existing record counted. Put the candidate in Review with zero contribution. Reevaluate after editing. |
| Confirmed refund or reversal | A refund needs confirmation that the money arrived. Match an original reference first, even in a reused notification slot. Otherwise require one eligible purchase at the same known merchant. If either record has only a day, a purchase on that same day is eligible. The person can mark any recorded money in as a refund. Money in for exactly the amount of a counted purchase at the same named place in the last 30 days waits in Review, because banks word refunds like any other credit. It never changes the total by itself. Hold ambiguous matches and amounts the original cannot cover for review. Subtract on the refund posting date in the original category. Cap cumulative credits at the original expense, avoid duplicate reversal credit and flag unmatched or excess amounts. |
| Income, internal transfer or wallet top-up | Exclude from expenses. Review ambiguous person-to-person payments. |
| Unknown shop, settled expense | Count it once in Uncategorised and ask for a category. The person's choice wins, then a remembered shop, then the word list. |
| Unclear type or status | Keep it out of the total and in Review until the person decides. |
| Correction or Undo | Recompute everything at once. Undo restores the entry and any remembered shop. An assistant approval for that entry lapses. |

Use Food, Travel, Groceries, Shopping, Bills, Health, Education, Entertainment, Other and Uncategorised. The original artwork says Transport where the app says Travel. A category correction alone preserves net spend. If matched refunds exceed spending in a period, show a net credit with signed amounts and omit misleading proportional bars.

## Canonical week

The [sample week](../shared/golden/canonical_week.json) is the main test fixture, taken from the [Transactions design](design/PaisaPilot-Quiet-Ledger-Revised.png). Times are IST. Rows are newest first. A positive refund in the interface reduces spend in the contribution column.

| ID | Nov 2026 | Merchant or event | Amount | State | Contribution |
|---|---|---|---:|---|---:|
| N1 | 22 · 18:43 | Neem Café alert | ₹250 | Possible duplicate of M1 | ₹0 |
| M1 | 22 · 18:42 | Neem Café manual | ₹250 | Food, recorded | ₹250 |
| T1 | 22 · 09:10 | Gulmohar Metro | ₹600 | Travel, recorded | ₹600 |
| G1 | 21 · 19:30 | Banyan Basket | ₹308 | Groceries, recorded | ₹308 |
| R1 | 21 · 19:22 | Banyan Basket | +₹20 | Groceries, matched refund | −₹20 |
| F1 | 21 · 13:05 | Amaltas Kitchen | ₹350 | Food, recorded | ₹350 |
| X1 | 20 · 16:20 | Own-account transfer | ₹500 | Excluded | ₹0 |
| P1 | 20 · 10:42 | Gulmohar Metro | ₹80 | Pending | ₹0 |
| E1 | 20 · 09:18 | Banyan Basket | ₹308 | Failed | ₹0 |
| F2 | 20 · 08:35 | Kadam Canteen | ₹300 | Food, recorded | ₹300 |

**Fixture assumption.** R1 precedes G1. Seed a confirmed ₹100 Banyan Basket grocery expense on 31 October outside the displayed period and link R1 to it. This preserves the mockup times without matching a future or failed purchase. With that link removed, R1 needs review and net spend becomes ₹1,808. No other November events are seeded. The browser demo also loads three October visits to Neem Café from `earlier_visits`, so its savings idea has evidence. The accounting scenarios leave them out.

| Assertion | Expected result |
|---|---|
| 16–22 Nov and November to date | ₹1,808 gross − ₹20 refund = **₹1,788** (178800 paise) |
| 22, 21 and 20 Nov | ₹850 + ₹638 + ₹300 = ₹1,788 |
| Food, Travel and Groceries | ₹900 + ₹600 + ₹288 = ₹1,788 |
| Decide later | N1 remains in Review. One unresolved alert, ₹1,788. |
| Mark as duplicate | N1 links to M1. Both records remain, no unresolved alert, ₹1,788. |
| Keep both expenses | Count N1 separately. Sunday ₹1,100, Food ₹1,150, week ₹2,038. |
| Undo either decision | Restore the original alert, status, count and ₹1,788. |
| Add an unknown ₹120 purchase | Uncategorised ₹120, week ₹1,908, one more entry to review. |
| Confirm it as Education | Education ₹120, Uncategorised gone, week still ₹1,908. |
| Undo the confirmation | Back to Uncategorised ₹120 and in Review. |
| Add an unclear ₹400 payment | In Review, not counted. Counts only after "It was a purchase". |
| Edit N1 to a distinct ₹200 expense and confirm both (not built yet) | Preview and commit ₹1,988. Never add the old ₹250 as well. |

## Savings

Suggestions come from Food, Shopping and Entertainment only. Travel, groceries, bills, health and study are left out because they are harder to change.

| Rule | Detail |
|---|---|
| Evidence | A cap needs one named shop on at least **3 separate IST days** in the last 30, counting today. Payments on the same day are one visit. |
| What counts | Settled, counted purchases only. Held, duplicate, pending and failed records add nothing. Refunds come off first, and a fully refunded visit doesn't count. |
| One-offs | Left out if the shop's name is on the `durable` list, if the purchase cost more than three times the shop's middle price, or if the person marked it. Show the automatic reason on the entry and let the person override it. The person's choice always wins. One-offs still count as spending. |
| Cost | The average per visit day, rounded down. This keeps a projection at or below what the same cap would have saved on the recorded visits. |
| Cap | A fifth lower, in ₹10 steps. |
| Visits | The number of recorded visit days, never more. The screen says the estimate assumes the same number again. |
| Not enough | Show no cap and no amount. Name the shops and how many days each has so far. |
| What-if | The person can type a name, cost, cap and visits. The form starts empty and the result is labelled as their own numbers. Changing the cost or visits of a suggestion does the same. |
| Older plans | A plan saved by v0.1.0 may hold a guessed visit count. Show no estimate until the person sets the visits. |
| Ended plans | Once the plan's month is over in India, say it has ended and make no projection from it. |
| In the plan's month | Show the recorded visits, their average, and how that compares with the cost the plan started from and with the cap. Less than before still reads as less when it is over the cap. Use the same rules for refunds and one-offs. Only for a plan based on recorded visits. Say that it can't show why they changed, and never call it a saving. |
| Goal | Show how many months the estimate would take to cover what is left of the target, only if the money is put aside. Never show it as progress. |

Rank by visit days, then how recent the habit is, then the projection.

Use **max(0, current cost − spending cap) × planned visits** for one named activity and month. Require nonnegative money and a positive whole visit count to set a plan. Allow zero visits to preview ₹0. If the cap meets or exceeds cost, show no projected reduction. Never imply a deposit or guarantee.

The fictional December draft rests on four recorded café days: ₹240, ₹260 and ₹250 in October, and M1. They average ₹250, so the suggested cap is ₹200 and the estimate uses four visits. Without the October visits, the sample week alone gives no suggestion. A changed draft never touches a confirmed plan.

- Four visits give ₹50 × 4 = **₹200 potential savings**. Two give ₹100. A ₹225 cap over four visits also gives ₹100. Changing a draft leaves the ledger untouched.
- [Ask your money](#ask-your-money) uses the same evidence and the same estimate. It took the place of the planned Local coach.
- The first release says actual savings are unmeasured. Later, two confirmed visits costing ₹390 against a ₹400 cap could show “₹10 under your chosen cap.” Keep that comparison separate from the projection.

## Assistant contract

Each task has its own approval. The first suggests a category for a counted purchase that the phone's own rules can't place. The second suggests a [strategy](#strategy-questions), and the third answers [Ask your money](#ask-your-money). Two are [voice samples](#voice-samples) in the browser demo. The rest [find missed payments](#missed-payments) in screenshots and recordings.

| Step | Rule |
|---|---|
| Choose | Offline by default. In setup or Settings the person picks a [free trial, their own key or offline](#ways-to-reach-sarvam), as far as the build offers them. A build for testers takes an access code instead. Opening the app and switching between saved choices send nothing. |
| Choose words | Start empty. The person picks one to five distinct generic words from the [fixed list](../shared/purpose_hints.json). No free text, merchant matching or preselection. Local category rules still use the shop name on the device. |
| Preview | Show the complete request body, who receives it and what stays behind. Creating a preview sends nothing. |
| Approve | "Send once" permits one exact body. The HTTP client rejects invalid selections before dispatch. Switching to another way, going offline, erasing the key, changing the entry or reloading the ledger permanently expires the preview and any pending result, even after re-enabling or undo. |
| Gateway, unless the person uses their own key | Check the access code or trial pass before reading the message, then the words. Reserve the cost from the budget, or refuse. Refuse anything else without repeating it back. One call to Sarvam, no automatic retry. |
| Answer | Accept only the three fields below with known values. Never show text written by the model. |
| Confirm | Preselect a valid suggestion only if the person has not picked a category. Only Save category changes the ledger. |

```json
{"hints": ["mobile", "repair", "shop"]}
```

```json
{"category": "shopping", "reason": "ambiguous", "needs_review": true}
```

`category` is one of the ten categories. `reason` is `clear_purpose`, `likely_purpose`, `ambiguous` or `not_enough_information`. With the last two, `needs_review` must be set. The app then picks nothing, and says which category it may be if one was named. A clear or likely purpose fills in the category even with `needs_review` set, because the person always checks it before saving. Both sides check the same [contract cases](../shared/golden/classification_contract.json).

The gateway asks `sarvam-105b` for [strict structured output](https://docs.sarvam.ai/api/token-factory/chat-completions) with reasoning off. Its key stays on the server. It also has [access codes, free trials, rate limits and a spending cap](../gateway/README.md#limits), and refuses billed calls when it can't read what was spent. A [public copy](../gateway/README.md#the-public-gateway) serves the beta's free trial. Use fictional examples only.

**When it doesn't work.** Off, offline, out of credits, rate limited, slow, malformed or late: the entry stays in Review and the person picks. If a request may have arrived, say so. Trying again needs a new approval.

### Ways to reach Sarvam

| | Free trial | Own key |
|---|---|---|
| Starting | One request to the gateway, after a sheet that says so. It carries nothing about the person or phone | The key is typed in once and kept in secure storage. Nothing is sent, because Sarvam has no free way to check a key |
| Sending | To the gateway, with the pass | To `https://api.sarvam.ai/v2/chat/completions` only, with the key in one header. The address is a constant |
| Limits | 10 paid attempts through the end of the 30th calendar day after the issue date (IST). The app keeps the lowest remaining count reported during a session | One request for each approval, 20 or 45 seconds, and a fixed answer length. Sarvam sets the rest |
| Preview | Says it uses one free request and how many are left | Says Sarvam charges the person's account. The fixed instructions the app adds can be opened and read |
| Checks | Gateway, then app | App. Each request matches the same [examples](../shared/golden/sarvam_requests.json) as the gateway's |
| Ending | When none are left, offer the person's own key or offline in place of the Ask button. Send nothing more. A used-up pass can't be swapped for a new one in Settings. One that has expired, or that the gateway no longer knows, can be removed with **Disconnect** | **Erase key** cancels anything waiting and deletes it |

- **Going offline** keeps saved credentials in secure storage. **Erase everything** clears both slots even if the current build offers neither option. Switching trials off at the gateway suspends them. Re-enabling with the same store preserves usage and expiry.
- **Never mix them.** An approval names one way and can't be used for the other. The key never goes to the gateway, and the pass never goes to Sarvam.
- **Same rules for both.** Paying for it yourself doesn't change what a request may hold or how it's approved.
- **Don't identify people to stop reuse.** No account, phone details or fingerprint. The number of trials and the budget are the limits.

### Strategy questions

The person picks one general situation, one obstacle and one priority from the [shared lists](../shared/strategies.json). Those three codes are the whole request, so there are 75 possible messages.

```json
{"situation": "cafe_visits", "obstacle": "habit", "priority": "keep_enjoying"}
```

```json
{"steps": [
  {"strategy": "fixed_days", "reason": "handles_obstacle", "tradeoff": "less_flexible"},
  {"strategy": "set_cap", "reason": "fits_priority", "tradeoff": "less_choice"}
]}
```

- **Nothing comes from the ledger.** The choices start empty, are never suggested from spending and aren't saved.
- **Same approval as above.** Preview, **Send once**, one request, no retry. Switching, going offline or erasing the ledger ends an approval, and an answer that arrives later is dropped. Changing a choice drops it too.
- **Codes only.** Two or three different strategies that fit the situation, each with a listed reason and trade-off. The first step can't claim to support itself. Anything else is refused by the gateway and again by the app. Both use the same [contract cases](../shared/golden/strategy_contract.json).
- **Reasoning stays on.** Sarvam 105B skips reasoning when a response format is set, so none is sent and the checks above replace it. The model's reasoning is never returned, shown or logged.
- **No money.** The model gets no amounts and its answer has no place for one. All rupee figures come from the rules above.
- **Offline.** A built-in guide ranks the same strategies on the device and is labelled as not from Sarvam.

### Insights

A tab with the total for a week or month, the last six of them, and spending by payment app, category and place. All of it is worked out on the phone, from the same counted entries as Today. A period that isn't over is compared with the same number of days of the one before. For a month, one line adds up small payments that repeat: three or more of ₹100 or less at one place, after refunds.

### Ask your money

Five listed questions, opened from Insights. There is nowhere to type one.

| Question | What the phone answers | Can go to Sarvam |
|---|---|---|
| Where should I start? | The category that mostly repeats, or went up, or is largest | Yes |
| What went up? | A category at least a tenth above the same days before. Says so if there is nothing to compare with | Yes |
| What keeps coming back? | Places paid on 3 or more days in the last 30, without one-offs | Yes |
| What could help my goal? | The same estimate as Save, and how many months it would take if put aside | Yes, if a goal is set and not reached |
| How is my total worked out? | Purchases, less what came back, and what was left out | No |

The phone always answers first, offline and with exact amounts. The page also lists what could make the answer wrong: payments in Review, without a category, or not counted. Sarvam is optional and has its own approval.

```json
{"question": "start", "spending": [
  {"category": "food", "share": 40, "trend": "up", "repeats": "most", "one_off": "none"},
  {"category": "shopping", "share": 30, "trend": "up", "repeats": "none", "one_off": "most"}
], "facts": [{"fact": "fixed", "share": 20}, {"fact": "waiting", "share": 10}]}
```

```json
{"focus": "food", "finding": "repeats", "evidence": ["food", "waiting"], "steps": ["fewer_times", "fixed_days"]}
```

- **This is the one request worked out from the ledger.** Shares are rounded to the nearest 5%. Only Food, Travel, Groceries, Shopping and Entertainment are named. Bills, health, study, Other and anything the person leaves alone are one share, `fixed`. The other facts are `unsorted`, `waiting`, `refunded` and `goal`. It has no field for an amount, shop, payment app, place, date or goal name.
- **Same approval as above.** Preview, **Send once**, one request, no retry. An answer is dropped if the person picks another question or changes a payment, a choice or the assistant meanwhile.
- **Codes only.** The finding has to be true of what was sent and fit the question. The evidence is one to three of the things that were sent, with the category it picked among them. Two different steps must fit the category. Or the answer is `not_enough`, with no category and no steps. Anything else is refused by the gateway and again by the app. Both use the same [contract cases](../shared/golden/coach_contract.json).
- **Amounts are the phone's.** Sarvam's answer has no place for one, so the app looks each up in the ledger.
- **Older versions.** v0.4.1 to v0.4.4 ask **Where should you start?** through `/v1/insights`, with [its own contract cases](../shared/golden/insight_contract.json). That request names every category that was spent on, health included. The gateway keeps answering it.

### Statements

- **CSV and Excel stay on the phone.** The app finds the columns by their headings, skips the bank's own lines at the top and shows what it found. These files never join the queue that can go to Sarvam. At most 300 payments are shown from one file, the newest. The `.xls` format from before 2007 isn't read, and the page asks for CSV or `.xlsx` instead.
- **PDFs use the same path as screenshots,** with the same preview and approval.
- **Passwords.** The person types the password once. The phone unlocks the file in memory, then drops the password. It's never saved, logged or sent. A PDF needs Android 15 or later, because Android's own reader opens it. An unlocked copy of a PDF waits like a shared screenshot does, and leaves the phone only after **Send once**. An Excel file has to use the kind of lock Excel has made since 2010. A wrong password says so and changes nothing.
- **What isn't clear isn't guessed.** A line whose amount or day can't be read is left out, and the page says how many there were. Balances and totals aren't payments. A card statement counts a purchase up and a bank account counts it down, so the app looks at all the signs together. If they don't say which way the money went, the payment waits in Review.
- **A reference has to be the payment's own.** Banks also print phone, account and loan numbers, and give a charge the number of its payment. A number that several payments share is dropped, so they stay separate. If two numbers could be the reference, neither is used.
- **Adding the same statement again counts nothing twice.** The same day, amount and name on a later statement is the same payment, as often as the first statement had it. If the person corrected a payment, the entry also keeps what the statement said, so the line is still recognised.

### Missed payments

Added after v0.3.1. Three ways to add a payment that no alert caught: share or choose screenshots, say what was spent, or type it.

- **Approval.** Previewed and sent with **Send once**, like everything else. One approval covers a recording and, if its switch is on, reading the list back. Pairs sent for comparison need their own.
- **Screenshots.** Up to 10 files in one request, PNG, JPEG or PDF. One image is read as a receipt and several as a payment list, with a switch for a single image. They wait in the app's private storage, are deleted once read and never kept beyond 7 days. Offline, they keep waiting and the person can type instead.
- **Dates.** "Yesterday" counts from the day the screenshot was made, taken from its file name or date. If neither says, the day it was added is used and the screen says that it's a guess. The person can change that day and the rows move, except those whose own day they changed. A year other than this one is always shown.
- **Recordings.** Up to 30 seconds, kept in memory. If Sarvam returns no usable list, the person corrects the words and the phone finds the amounts.
- **Nothing uncertain is counted.** An amount or date Sarvam scored below 0.8, a missing score, a refund and an unclear status all need a tick. Rows added without one wait in Review. A date scored lower is trusted only if Sarvam also returned it in a normalised form that matches. Failed and pending payments are left out. Money in that may already be recorded starts unticked, because Review only asks about spending.
- **Matching.** Rules on the phone go first: the same reference is the same payment, and so is the same amount within 10 minutes under a similar name. A payment matches one row at most, however many records it has. Two references prove two payments only if they are the same kind of number, because UPI, the app and the bank each have their own. If one side has no time, the same amount on the same day is a question, unless payment apps wrote both names and those differ. A match adds its source to the known entry instead of a second record. Unclear pairs can go to Sarvam Prism, after approval. A score of 0.9 or more merges them, and undo separates them. Anything else waits in Review.
- **Corrections.** The name and Paid via of any payment can be edited. The amount and day can too, unless a payment alert or more than one record gave them. The type of any payment can be changed, for example to a transfer. One that came from a file or recording can also be removed.
- **Coverage.** Today shows how much of the day's spending came from alerts, screenshots, voice and typing. An optional balance check shows how much moved that the ledger doesn't explain. It never creates an entry. Cash and cards stay out of it.

### Voice samples

Only the browser demo has these. The [shared list](../shared/voice/voice.json) holds three made-up recordings and two prepared passages, and a request is the code for one of them.

```json
{"sample": "metro_hindi"}
```

```json
{"transcript": "I paid ₹60 in Gulmohar Metro."}
```

- **No way in for private content.** These two requests have no field for a recording, a file or text. The gateway sends Sarvam its own copy, and the send sheet shows those words before approval.
- **Same approval as above.** Preview, **Send once**, one request, no retry. An answer is dropped if the choice changes or the assistant is turned off.
- **A transcript is not an entry.** It must be one short line. The app then needs a word such as “paid”, exactly one rupee amount up to ₹5,000, no other number, and exactly one of six made-up places. Negations and refunds are refused. Both sides use the same [contract cases](../shared/golden/voice_contract.json).
- **The person decides.** A clear expense opens the normal form, filled in. Nothing is recorded until they save it, and Undo works as usual.
- **Read-aloud is fixed.** Bulbul reads a prepared passage in a stock voice. The answer must be a single MP3 under 2 MB. It plays only when asked, and leaving the page stops it. No voice is cloned.
- **Offline.** A typed version of each sample goes through the same parser, and each passage has a saved recording. Neither is presented as a live answer.

## Public demonstration

The browser demo runs the phone app from its first launch, on a fixed date and in memory. The sample week is optional, and sample alerts run through the real capture code and parser. After the week, it can skip once to 13 December, with [later sample payments](../shared/golden/followup_fortnight.json). It has no login, microphone, uploads or storage. **Find missed payments** in its menu shows saved examples only.

A second page, `/live/`, is for judges. It uses the real gateway. Anyone can have its made-up samples read live, within a small shared budget. An image of someone's own, the microphone and Prism need an access code. It keeps everything in memory. It offers no free trial, because the few there are belong to the app and every reload would lose one.

Three things in it are pretend, and each is labelled where it appears:

- **The phone.** Its UPI apps and notification access are made up. The browser is never asked for a permission, and the demo says that only the Android app can read alerts.
- **Sarvam and the gateway.** The free trial and own-key choices work, but prepared examples answer. They are never called Sarvam's answers. No request leaves the page and no real trial is used.
- **The key.** There is no box to type one in, so nobody can paste a real key into a public page.

A build with a gateway address, for use on your own computer, connects with an access code instead and gets live answers.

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
