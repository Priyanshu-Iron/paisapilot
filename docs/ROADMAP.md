# PaisaPilot roadmap

**From the first Android beta to submission · 26–29 December 2026**

[Build plan](README.md) · [Product rules](PRODUCT_SPEC.md) · [Main README](../README.md)

The official event lists 30 December as the submission closing date. Our internal target is to submit by the evening of 29 December; confirm the final instructions on Discord. Items are ticked only when they have been run.

## Where things stand on 26 December

| Area | Done | Not done |
|---|---|---|
| Android | [v0.2.0 beta APK](../README.md#android-beta-v020) signed with the v0.1.0 key, published and checksum-verified. v0.1.0 was fresh-installed and launched on a physical Moto Edge 70 | Updating a phone to v0.2.0. Saving and reopening a ledger on a phone |
| Payment alerts | PhonePe, Google Pay, Paytm and BHIM, only with consent. Tested with made-up alerts | Any alert from a real payment or bank app |
| UPI app discovery | Add expense lists UPI apps found on the phone, beside the general payment methods. Extra bank apps are manual only | Checks against real bank apps |
| Savings | Caps only from habits on three or more separate days, after refunds and duplicates. One-offs left out. Tested on made-up ledgers | Any check on a phone. The fix is in the v0.2.0 APK |
| Sarvam | Three products, all answering live through a gateway on our own machine. Sarvam 105B suggests a category for generic words and a [strategy for a generic situation](../README.md#live-strategy-evidence-26-december-2026). [Saaras and Bulbul](../README.md#live-voice-evidence-26-december-2026) work with bundled samples in the browser demo | A gateway online, and an APK that can use Sarvam. The phone app offers a free trial, a person's own key or offline, and the gateway's caps survive restarts. All of it is [checked on a computer](../README.md#live-trial-and-own-key-evidence-26-december-2026) only |
| iOS | Shared Flutter code | Any build or device run |
| Tests | 690 Flutter, 382 gateway and 46 Kotlin tests pass locally | Device tests in CI |

## Rules for every day

- **Real spending stays on the phone.** No phone data goes to a language model, and there is no central database.
- **Tests use made-up payments.** So do screenshots, recordings and the demo video.
- **Sarvam gets sample content only.** That means approved words and choices from fixed lists, prepared audio and prepared text.
- **Claims follow evidence.** A feature is called working only after it has been run, and the notes say where.

## 26 Dec · Privacy and quality on a real phone

- [x] Launch the v0.1.0 signed APK after fresh installation on a physical Moto Edge 70 (25 December)
- [x] Publish the v0.2.0 signed APK with the new savings estimates (26 December)
- [ ] Update the Moto Edge 70 from v0.1.0 to v0.2.0 and launch it
- [ ] Save made-up entries, restart the phone and read them back. Confirm the ledger file has no readable text
- [ ] Check consent, pause and revoke for payment alerts, using a safe made-up test alert and no real payment
- [x] Remove the internet permission from release builds, so Android blocks every connection. Checked in the v0.2.0 APK
- [ ] Confirm on a phone that the app makes no network requests from launch to savings plan
- [ ] Run the [UPI discovery checks](upi-app-discovery.md#checks-to-run)
- [ ] Go through setup, goals and Add expense with TalkBack and 200% text. Ask a Hindi reader to review the Hindi
- [ ] Fix what fails and list what wasn't tested

## Added on 26 Dec · Optional Sarvam for the phone app

- [x] Settings to connect with an access code, switch on, check and disconnect. Off by default, with the reason shown when it can't be used
- [x] Gateway access codes that expire, rate limits, and a budget reserved before each call and kept across restarts
- [x] Refuse billed calls when the budget store is missing, wiped or unreachable
- [x] Internet permission only in a release that is given an https gateway. Checked in two release builds that weren't published
- [x] One real 105B plan through the phone app's own code and the local gateway
- [x] A choice of free trial, own Sarvam key or offline, in setup and Settings, with 10 requests for each trial counted by the gateway
- [x] Trials off by default, with a fixed number of them and the same budget. Tested for reuse, restarts, 40 calls at once and lost counters, on SQLite and Postgres
- [x] Own keys kept in secure storage and sent only to Sarvam. Each request matches the gateway's
- [x] One real call each way through the phone app's own code, [with results and limits](../README.md#live-trial-and-own-key-evidence-26-december-2026)
- [ ] **Owner:** set up the [free Render service](../gateway/README.md#putting-it-online), prepare its budget, and confirm that the total survives a restart before relying on it
- [ ] **Owner:** choose a budget and number of trials, then [turn on the trial](../gateway/README.md#turning-on-the-free-trial) and confirm its count survives a restart there
- [ ] Try a build with only the own-key choice on a phone. It doesn't need the gateway
- [ ] Build an APK with the gateway's address, sign it with the release key, and try all three choices on a phone before publishing it
- [ ] Ask a Hindi reader to review the new Settings and setup text
- [ ] Check Sarvam's 105B price in January, when the introductory price may end

## 27 Dec · Savings analysis that stays on the phone

Done on 26 December, a day early.

- [x] Find repeated habits in the person's own ledger and suggest one realistic cap
- [x] Show how each figure was worked out, with plain arithmetic and no language model
- [x] Show how long an estimate would take to reach a savings goal
- [ ] Track real progress toward a goal. The app can't know what was put aside, so this needs the person to say
- [x] Say when there isn't enough data, and keep every figure labelled as an estimate
- [x] Test it on made-up ledgers, including refunds, duplicates, one-offs and month boundaries
- [x] Ask Sarvam 105B for a strategy from three generic choices, with an offline guide and no ledger data
- [ ] Try both on a phone

## 28 Dec · Saaras and Bulbul, with sample content only

Done on 26 December, two days early.

- [x] Saaras turns a prepared sample recording into an expense draft that can be edited
- [x] Bulbul reads a prepared passage aloud, in English and Hindi
- [x] Real calls through the local gateway and from the browser demo, with [results and limits recorded](../README.md#live-voice-evidence-26-december-2026)
- [x] Typed samples and saved recordings for when there's no gateway, labelled as not live
- [ ] Ask a Hindi speaker to check the Hindi sample and passage
- [ ] Try both pages with a real screen reader. Labels, contrast, tap targets and 200% text are covered by tests

## 29 Dec · Finish and submit

- [ ] iOS build and local file import, only if feasible without a paid developer account. No App Store release is planned
- [ ] Run the [release checks](README.md#release-checks)
- [ ] Final APK, checksum and release notes
- [ ] Follow the setup steps from a clean clone
- [ ] Record the demo video with made-up data
- [ ] Submit by the evening of 29 December, after checking official instructions

## Not in this plan

Entry editing, Hindi on the remaining screens, Document AI on a sample receipt and voice in the phone app wait until the work above is done.
