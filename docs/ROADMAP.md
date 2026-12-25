# PaisaPilot roadmap

**From the first Android beta to submission · 26–29 December 2026**

[Build plan](README.md) · [Product rules](PRODUCT_SPEC.md) · [Main README](../README.md)

The official event lists 30 December as the submission closing date. Our internal target is to submit by the evening of 29 December; confirm the final instructions on Discord. Items are ticked only when they have been run.

## Where things stand on 25 December

| Area | Done | Not done |
|---|---|---|
| Android | [v0.1.0 beta APK](../README.md#android-beta-v010) signed, checksum-verified and fresh-installed on a physical Moto Edge 70; app launch checked | Saving and reopening a ledger on a phone |
| Payment alerts | PhonePe, Google Pay, Paytm and BHIM, only with consent. Tested with made-up alerts | Any alert from a real payment or bank app |
| UPI app discovery | Add expense lists UPI apps found on the phone, beside the general payment methods. Extra bank apps are manual only | Checks against real bank apps |
| Sarvam | One integration, Sarvam 105B. Three made-up word sets passed through a gateway on our own machine | Saaras, Bulbul and a gateway that's safe to put online. The APK and web demo have no gateway |
| iOS | Shared Flutter code | Any build or device run |
| Tests | 469 Flutter and 45 Kotlin tests pass locally. CI and Pages pass on the merged main commit, and the combined site check passes | Device tests in CI |

## Rules for every day

- **Real spending stays on the phone.** No phone data goes to a language model, and there is no central database.
- **Tests use made-up payments.** So do screenshots, recordings and the demo video.
- **Sarvam gets sample content only.** That means approved words from the fixed list, prepared audio and prepared text.
- **Claims follow evidence.** A feature is called working only after it has been run, and the notes say where.

## 26 Dec · Privacy and quality on a real phone

- [x] Launch the v0.1.0 signed APK after fresh installation on a physical Moto Edge 70 (25 December)
- [ ] Save made-up entries, restart the phone and read them back. Confirm the ledger file has no readable text
- [ ] Check consent, pause and revoke for payment alerts, using a safe made-up test alert and no real payment
- [ ] Confirm the app makes no network requests from launch to savings plan
- [ ] Run the [UPI discovery checks](upi-app-discovery.md#checks-to-run)
- [ ] Go through setup, goals and Add expense with TalkBack and 200% text. Ask a Hindi reader to review the Hindi
- [ ] Fix what fails and list what wasn't tested

## 27 Dec · Savings analysis that stays on the phone

- [ ] Find repeated habits in the person's own ledger and suggest one realistic cap
- [ ] Show how each figure was worked out, with plain arithmetic and no language model
- [ ] Show progress toward a savings goal
- [ ] Say when there isn't enough data, and keep every figure labelled as an estimate
- [ ] Test it on made-up ledgers, including refunds, duplicates and quiet weeks

## 28 Dec · Saaras and Bulbul, with sample content only

- [ ] Saaras turns a prepared sample recording into an expense draft that can be edited
- [ ] Bulbul reads a prepared passage aloud
- [ ] Make real calls through the local gateway, then record the results and limits as we did for [Sarvam 105B](../README.md#live-sarvam-evidence-25-december-2026)
- [ ] Until those calls pass, keep both labelled as planned

## 29 Dec · Finish and submit

- [ ] iOS build and local file import, only if feasible without a paid developer account. No App Store release is planned
- [ ] Run the [release checks](README.md#release-checks)
- [ ] Final APK, checksum and release notes
- [ ] Follow the setup steps from a clean clone
- [ ] Record the demo video with made-up data
- [ ] Submit by the evening of 29 December, after checking official instructions

## Not in this plan

Entry editing, Hindi on the remaining screens, Document AI on a sample receipt and a hosted gateway wait until the work above is done. A hosted gateway also needs [caller checks, rate limits and a spending quota](../gateway/README.md#before-putting-it-online) first.
