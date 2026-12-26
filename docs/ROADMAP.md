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
| Sarvam | Three products, all answering live through a gateway on our own machine. Sarvam 105B suggests a category for generic words and a [strategy for a generic situation](../README.md#live-strategy-evidence-26-december-2026). [Saaras and Bulbul](../README.md#live-voice-evidence-26-december-2026) work with bundled samples in the browser demo | A gateway that's safe to put online. The APK and public web demo have no gateway |
| iOS | Shared Flutter code | Any build or device run |
| Tests | 558 Flutter and 190 gateway tests pass locally. The 45 Kotlin tests are unchanged and run in CI | Device tests in CI |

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

Entry editing, Hindi on the remaining screens, Document AI on a sample receipt and a hosted gateway wait until the work above is done. A hosted gateway also needs [caller checks, rate limits and a spending quota](../gateway/README.md#before-putting-it-online) first.
