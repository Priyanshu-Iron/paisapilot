# PaisaPilot roadmap

**From the first Android beta to submission · 26–29 December 2026**

[Build plan](README.md) · [Product rules](PRODUCT_SPEC.md) · [Main README](../README.md)

The official event lists 30 December as the submission closing date. Our internal target is to submit by the evening of 29 December; confirm the final instructions on Discord. Items are ticked only when they have been run.

## Where things stand on 29 December

| Area | Done | Not done |
|---|---|---|
| Android | [v0.6.0 beta APK](../README.md#android-beta-v060) signed with the same key as the sixteen before it. v0.4.4 was tested on a physical Moto Edge 70, and so was a test build with the changes of v0.5.5 | The released v0.6.0 on a phone. A ledger after a phone restart. The refund fixes of v0.4.4 on a phone |
| Payment alerts | PhonePe, Google Pay, Paytm and BHIM, only with consent. Six bank apps come with v0.4.0, each with its own consent. Since v0.3.1, opposite payments stay separate, unclear ones wait for review and the type can be changed. Tested with made-up alerts, and [on a phone](../README.md#on-a-real-phone-26-december-2026) with a copy of the Kotak811 alert that v0.3.1 missed. Since v0.5.1 a notification can ask what an unclear payment was for, tried on an emulator | Pause and revoke on a phone. How each bank and payment app words its alerts |
| UPI app discovery | Add expense lists UPI apps found on the phone, beside the general payment methods. Apps without an alert reader are manual only | Checks against real bank apps |
| Statements | CSV and Excel read on the phone, PDFs through Document AI after approval, both also with a password. [Tried on a phone](../README.md#v041-on-a-real-phone-27-december-2026) with made-up files | Any real statement |
| Insights | Spending by payment app, by category and over time, worked out on the phone. [Ask your money](../README.md#ask-your-money) answers five questions there, and can ask Sarvam about four of them. In the APK since v0.4.5. The real Sarvam [answered one](../README.md#live-ask-your-money-evidence-28-december-2026) from a computer | Ask your money on a phone |
| Savings | One change a week, from habits in the last four weeks, with a review against those weeks. It replaces the monthly caps. In the APK since v0.5.0. Tested on made-up ledgers | Trying it on a phone |
| Sarvam | Six products, all of which have answered live. Sarvam 105B suggests a category for generic words and a [strategy for a generic situation](../README.md#live-strategy-evidence-26-december-2026). Document AI, Dictate, Bulbul and Prism [find missed payments](../README.md#live-missed-payment-evidence-26-december-2026). [Saaras and Bulbul](../README.md#live-voice-evidence-26-december-2026) work with bundled samples in the browser demo, through a gateway on our own machine. The beta offers a free trial or a person's own key, and starts offline. The [public gateway](../README.md#live-public-gateway-evidence-26-december-2026) kept its trial count across a restart | The free trial with the real Sarvam on a phone. Both ways were [checked on a computer](../README.md#live-trial-and-own-key-evidence-26-december-2026). On a phone, the real Sarvam has answered one category request with a person's own key, and a stand-in the rest |
| iOS | Shared Flutter code. On 28 December the code of v0.4.3 [built for iPhone and opened on a simulator](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/52206542547), as far as the welcome page. The code of v0.4.5 [went through Ask your money](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/52230058110) on one, and v0.5.0 [went through a week on Save](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/52285897117) too. So did [v0.5.1](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/52474892102), [v0.5.2](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/52486854508), [v0.5.3](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/52498737724), [v0.5.4](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/52524621163), [v0.5.5](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/52548936187) and [v0.6.0](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/53155517047) | A run on an iPhone, and any iPhone release |
| Languages | English, Hindi and nine more on the everyday screens. Warnings stay in English in the nine | A check by anyone who reads them. Save, reading files and Sarvam in any of them |
| Tests | 1,892 Flutter, 779 gateway and 107 Kotlin tests pass in CI, 2,778 in all. Before a release, [the test app and the release build run on an emulator](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/53154172641). A check started by hand runs the encrypted ledger, Ask your money and a week on Save [on an Android emulator](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/53155517047) | Device tests on every push |

## Rules for every day

- **The ledger as a whole stays on the phone.** There is no central database. A screenshot, a recording, or details of a payment go to Sarvam only after the person sees them and taps **Send once**.
- **Tests use made-up payments.** So do screenshots, recordings and the demo video.
- **Our own checks send Sarvam made-up content only.** That includes images and recordings.
- **Claims follow evidence.** A feature is called working only after it has been run, and the notes say where.

## 26 Dec · Privacy and quality on a real phone

- [x] Launch the v0.1.0 signed APK after fresh installation on a physical Moto Edge 70 (25 December)
- [x] Publish the v0.2.0 signed APK with the new savings estimates (26 December)
- [x] Fix all eight findings from the review of v0.3.0, before publishing it (26 December)
- [x] Publish the v0.3.0 signed APK with the three Sarvam choices (26 December)
- [x] Publish the v0.3.1 signed APK with the payment alert corrections (26 December)
- [x] Publish the v0.4.0 signed APK, which finds missed payments (26 December)
- [x] Update the Moto Edge 70 from v0.3.1 to v0.4.0 and launch it (26 December)
- [x] Save made-up entries on the Moto Edge 70, stop the app and read them back (26 December)
- [x] Confirm on the phone that the ledger file has no readable text, locks without its key and survives the app being stopped (27 December, `tool/device_test.sh`, in a separate test app)
- [ ] Restart the phone and read the ledger back
- [x] Check consent and capture for payment alerts on the phone, using made-up alerts and no real payment (26 December)
- [ ] Check pause and revoke there too
- [x] Remove the internet permission from release builds that can't use Sarvam. Checked in the v0.2.0 APK. Betas since v0.3.0 have the permission, because they offer Sarvam
- [ ] Confirm on a phone that v0.4.4 makes no network requests from launch to savings plan while it stays offline
- [ ] Run the [UPI discovery checks](upi-app-discovery.md#checks-to-run)
- [ ] Go through setup, goals and Add expense with TalkBack and 200% text. Ask a Hindi reader to review the Hindi
- [ ] Install the APK from a file on a phone that never had PaisaPilot, and see whether Android blocks notification access. The app explains what to do, but nobody has followed those steps yet
- [ ] Make one UPI Lite payment and see whether it sends an alert. Until then a Lite top-up on a statement counts as an expense that Review asks about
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
- [x] **Owner:** set up the [free Render service](../gateway/README.md#the-public-gateway) with a budget of ₹5 a day and ₹20 in total, and 10 trials
- [x] One real plan on a free trial there. Its count went from 10 to 9 and stayed at 9 after a restart
- [x] Build an APK with the gateway's address and both choices, sign it with the release key and publish it as v0.3.0
- [ ] Try all three choices on a phone. v0.3.0, v0.3.1 and v0.4.0 were published before this was done
- [ ] **Owner:** choose how long Sarvam keeps requests, and whether it may train on them
- [ ] Before 25 January, decide whether to replace the gateway's free database. It expires 30 days after it was made, and the trial stops with it
- [ ] Ask a Hindi reader to review the new Settings and setup text
- [ ] Check Sarvam's 105B price in January, when the introductory price may end

## Added on 26 Dec · Payments that no alert caught

- [x] Debit alerts from six bank apps, each with its own switch
- [x] Screenshots and PDFs, shared or picked, read by Document AI after approval
- [x] A voice recap through Dictate, read back by Bulbul, or typed offline
- [x] Matching with the ledger on the phone, and Prism for unclear pairs
- [x] A daily view of where payments came from, and an optional balance check
- [x] An evening reminder and a Quick Settings tile
- [x] A web page for judges, live or from saved examples. Both flows run in Chrome against the gateway's code and a stand-in for Sarvam
- [x] One [live check](../README.md#live-missed-payment-evidence-26-december-2026) of each new Sarvam service, with made-up content
- [x] The main flows [on a phone](../README.md#on-a-real-phone-26-december-2026), with a stand-in for Sarvam
- [x] **Owner:** deploy the new gateway on Render, with a budget of ₹75 a day and ₹300 in total
- [x] **Owner:** make access codes with `capture` for the judges
- [x] The made-up samples live without a code, up to ₹30 a day and ₹100 in total for all visitors
- [ ] Run the judges' page against the deployed gateway
- [ ] Share from another app, and tap the reminder, on a phone

## Added on 27 Dec · Statements, editing and Insights

Asked for by the owner after using v0.4.0 on their own phone.

- [x] Edit the name and Paid via of any entry, and its amount and day unless an alert gave them
- [x] Show who was paid instead of a bank's whole line
- [x] Read CSV and Excel statements on the phone, and PDFs through Document AI after approval
- [x] Open statements that have a password, without saving or sending it
- [x] Say once how all payments from a screenshot or statement were paid
- [x] An Insights tab with spending by payment app, by category and over time
- [x] Ask Sarvam 105B where to start, from rounded shares only. Tested with a stand-in
- [ ] Ask the real Sarvam that question once, with made-up shares. Replaced by Ask your money on 28 December
- [x] A welcome page that shows the brand, and the name on Today
- [ ] Ask a Hindi reader to review the new Hindi text
- [x] Nine more Indian languages for the everyday screens, and Hindi for the rest of them
- [ ] Ask someone who reads each language to check it, then translate the warnings too
- [ ] Try real statements from more banks. The column names were tested with made-up files only
- [x] Publish the v0.4.1 signed APK with statements, editing and Insights, then v0.4.2 with the languages and v0.4.3 with goal progress and the statement fixes, and update the Moto Edge 70 (27 December)

## 27 Dec · Savings analysis that stays on the phone

Done on 26 December, a day early.

- [x] Find repeated habits in the person's own ledger and suggest one realistic cap
- [x] Show how each figure was worked out, with plain arithmetic and no language model
- [x] Show how long an estimate would take to reach a savings goal
- [x] Track progress toward a goal, from amounts the person says they put aside (27 December, in v0.4.3)
- [x] Compare a saved cap with the visits recorded in its month (27 December, in v0.4.3)
- [x] Say when there isn't enough data, and keep every figure labelled as an estimate
- [x] Test it on made-up ledgers, including refunds, duplicates, one-offs and month boundaries
- [x] Ask Sarvam 105B for a strategy from three generic choices, with an offline guide and no ledger data
- [ ] Try both on a phone

## 28 Dec · Ask your money

- [x] Answer five listed questions on the phone, with exact amounts and the payments behind them
- [x] Let Sarvam 105B weigh up four of them from rounded facts, and refuse an answer that isn't true of what was sent. Tested with a stand-in
- [x] Let the person correct a payment or leave a category alone, and drop an older answer when they do
- [x] Go through it on an iPhone simulator and an Android emulator, [on GitHub](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/52230058110)
- [x] Deploy the gateway with `/v1/coach`, then publish an APK that uses it, v0.4.5
- [x] [Ask the real Sarvam once](../README.md#live-ask-your-money-evidence-28-december-2026), with made-up shares
- [ ] Try it on a phone

## 28 Dec · One change a week

The [proposal](SAVE_REDESIGN_PROPOSAL.md) explains why the caps went.

- [x] Let the person pick which order a refund is for
- [x] Find habits from the last four weeks, and replay those weeks for an estimate
- [x] Try a change for seven days, then compare the week, or say why it can't be compared
- [x] Record money taken back out of a goal
- [x] Keep an older cap until the person clears it
- [x] Add a month of made-up payments to the web demo
- [x] Update v0.4.5 to it on an Android emulator, offline, with made-up payments, a goal and a cap. The total, the goal and the cap were all kept
- [x] Go through it on an iPhone simulator and an Android emulator, [on GitHub](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/52285897117)
- [x] Publish an APK that has it, v0.5.0
- [ ] Try it on a phone, over a ledger from v0.4.5. Skipped before the release
- [ ] Ask 3 to 5 people to use it with made-up payments: can they say what to do next, and that nothing has been saved yet?
- [ ] Later: monthly charges, a weekly reminder, Hindi, and asking Sarvam about a habit in the person's own words

## 29 Dec · Payments that needed a question

- [x] Sort fuel shops, keep which bank reported a payment, and stop counting other alerts as missed
- [x] Read one shared or pasted payment message on the phone, with no SMS permission
- [x] Ask what a new payment was for in a notification, if switched on
- [x] Widgets for today, savings and quick add
- [x] Filters and rings on Transactions and Insights
- [x] Update the released v0.5.0 to it on an Android emulator, offline, with made-up payments and a goal. Everything was kept
- [x] Publish an APK that has it, v0.5.1
- [x] Leave voucher and reward adverts out, take out an alert that was never a payment, and publish v0.5.2
- [x] Open with the logo on the full screen for about a second, and publish v0.5.3
- [x] Add a privacy policy, ask on a full page before reading alerts, and publish v0.5.4
- [x] Let a payment that was read say where it was spent, know more food places by name, and publish v0.5.5
- [x] Count bank debits to clear businesses, count a payment once, match refunds, find payments missing from a statement, and publish v0.6.0. What comes after it is in the [reliability plan](reliability-roadmap.md)
- [ ] Try it on a phone
- [ ] Decide on [reading SMS with permission](sms-tracking-design.md). It's only a design

## 28 Dec · Saaras and Bulbul, with sample content only

Done on 26 December, two days early.

- [x] Saaras turns a prepared sample recording into an expense draft that can be edited
- [x] Bulbul reads a prepared passage aloud, in English and Hindi
- [x] Real calls through the local gateway and from the browser demo, with [results and limits recorded](../README.md#live-voice-evidence-26-december-2026)
- [x] Typed samples and saved recordings for when there's no gateway, labelled as not live
- [ ] Ask a Hindi speaker to check the Hindi sample and passage
- [ ] Try both pages with a real screen reader. Labels, contrast, tap targets and 200% text are covered by tests

## Added on 28 Dec · Checks before judging

- [x] Mark money back on a statement or screenshot as a refund, from **Change transaction type**. Tested through the share, add and correct screens
- [x] Match a refund to a purchase from the same day when either has no time. It used to depend on random IDs
- [x] Keep a ledger of 5,000 payments quick after every change
- [x] Compare the old and new ledger rules on 20,000 random ledgers. They differed only in refunds and money in
- [x] Load the public demo, the missed payments page, the APK link, its checksum and the server's health check. No live Sarvam request was made
- [x] [Build for iPhone and open the app on a simulator](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/52206542547), without an Apple account. Nothing past the welcome page was tried
- [x] Ask about money back for exactly what was paid to the same shop. Banks word it like any other money in
- [x] Publish the v0.4.4 signed APK with these fixes
- [x] Run the encrypted ledger and goal checks on a Moto Edge 70 with this code, in the separate test app
- [x] Install the released v0.4.4 over v0.4.3 on a Moto Edge 70. It opened with its ledger
- [ ] Try the refund fixes on a phone

## 29 Dec · Finish and submit

- [ ] iPhone file import. It needs a run on an iPhone, and no App Store release is planned
- [ ] Run the [release checks](README.md#release-checks)
- [ ] Final APK, checksum and release notes
- [ ] Follow the setup steps from a clean clone
- [x] Record the [demo video](https://priyanshu-iron.github.io/paisapilot/assets/demo.mp4) with made-up data (26 December). It has no live Sarvam request in it
- [ ] Submit by the evening of 29 December, after checking official instructions

## Not in this plan

Every screen in all ten Indian languages, a home screen widget and an iOS share extension wait until the work above is done.
