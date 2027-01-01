# <img src="docs/branding/mark.png" alt="Compass needle beside two ledger lines" width="44" height="44" align="middle"> PaisaPilot

**Know where your money went. Decide what to save next.**

**[Download the Android beta, v0.6.0](https://github.com/Priyanshu-Iron/paisapilot/releases/download/v0.6.0/paisapilot-v0.6.0.apk)** (APK, 71.5 MB) · [SHA-256 checksum](https://github.com/Priyanshu-Iron/paisapilot/releases/download/v0.6.0/SHA256SUMS) · [Read this before installing](#android-beta-v060)

[Watch the demo video](https://priyanshu-iron.github.io/paisapilot/assets/demo.mp4) · [Product website](https://priyanshu-iron.github.io/paisapilot/) · [Try the fictional-data web demo](https://priyanshu-iron.github.io/paisapilot/demo/) · [Wiki](https://github.com/Priyanshu-Iron/paisapilot/wiki) · [Roadmap](docs/ROADMAP.md) · [Website source and deployment](site/README.md)

> ### Judges: try it in a minute
>
> No sign-up, code or install.
>
> 1. Open the **[missed payments page](https://priyanshu-iron.github.io/paisapilot/live/)**. If the server was asleep, it takes up to a minute to wake.
> 2. Beside **A receipt**, tap **Read it live**, then **Send once**. Sarvam reads a made-up receipt and finds a payment that no alert caught. Tap **Add 1**, and it's in the ledger.
> 3. Under **Spoken words**, tap **Write it down live** beside **Metro, in Hindi**, then **Send once**. Dictate turns the sentence into a list and Bulbul reads it back. The ledger already has a ₹60 metro payment, so this one is marked as possibly the same.
>
> All visitors share ₹30 of live requests a day. If that's used up, **Saved example** shows a prepared answer and says so. With an access code you can also try your own made-up image or your voice, and have Prism compare two unclear payments.
>
> **Want the Android app?** Here are the [signed APK](https://github.com/Priyanshu-Iron/paisapilot/releases/download/v0.6.0/paisapilot-v0.6.0.apk) and its [checksum](https://github.com/Priyanshu-Iron/paisapilot/releases/download/v0.6.0/SHA256SUMS). Google Play Protect may block it on some phones. If it does, leave Play Protect on and use the web pages here instead. [Why it can happen](#if-play-protect-blocks-it)
>
> **Short on time?** [What's proven, and how](#whats-proven-and-how) is one table.
>
> **More:** [the whole app in a browser](https://priyanshu-iron.github.io/paisapilot/demo/) with pretend answers · [the six Sarvam products it uses](#ask-sarvam-on-your-terms) · [what was and wasn't tested](#not-yet-verified)

PaisaPilot is a spending ledger for people in India who pay for almost everything with UPI. It works out what each payment really was, asks you only when it can't tell, and helps you try one small change a week. Your ledger is encrypted on your phone. If you choose Sarvam, some details can leave it, only after you see and approve them. The [privacy policy](https://priyanshu-iron.github.io/paisapilot/privacy/) says exactly which.

It's being built with Flutter for Android and iOS, for the **Save More Money** track of the [Sarvam Year-End Hackathon 2026](https://www.sarvam.ai/year-end-hackathon).

[<img src="site/public/assets/demo.jpg" width="744" alt="Demo video. Three ₹73 alerts: how much went out? The phone shows one purchase counted, a possible duplicate held for review and money received left out.">](https://priyanshu-iron.github.io/paisapilot/assets/demo.mp4)

**[Watch the demo video](https://priyanshu-iron.github.io/paisapilot/assets/demo.mp4)** (2 min 25 s, no sound). It was recorded on a Moto Edge 70, in a test build of the web demo. The payments are made up, and Sarvam's answers are prepared examples, not live.

<p>
  <img src="docs/design/app/welcome.png" width="240" alt="Welcome page with the PaisaPilot mark, the line Your spending stays yours, a choice of language and a Get started button">
  <img src="docs/design/app/today.png" width="240" alt="Today screen with the week's spending by category, and two entries to check">
  <img src="docs/design/app/insights.png" width="240" alt="Insights screen with filters, the month's total, a bar for each of the last six months, and a ring of spending by payment app">
  <img src="docs/design/app/review.png" width="240" alt="Review screen asking what a ₹120 payment to a print shop was for">
  <img src="docs/design/app/save.png" width="240" alt="Save screen with a food delivery habit, what one fewer a week would come to, and a button to try it">
</p>

These screens were drawn by a test, from the app, the browser demo and its made-up sample week.

## What's proven, and how

| Claim | Evidence | What it doesn't show |
| --- | --- | --- |
| Totals are right after refunds, failures and duplicates | [2,778 tests](#current-progress), including a [worked sample week](shared/golden/canonical_week.json) checked to the paisa | Real payments. The test data is made up |
| The ledger is encrypted and survives the app being stopped | [`tool/device_test.sh`](tool/device_test.sh) on a Moto Edge 70, in a separate test app | A phone restart |
| It catches payments that alerts miss | [One live check of each Sarvam service](#live-missed-payment-evidence-26-december-2026), and [the flows on a phone](#on-a-real-phone-26-december-2026) with a stand-in for Sarvam | Real receipts, voices or bank wording |
| Statements are read on the phone | [Made-up CSV and Excel files on a phone](#v041-on-a-real-phone-27-december-2026) | Any real bank's file |
| Six Sarvam products are used | [Live results for each](#ask-sarvam-on-your-terms) | How accurate they are on real data |
| Nothing is sent without approval | Tests count the requests: none before **Send once**, and exactly one after | A network capture on a phone |
| Ask your money works from start to finish | [A GitHub check](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/52230058110) goes through it on an iPhone simulator and an Android emulator: ask, preview, send once, correct. Made-up payments, and a stand-in for Sarvam. The real Sarvam [answered once](#live-ask-your-money-evidence-28-december-2026), from a computer | Both together, or a phone |
| A week on Save works from start to finish | [A GitHub check of v0.5.0](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/52285897117) goes through it on an iPhone simulator and an Android emulator: a refund, an idea, a week and its review. Made-up payments, nothing sent | A phone, or anyone's real spending |
| The code builds for iPhone | [The same check](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/52285897117) builds it unsigned and opens it on a simulator | A run on an iPhone |

The full list is under [Not yet verified](#not-yet-verified).

## Why we're building this

A ₹40 chai, a ₹120 auto, a ₹250 café bill. None of them feels like much, and by Sunday it's hard to say where the money went.

Most merchant payments on UPI are this small: [86% were under ₹500](https://ddnews.gov.in/en/upi-completes-10-years-emerges-as-worlds-largest-real-time-payment-system/) in 2025–26. In a small [IIIT Delhi survey](https://arxiv.org/html/2401.09937v3) of 235 people, 74% said they spend more since they started using UPI.

A list of payments only goes so far. Failed payments, refunds and repeated alerts can throw off the total, and even a correct total doesn't tell you what to change.

## Who it's for

- **Everyday UPI users** whose small payments add up faster than they expect.
- **Students and people in their first jobs** who want to save a little without running a full budget.
- **People who use more than one payment app** and want one place to look.

## How it helps

**Capture.** Type an expense and optionally choose **Paid via**. Transaction details show the payment app or method separately from how the entry was added. On Android, **Paid via** also lists the UPI apps on your phone, including bank apps that open UPI links. PaisaPilot can read payment alerts from PhonePe, Google Pay, Paytm and BHIM. It can also read six bank apps: Kotak811, Kotak Bank (Old), YONO SBI, HDFC Bank App, ICICI iMobile and Axis Mobile. Each app has its own switch, off until you turn it on, and each bank app explains what is read first. You also have to allow notification access in Android's settings. Every other app is manual only and never needs that access. Capture is opt-in, with a pause switch. When no alert comes, you can [share a screenshot or just say it](#find-the-payments-no-alert-caught), or [add a whole statement](#add-a-statement). There's no iPhone release. The app builds for iPhone and opens on a simulator, but it has never run on an iPhone.

**Clarify.** Refunds are matched, failed payments are left out and possible duplicates wait for you. A shop the app doesn't know is counted once as Uncategorised until you say what it was. Change your mind and every total updates, with undo. You can also edit any entry later: its name, category and **Paid via**, and its amount and day unless a payment alert or a second record gave them. A bank's line such as `UPI/MIRA FERN/ABCD/UPI` is shown as “Mira Fern”, and the line itself stays in the details.

**Save.** One change, for one week. PaisaPilot looks at your last four weeks for something that repeats at least twice a week in most of them, such as ordering in. It shows how often, what that cost after refunds, and what one fewer a week would have come to in those same weeks. You choose how many times, try it for seven days, and see how the week compares. [How it works](#one-change-a-week).

**Insights.** One tab shows your spending by payment app, by category and over the last six weeks or months. You can narrow it to one category or one way of paying, and Transactions also to any dates. A week or month that isn't over is compared with the same days of the one before. It's all worked out on your phone.

**On Android, outside the app** (since v0.5.1, and tried only on an emulator). Both are off until you add or turn them on.

- **Ask about new payments.** When an alert brings a payment PaisaPilot can't sort, a notification asks what it was for. Pick a category or type a word such as *petrol*, and undo it if it was a mistake. An outgoing payment that wasn't clearly a purchase isn't counted until you answer. The lock screen shows neither the amount nor the shop, unless your phone is set to show everything while locked. If PaisaPilot is closed, it can only say that an alert is waiting, because the ledger has to be open to know more.
- **Three home-screen widgets.** Today, Savings, and Quick add with the number of entries to check. They show no amounts until you switch that on in Settings.

**Ask your money,** a page on Insights, answers five questions from your own payments: where to start, what went up, what keeps coming back, what could help your goal and how your total was worked out. [How it works](#ask-your-money). It came with v0.4.5, and the [web demo](https://priyanshu-iron.github.io/paisapilot/demo/) has it too, with prepared answers.

**Ways to spend less.** Pick a general situation, what gets in the way and what matters most, and get two or three steps to try. A built-in guide answers offline. With the assistant connected, you can ask Sarvam 105B to think it through instead.

**The first time you open it,** a few short pages cover language, privacy, how you'll add expenses and an optional savings goal. Manual entry is always one tap away, and nothing asks for permission until you choose to set up payment alerts. A ledger that's already in use skips all of this. The [web demo](https://priyanshu-iron.github.io/paisapilot/demo/) starts the same way, on a pretend phone.

## One change a week

This came with v0.5.0 and replaces the monthly caps of earlier versions. The [web demo](https://priyanshu-iron.github.io/paisapilot/demo/) has it too, with a month of made-up payments. It hasn't been tried on a phone yet.

| Step | What you see |
| --- | --- |
| **Find** | Up to three habits, with every payment behind them one tap away. Bills, one-offs and anything you leave alone are listed separately, with their amounts. Travel and groceries are looked at only if you turn them on |
| **Try** | You pick how many times this week, and can leave out an earlier week that wasn't normal. During the week it shows what you did, never what is "left" |
| **Check** | You say if it was a normal week with everything recorded. Then the phone compares it with the weeks before |

- **No invented figures.** An estimate is your own four weeks replayed with the cheapest times taken out. There is no preset percentage, and nothing is multiplied into a month or a year.
- **Moved isn't less.** If you order less at one place and more next door, it says so. The figure is the smaller of the drop at that place and in its whole category.
- **It would rather say nothing.** If a refund, a possible duplicate or a pending payment could change the result, you're asked to check that first. With fewer than three weeks of payments there is no idea at all.
- **Three amounts stay apart:** what a change might come to, what this week came to, and what you say you put aside. Only the last one counts towards a goal.
- **It's all worked out on your phone.** Nothing is sent to anyone, and it works offline.

## Find the payments no alert caught

From 1 January 2027, commercial banks in India [don't have to send an SMS](https://www.rbi.org.in/Scripts/NotificationUser.aspx?Id=13543) for electronic payments of ₹500 or less. They must still email customers who gave an address. Most UPI payments to shops are that small, so an app that waits for alerts will miss more of them. PaisaPilot has these other ways in:

| | What you do | Taps |
| --- | --- | --- |
| **Share a screenshot** | Share a receipt or payment history from any app to PaisaPilot. Then **Read with Sarvam**, **Send once**, **Add** | 3 in PaisaPilot |
| **Say it** | **Add by voice**, **Start recording**, **Stop**, **Send once**, **Confirm**. The list is read back to you | 5 |
| **Paste a message** (since v0.5.1) | Share one recharge, bill or bank message to PaisaPilot, or tap **Add from a message**, **Paste**, **Read it here**. It's read on the phone, then dropped. Nothing is added until you tap **Add**, and a recharge or bill first asks whether you paid that amount on that day | 2 to 5 |
| **Type it** | One line such as "chai 20, auto 60". The phone finds the amounts, with nothing sent | 3 or 4, and typing |

- **Get to the recorder faster.** An optional reminder can ask in the evening whether anything is missing, and a Quick Settings tile opens the recorder from any screen. Neither records anything by itself.
- **Nothing is counted twice.** The phone compares each payment with your ledger first. A screenshot of something an alert already caught is marked **Already added**. If two records might be the same, you decide, or you can ask Sarvam Prism to compare them. Prism has to be 90% sure, and you can undo it.
- **Nothing unclear is counted.** If Sarvam wasn't sure of an amount or date, it's highlighted and stays out of your totals until you confirm it. Failed payments are left out.
- **See what's missing.** Today shows how much of the day came from alerts, screenshots, voice and typing. Enter your bank balance now and again, and it shows how much moved that your ledger doesn't explain. It never makes up an entry.
- **It works offline.** Shared screenshots wait on the phone for up to 7 days, and you can type instead.

### Add a statement

New in v0.4.1. On Today, tap **Add from PDF, CSV or Excel**, or share the file to PaisaPilot from another app. You look through the payments before any of them is added, and ones you already have are marked.

| File | Where it's read |
| --- | --- |
| **CSV or Excel** (`.xlsx`) | On your phone. The file is never sent, and it works offline |
| **PDF** | By Sarvam's Document AI, after you see the pages and tap **Send once**. If your bank offers both, choose CSV or Excel |

- **Files with a password work too.** Type it once. The phone opens the file with it, then forgets it. The password is never saved or sent. For a PDF, the unlocked pages go to Sarvam only if you then tap **Send once**.
- **Limits.** A locked PDF needs Android 15 or later. A locked Excel file has to be from Excel 2010 or later. The older `.xls` format can't be read, and a file shows its newest 300 payments at most.
- **Say once how you paid.** A statement or history rarely names the payment app, so you can pick **Paid via** for all of its payments together.

**In a browser:** the [missed payments page](https://priyanshu-iron.github.io/paisapilot/live/) does this with made-up samples, live and without a code. That takes 3 taps. With an access code you can drop in an image of your own or use the microphone. Each sample also has a saved example, labelled as not live. Please don't use a real receipt.

## Ask Sarvam, on your terms

PaisaPilot uses six Sarvam products. All of them have answered live, with made-up content only. **In the Android app, every one is off until you turn Sarvam on.**

| Product | What it does here | Evidence |
| --- | --- | --- |
| **Sarvam 105B** | Suggests a category, steps to spend less, or [where to look in your spending](#ask-your-money) | [28 December](#live-ask-your-money-evidence-28-december-2026), [25 December](#live-sarvam-evidence-25-december-2026), [26 December](#live-strategy-evidence-26-december-2026), [public gateway](#live-public-gateway-evidence-26-december-2026) |
| **Document AI Extract**, which uses Sarvam Vision | Reads payments from screenshots and PDFs | [26 December](#live-missed-payment-evidence-26-december-2026) |
| **Dictate** | Turns what you say into a list of expenses | [26 December](#live-missed-payment-evidence-26-december-2026) |
| **Bulbul v4 Flash** | Reads that list back to you. In the browser demo, explains a made-up café example | [Voice](#live-voice-evidence-26-december-2026), [read-back](#live-missed-payment-evidence-26-december-2026) |
| **Prism** | Says how likely two unclear records are the same payment | [26 December](#live-missed-payment-evidence-26-december-2026) |
| **Saaras v4** | Browser demo only: turns a sample recording into an expense draft | [26 December](#live-voice-evidence-26-december-2026) |

The app works without any of them.

<img src="docs/design/app/ask-sarvam.png" alt="A sheet titled Send this word, showing the whole message, with Send once and Don't send buttons" width="280" align="right">

If a purchase is still Uncategorised, you can choose a category yourself. With Sarvam [turned on](#three-ways-to-use-it), you can also ask **Sarvam 105B** for a suggestion. Choose one to five generic purpose words from a [fixed list](shared/purpose_hints.json). The picker always starts empty.

**You see it first.** Every request is shown before it goes: the whole message, each image and its size, or how long a recording is. Tap **Send once** to approve exactly that. Changing the entry or turning the assistant off cancels outstanding approvals.

**Your ledger as a whole never leaves your phone.** For a category or a plan, only the words and choices you pick are sent, never a shop name or an amount. From Ask your money, only rounded shares are sent. Comparing two records sends their names, amounts, dates, times and sources, and reading a list back sends its names and amounts. Those details can have come from payment alerts. The text of an alert is never sent at all.

**Screenshots and recordings are different.** They go to Sarvam as they are, with every name, UPI ID and balance you can see or hear in them. So take out any image you don't want read. Our gateway passes them on from memory and never stores or logs them. **How long Sarvam keeps them isn't clear.** Its [Document AI page](https://docs.sarvam.ai/doc-ai/resources/data-retention), about screenshots and PDFs, says 45 days by default. Its [page about account settings](https://docs.sarvam.ai/api/platform/data-retention) says data is kept with no end date until the account's owner sets a period. Its [privacy policy](https://www.sarvam.ai/privacy-policy) says 30 days after last access by default, and that it trains its models on what it receives unless the account opts out. With your own key, check both in your account. For the free trial the account is ours, and we haven't confirmed how the two are set, so we can't promise when Sarvam deletes something or that it won't train on it.

<a id="ask-your-money"></a><a id="where-to-start"></a>

#### Ask your money

<img src="docs/design/app/ask-money.png" alt="Ask your money, with five questions to pick from. Worked out on this device: Start with Food, the exact amount, an estimate marked as not a promise, and two steps to try" width="240" align="right">

**Your phone answers first.** It uses exact amounts from your ledger and works offline. Every amount opens the payments behind it. Refunds come off, transfers stay out, one-offs aren't called habits, and what still waits in Review is shown beside the answer. An estimate appears only for a place you paid on three or more days in the last 30. If there's nothing to point at, it says so.

**Then you can ask Sarvam 105B to weigh it up.** You pick a listed question and can't type one. After **Send once**, Sarvam gets:

- the rounded share of Food, Travel, Groceries, Shopping and Entertainment, and whether each went up, repeats or was a one-off
- one share for everything that isn't up for change, without saying that it's health, study or bills
- how much still has no category, waits in Review or came back, and how far along a goal is, all rounded to 5%

No amount, shop, app, date or goal name is sent. The answer picks from fixed lists: one category, one finding, what it relied on and two steps, or that this isn't enough to say. The app shows it only if the finding is true of what was sent, with the amounts filled in on your phone.

**You can correct it.** Change a payment and the answer follows. **Leave Food alone** stops ideas about Food, and its name is no longer sent.

The real Sarvam has [answered it once](#live-ask-your-money-evidence-28-december-2026), from a computer. All other tests used a stand-in, including the ones [on an iPhone simulator and an Android emulator](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/52230058110). **v0.4.1 to v0.4.4 ask an earlier question, Where should you start?** That one sends the rounded share of every category, including Health if you spent on it.

**You have the last word.** The answer is only a suggestion until you save it. If Sarvam is unsure or you're offline, you simply pick a category yourself.

### Three ways to use it

<p>
  <img src="docs/design/app/ai-choice.png" width="240" alt="Setup page 3 of 4, How should Sarvam help? The choices are Try it free, Use my own Sarvam key and Stay offline, which is selected">
  <img src="docs/design/app/ai-own-key.png" width="240" alt="Use my own Sarvam key sheet, with a masked key field and notes on where the key is kept and sent">
  <img src="docs/design/app/ai-trial-over.png" width="240" alt="A plan from the last free request, followed by a message that the trial is over with buttons to use your own key or stay offline">
</p>

The phone app can ask during setup how you want to use Sarvam, and you can switch at any time in Settings. **The [v0.6.0 beta](#android-beta-v060) offers all three. On a phone, the trial has been tried with a stand-in for Sarvam, and a person's own key once with the real one.** These screens were drawn by a test, with a made-up server and key.

| | Try it free | Your own Sarvam key | Stay offline |
| --- | --- | --- | --- |
| What you get | Up to 10 requests through the expiry date | As many as your Sarvam credits cover | The built-in guide and your own categories |
| Who pays | PaisaPilot, from a small shared budget | You pay Sarvam | Nobody |
| Where a message goes | PaisaPilot's gateway, then Sarvam | Straight from your phone to `api.sarvam.ai` | Nowhere |
| What the choice saves on the phone | A random trial pass | Your key | No new credentials. Saved credentials stay on the phone |

- **Offline is the default.** Going offline stops requests and keeps any saved key, trial pass or access code in secure storage. **Erase everything** removes them even in an offline-only build.
- **The same rules apply to both.** You see what will be sent and tap **Send once**, even with your own key.
- **Each approval is one paid request.** Reading a list aloud is a second one, with its own switch on the same page. The app never repeats a request. Our gateway tries once more only if Sarvam turned a screenshot or recording away without reading it. Switching or going offline cancels approvals and drops an answer that arrives late.
- **Your key stays with you.** It's kept in the phone's secure storage and never goes to our gateway. Saving it sends nothing, so your first approved message shows whether it works. **Erase key** deletes it, and so does erasing the ledger.
- **Use a separate key for this app.** Sarvam [has no spending limit per key](https://docs.sarvam.ai/api/platform/faq), and its docs advise against putting keys in apps. We never build one in, but a key on any phone is worth being able to delete.
- **The trial needs no account and doesn't identify you.** We store nothing about you, though the server's host can see your IP address, as with any website. So someone who reinstalls the app could ask for another. What protects the credits is a fixed number of trials and a fixed budget.
- **The free trial is small, and may be gone.** There are 10 trials in total, and our own checks used two. Everyone shares a budget of ₹75 a day and ₹300 overall. A plan counts as ₹1, a category as ₹0.05, a screenshot as ₹1.20, a recording as ₹0.30 and a list read aloud as ₹1.20. So 62 screenshots can use up a day for everybody. The trial also stops when the server's free database expires, 30 days after it was made on 26 December.
- **We can't promise when Sarvam deletes what you send.** Trial messages go through PaisaPilot's Sarvam account, and we haven't confirmed its settings. With your own key, your account's settings apply.
- **The server sleeps when nobody uses it.** Starting a trial can then take about a minute.

A trial includes the day it starts and the next 30 calendar days in India. For example, a pass issued on 26 December 2026 is valid through 25 January 2027 IST, subject to usage and budget limits.

The gateway is at `https://paisapilot-gateway.onrender.com`. It [counts each trial](gateway/README.md#free-trials) and refuses an eleventh request. If it can't read its counters, it makes no call. Testers can still be given an [access code](gateway/README.md#run-it-on-your-own-computer) instead.

### A plan, not just a category

<p>
  <img src="docs/design/app/strategy-send.png" width="240" alt="Send these choices sheet, showing the whole message: situation cafe_visits, obstacle other_people, priority keep_enjoying">
  <img src="docs/design/app/strategy-answer.png" width="240" alt="Sarvam's plan with two steps, each with a reason and a catch">
</p>

These show a live answer in the browser demo on 26 December, through a gateway on the same computer.

You make three choices from [fixed lists](shared/strategies.json), and those three codes are the whole message. There are only 75 possible messages, and none has room for an amount, a shop, a date or anything from your ledger. The choices always start empty and aren't saved.

Sarvam 105B reasons about which strategies suit the obstacle and the priority, then returns two or three steps with a reason and a trade-off for each. It can only answer in codes from the same list. The gateway and the app both check the answer, and the app shows its own wording. Sarvam never sees or produces a rupee figure.

### Speak and listen, with samples

<p>
  <img src="docs/design/app/voice-saaras.png" width="240" alt="Try a spoken expense: Saaras heard “I paid ₹60 in Gulmohar Metro.” in a Hindi sample, with a button to check and edit the expense">
  <img src="docs/design/app/voice-bulbul.png" width="240" alt="How an estimate works in Hindi, with a new reading from Bulbul playing and a Stop button">
</p>

These are live answers in the browser demo on 26 December, through a gateway on the same computer. These samples are only in the browser demo. The phone app has a [real recorder](#find-the-payments-no-alert-caught) instead.

**Saaras turns speech into a draft.** Pick a made-up recording in English or Hindi and **Saaras v4** writes it down in English. The app then looks for one amount at one of six made-up places. If it finds them, it fills in the expense form for you to check, edit and save. One sample isn't an expense, so nothing is filled in.

**Bulbul reads an example.** **Bulbul v4 Flash** reads a prepared, made-up café example in English or Hindi. Nothing plays until you press Play.

**You can't send your own voice or words here.** The demo has no microphone, upload or text box. The app sends only a code such as `{"sample":"metro_hindi"}`, and there are five of them in all. The gateway sends Sarvam its own copy of that recording or text, which the approval sheet shows first.

**It works without Sarvam too.** A typed version of each sample goes through the same steps, and each passage has a saved recording. Both are labelled as not live.

<br clear="right">

## Android beta, v0.6.0

This is a test build. **Enter made-up expenses only, and don't turn on alerts for your real payments.**

| | |
| --- | --- |
| Download | [`paisapilot-v0.6.0.apk`](https://github.com/Priyanshu-Iron/paisapilot/releases/download/v0.6.0/paisapilot-v0.6.0.apk), 71.5 MB (68.2 MiB) |
| Needs | Android 7.0 (API 24) or later, on arm64-v8a, armeabi-v7a or x86_64 |
| Version | 0.6.0, version code 17 |
| Checksum | [`SHA256SUMS`](https://github.com/Priyanshu-Iron/paisapilot/releases/download/v0.6.0/SHA256SUMS) |
| Notes | [What changed in v0.6.0](https://github.com/Priyanshu-Iron/paisapilot/releases/tag/v0.6.0) |

To check the download, run `shasum -a 256 paisapilot-v0.6.0.apk` and compare the result with `SHA256SUMS`. It should be `0eae76ae2c5f9ca504c992bfa6d594ff4559a218a0dc23a0e298461a1481c2fb`.

### If Play Protect blocks it

This is a developer beta that you install by hand, not a Play Store release. To record payments, it can ask for access to your notifications. Android treats that access as sensitive, so on some phones Google Play Protect may warn about the app or block it.

**Keep Play Protect and your phone's other protections on.** You don't need the app to try PaisaPilot. These pages use made-up payments and need no install:

- [The web demo](https://priyanshu-iron.github.io/paisapilot/demo/) has the app's own screens, with a pretend phone and prepared answers.
- [The missed payments page](https://priyanshu-iron.github.io/paisapilot/live/) has made-up samples that Sarvam can read live.

### What to know about this version

- **New in v0.6.0:** a bank debit to a clearly named business, such as a garage, a pharmacy or a grocery shop, counts as spending in its category without asking, also when the bank names no app. A debit to a person's name still asks. A payment that an alert, a message and a statement all report counts once, and a refund is matched to its purchase, so a day can end below zero. After opening a CSV or Excel statement, **Find missing payments** compares the last 7 or 30 days with your ledger and lets you add what it doesn't have. This also applies to what is already in your ledger, so earlier totals can go up or down.
- **New in v0.5.5:** a payment that was read for you can also be given the place where you spent it. It's optional. The name is offered again for the same payee, and search finds it. More food places and well-known apps get a category by their name, and a bank debit to a clear food place counts as a purchase. If you always use a category for a shop, its bank debits now count without asking, so earlier totals can go up.
- **New in v0.5.4:** a [privacy policy](https://priyanshu-iron.github.io/paisapilot/privacy/) that you can also read offline in Settings, and a full page that asks before any payment alert is read. If alerts were already on when you update, they keep being read until you answer a one-time notice or turn them off in Settings. Having Sarvam read a list aloud now starts off.
- **New in v0.5.3:** when the app starts, its logo comes together on the full screen for about a second, then fades into your ledger. It doesn't play when you come back to the app. If animations are off on your phone, there is no wait.
- **New in v0.5.2:** adverts for vouchers and rewards are no longer recorded as payments or money received. If an alert in Review was never a payment, **Not a transaction** takes it out, with undo. The app says once after an update what changed.
- **New in v0.5.1:** a notification that can ask what a payment was for, three home-screen widgets, a way to [share or paste one payment message](#find-the-payments-no-alert-caught), and filters and rings on Transactions and Insights. Fuel shops such as "… Petroleum" are sorted under Travel. A payment that a bank reports says so, and names a payment app only if the alert does. Alerts that weren't payments are no longer counted as missed.
- **It can't read your SMS.** It has no SMS permission. It sees a message only when you share or paste that one, and doesn't keep it. [A possible opt-in for later](docs/sms-tracking-design.md) is only a design.
- **New in v0.5.0:** [One change a week](#one-change-a-week) on Save, in place of the monthly caps. You can also pick which order a refund was for, and record money taken back out of a goal.
- **New in v0.4.5:** [Ask your money](#ask-your-money), which replaces **Where should you start?** on Insights. Health spending is no longer named to Sarvam there.
- **New in v0.4.4:** refunds. Money back from a shop is asked about, can be marked as a refund, and is matched to its purchase. A ledger with thousands of payments stays quick.
- **New in v0.4.3:** goal progress, a cap compared with its own month, how a total was worked out, and [fixes for statements and alerts](https://github.com/Priyanshu-Iron/paisapilot/releases/tag/v0.4.3).
- **New in v0.4.2:** [nine more Indian languages](#languages) for the everyday screens, and Hindi for the rest of them. A date typed into the calendar is now read day first.
- **New in v0.4.1:** [statements from PDF, CSV or Excel files](#add-a-statement), also with a password, editing any entry, an Insights tab and a welcome page. **Ask Sarvam** now fills in a likely category, where v0.4.0 often seemed to do nothing.
- **It finds payments that no alert caught,** from [screenshots, your voice or typing](#find-the-payments-no-alert-caught), and reads alerts from six bank apps.
- **What was run on a phone.** Two test builds, one of v0.5.4 and one with the changes of v0.5.5, were tried on a Moto Edge 70 with Android 17 on 29 December, with made-up payments and without internet or microphone access. Shared messages, duplicates, refunds, categories, filters, links, goals and the opening animation worked there. Real alerts, widgets and a restart of the phone weren't tried. The released files of v0.5.2 to v0.6.0 haven't been tested on a phone, and no test build of v0.6.0 has been either. On 1 January the released v0.6.0 was installed over the released v0.5.5 on the Moto. Android accepted the update and kept the install date, and nothing more was checked there. v0.5.1 was installed on the Moto, where an old voucher advert still waited in Review. v0.5.2 fixes that, but v0.5.1 wasn't tested further there. On an Android emulator, the released v0.6.0 was installed over the released v0.5.5, offline, and kept the one made-up expense it was given. Before that, v0.5.5 was installed over the released v0.5.4, offline and with made-up payments, and kept every entry. The total rose by one bank debit from a shop with an **Always** category, as described above. Before that, v0.5.4 was installed over the released v0.5.3 and the released v0.5.3 was installed over the released v0.5.2, offline and with made-up payments, and kept the total, the goal and every entry. Before that, the released v0.5.2 was installed over the released v0.5.1, offline and with made-up payments, and kept the same. Before that, the released v0.5.1 was installed over the released v0.5.0, offline and with made-up payments, and kept the same. Before that, v0.5.0 was installed over the released v0.4.5, offline and with made-up payments, and kept the total, the goal and a saved cap. On 28 December the released v0.4.4 was installed over v0.4.3 on a Moto Edge 70 with Android 17. It opened with its ledger, kept its alert access and didn't crash. Its refund fixes weren't tried there. The encrypted ledger and goal checks passed on the same phone, in a separate test app. v0.4.3 was installed over v0.4.2 there before that. Goal progress and the encrypted ledger were tried there in a separate test app, but the other new screens and the languages weren't. Before that, a signed build of v0.4.1 was installed over v0.4.0 on the same phone, then the released APK over that. Its new features were [tried there](#v041-on-a-real-phone-27-december-2026) with made-up statements. Screenshots, voice, bank alerts and the reminder were tried on that phone [in a test build](#on-a-real-phone-26-december-2026) of v0.4.0, with a stand-in for Sarvam.
- **Sarvam is optional, and off until you choose it.** Pick [a free trial, your own Sarvam key or offline](#three-ways-to-use-it) during setup. If you already have a ledger, setup doesn't appear, so look in Settings.
- **A trial can read screenshots and recordings too.** Our server was updated for this on 26 December 2026. It answers and refuses requests without a pass, but we haven't checked a real screenshot or recording through it yet. Your own key doesn't use our server.
- **Permissions.** It can ask for the microphone when you first record, and for notifications if you turn on the evening reminder or **Ask about new payments**. v0.6.0 asks for nothing that v0.5.5 didn't. It also starts after a reboot, only to set that reminder again. You can refuse all of them.
- **It has internet permission.** The app is built to contact two addresses only: PaisaPilot's gateway for the trial, and `api.sarvam.ai` for your own key. It contacts neither while you stay offline. Your ledger file is never sent.
- **Nothing secret is inside.** The APK holds the gateway's address, and no key, trial pass or access code.
- **A review before v0.4.0 found nine important problems, all fixed.** A few small ones remain. Five of the nine could count a payment twice or lose one when a screenshot met records from both a bank and a payment app. An entry from a screenshot, statement or recording can now also be changed to a transfer, or removed.
- **A review before v0.4.1 found ten ways a statement could be read or counted wrongly, all fixed before release.** One example: a loan number that stands on every instalment could have turned them into one payment.
- **Update by installing over any earlier version.** All seventeen have the same signing key. Don't uninstall first, because that deletes your ledger. A plan saved in v0.1.0 shows no estimate until you confirm its visits.
- **It can't update a debug build.** The APK is signed with a separate release key, so Android will refuse to install it over a debug build of PaisaPilot. Uninstalling an app risks losing the ledger stored in it.

## Current progress

Working now:

- [x] Spending, refund, duplicate and savings rules, with tests
- [x] Today, Transactions, Review and Save in the browser demo
- [x] Ask Sarvam approval flow, and a gateway that checks every request and answer
- [x] Encrypted storage, tested on a computer
- [x] Live Sarvam 105B categorisation: three fictional purpose-hint requests passed on 25 December

- [x] Android debug APK built and launched on a physical Moto Edge 70 (25 December 2026)
- [x] Native Android notification capture, permission controls, local parsing, deduplication and review queue; verified with fictional fixtures and local build
- [x] First signed Android release APK, v0.1.0, built, checksum-verified, installed fresh and launched on a physical Moto Edge 70 on 25 December
- [x] Second signed Android release APK, v0.2.0, with the new savings estimates and no internet permission. Built from a green commit, downloaded again from GitHub and checked against v0.1.0's certificate on 26 December
- [x] Third signed Android release APK, v0.3.0, with the free trial, own-key and offline choices. Built from a green commit, downloaded again from GitHub and checked against v0.2.0's certificate on 26 December. Not run on a phone
- [x] Fourth signed Android release APK, v0.3.1, with the payment alert corrections. Built from a green commit, downloaded again from GitHub and checked against v0.3.0's certificate on 26 December. Later installed on the Moto and opened
- [x] Fifth signed Android release APK, v0.4.0, which finds missed payments. Built from a green commit, downloaded again from GitHub and checked against v0.3.1's certificate on 26 December. Installed over v0.3.1 on the Moto, where it kept a made-up expense
- [x] Sixth signed Android release APK, v0.4.1, with statements, editing and Insights. Built from a green commit, downloaded again from GitHub and checked against v0.4.0's certificate on 27 December
- [x] Seventh, v0.4.2, with nine more languages. Built and checked the same way on 27 December
- [x] Eighth, v0.4.3, with goal progress, explained totals, and statement and alert fixes. Built and checked the same way on 27 December. Running on the Moto
- [x] Ninth, v0.4.4, with the refund fixes. Built and checked the same way on 28 December. Running on the Moto
- [x] Tenth, v0.4.5, with Ask your money. Built and checked the same way on 28 December. Not run on a phone
- [x] Eleventh, v0.5.0, with one change a week on Save. Built and checked the same way on 28 December. The phone test was skipped
- [x] Twelfth, v0.5.1, with the question about new payments, widgets, shared messages and filters. Built and checked the same way on 29 December. Installed on the Moto, without a full test there
- [x] Thirteenth, v0.5.2, which leaves voucher and reward adverts out, takes out an alert that was never a payment, and adds an opening animation and a What's new page. Built and checked the same way on 29 December. Not run on a phone
- [x] Fourteenth, v0.5.3, which opens with the logo on the full screen for about a second. Built and checked the same way on 29 December. Not run on a phone
- [x] Fifteenth, v0.5.4, with a privacy policy and a full page before payment alerts are read. Built and checked the same way on 29 December. Not run on a phone
- [x] Sixteenth, v0.5.5, which can note where a payment was spent and knows more food places by name. Built and checked the same way on 29 December. A test build with the same changes was tried on the Moto
- [x] Seventeenth, v0.6.0, which counts bank debits to clear businesses, counts a payment once, matches refunds and finds payments missing from a statement. Built unsigned on GitHub from a green commit and signed with the same key on 1 January 2027. Downloaded again from GitHub and checked against v0.5.5's certificate. Not run on a phone
- [x] A public gateway on free hosting, with a trial count that [survived a restart](#live-public-gateway-evidence-26-december-2026)
- [x] CI and the combined website and demo check pass on `main`

Implemented and verified by 2,778 tests (1,892 Flutter, 779 gateway and 107 Kotlin). The app builds for iPhone and opens on a simulator, but it has never run on an iPhone.

- [x] Opt-in Sarvam connection for the phone app, and a gateway with access codes, rate limits and a spending cap that survives a restart. [Checked live](#live-gateway-evidence-26-december-2026) on a computer, not on a phone
- [x] A choice of free trial, your own Sarvam key or offline, in setup and Settings. [Each way checked live](#live-trial-and-own-key-evidence-26-december-2026) once on a computer, not on a phone

- [x] Savings ideas from repeated visits in your own ledger, after refunds and duplicates, with one-off purchases left out. Tested on made-up ledgers and in the browser demo, not on a phone
- [x] Sarvam 105B strategy reasoning from three generic choices, with an offline guide. Checked live through the local gateway and the browser demo

- [x] Saaras voice entry and Bulbul read-aloud with bundled samples, in the browser demo only. Checked live through the local gateway and the browser demo

- [x] First-launch setup, an empty Today screen, branded launch screens and a savings goal you can set, change or remove. Up to v0.4.2 the goal was only a target to keep in view
- [x] Ten Indian languages besides English: Hindi, Bengali, Marathi, Telugu, Tamil, Gujarati, Kannada, Malayalam, Punjabi and Odia. [What each one covers](#languages)

- [x] [Installed UPI app discovery](docs/upi-app-discovery.md) in Android setup, Settings and Add expense. Payment apps are listed only when detected on the phone; additional UPI-capable banking apps support manual entry. Tested with fictional app fixtures, not real bank apps.
- [x] Debit alerts from six bank apps. Adverts, balances, passwords and requests are dropped. If a bank and a UPI app report the same payment, it's counted once and you're asked about the other. [Tried on a phone](#on-a-real-phone-26-december-2026) with made-up Kotak811 alerts

- [x] Payments from screenshots, voice and typing, matched with the ledger on the phone. [Checked live](#live-missed-payment-evidence-26-december-2026) once on a computer, and [tried on a phone](#on-a-real-phone-26-december-2026) with a stand-in for Sarvam
- [x] Bank statements from CSV and Excel files, read on the phone, and from PDFs through Sarvam. Files with a password open on the phone
- [x] Any entry can be edited, and a bank's line is shown as the name of who was paid
- [x] Insights: spending by payment app, by category and over time, worked out on the phone
- [x] A daily view of where payments came from, an optional balance check, an evening reminder and a Quick Settings tile
- [x] A [web page for judges](https://priyanshu-iron.github.io/paisapilot/live/) that finds missed payments live, or from saved examples

Not yet:

- [ ] Try all three Sarvam choices on a phone with the real Sarvam
- [ ] How each bank and payment app words its alerts. v0.3.1 missed a Kotak811 debit because it couldn't read any bank app. v0.4.0 catches a made-up copy of it. We haven't seen how the other five banks word their alerts
- [ ] A phone restart with a saved ledger. It has survived the app being stopped
- [ ] An iPhone release, and a run on an iPhone. On 28 December the code of v0.4.3 [built for iPhone and opened on a simulator](https://github.com/Priyanshu-Iron/paisapilot/actions/runs/52206542547), as far as the welcome page
- [ ] Every screen in every language, checked by people who read them

New on Save in v0.5.0. Tested on a computer, an emulator and a simulator with made-up payments only, not on a phone:

- [x] Up to three things that repeat, from the last four weeks, with what one fewer a week would have come to in those same weeks
- [x] A plan for one week, then a comparison with the weeks before it. Nothing is compared while a payment that could change it is waiting
- [x] A choice of which order a refund belongs to, when the app can't tell
- [x] Money taken back out of a goal
- [x] A cap from an older version is kept and shown until you clear it
- [x] A month of made-up payments in the web demo, and a skip to the end of the week

New in v0.4.3. Tested on a computer. On a phone, only goal progress and the encrypted ledger were tried, in a separate test app:

- [x] Goal progress, from amounts the person says they put aside. It's never worked out from spending
- [x] A saved cap beside its own month: the average of the recorded visits against the cost the plan started from, and against the cap
- [x] Help in the app for when Android blocks notification access because PaisaPilot was installed from a file
- [x] **How this total was worked out**, from the total on Today: expenses less refunds, and every record left out with its reason
- [x] Small payments that repeat: three or more of ₹100 or less at one place in a month, added up on Insights
- [x] **Skip to 13 December** in the web demo, so a cap can be compared with two later visits

Fixed in v0.4.4, and not tried on a phone:

- [x] Money back for exactly what was paid to the same shop waits in Review and asks if it's a refund. Banks word it like any other money in, so before, it was left out without a word
- [x] Money back on a statement or screenshot can be marked as a **Refund**, under **Change transaction type**. Before, it could only be left out, so spending stayed too high
- [x] A refund is matched to a purchase from the same day even when one of them has no time, as on most statements. Before, that depended on chance
- [x] A ledger with thousands of payments no longer slows down every tap. Working out 5,000 payments took 16 seconds in a test on a computer, and now takes well under one

### Languages

Pick a language on the first page or in Settings. It changes at once and stays on the phone. No text is sent anywhere to be translated.

<p>
  <img src="docs/design/app/today-hindi.png" width="240" alt="Today screen in Hindi">
  <img src="docs/design/app/today-tamil.png" width="240" alt="Today screen in Tamil">
  <img src="docs/design/app/today-bengali.png" width="240" alt="Today screen in Bengali">
</p>

| | Hindi | Bengali, Marathi, Telugu, Tamil, Gujarati, Kannada, Malayalam, Punjabi, Odia |
| --- | --- | --- |
| Welcome, choosing how to add expenses, savings goal | Yes | Yes, apart from the part about payment alerts |
| Today, Transactions, Review, Insights | Yes | Yes |
| Adding and editing an expense, categories, dates | Yes | Yes |
| Settings, payment alerts, keys, erasing, recovery | Yes | English |
| Save, reading files, voice, Sarvam's screens | English | English |

**Why warnings stay in English in nine of them.** Nobody who reads these languages has checked the words yet. A wrong word on a button is a nuisance. A wrong word about who can read your notifications, or what erasing deletes, could mislead you. The app says this under the language choice.

Hindi is the only one that was in v0.4.1, and it covered less there. Names of months and days come from Unicode's [CLDR](https://cldr.unicode.org/). Shop names, app names and amounts stay as they are.

### Android capture: privacy and coverage

Android grants broad notification access only after user approval. PaisaPilot filters the selected payment-app packages before reading notification content, ignores OTPs and old alerts, and never logs, persists or uploads raw alert text. While PaisaPilot is closed, at most 50 alerts wait in the phone's memory for up to 24 hours (30 seconds in v0.3.1). Their text is never written to storage. Pause, access loss and reconnect clear them, and **they are lost if Android stops the app first**. Settings then shows how many were missed. Only that number is saved, so it survives a restart. A restart or disconnection can interrupt capture. Failed or contradictory alerts and uncertain duplicate payments are never silently counted as purchases. Automatic capture is experimental and can miss payments. If a selected app posts no notification, PaisaPilot cannot capture that payment. Add any missing expenses manually.

**Alerts that Android hides (since v0.5.1).** Android 15 and later can replace the text of a notification that looks like it holds a one-time code, for apps like this one. On the emulator that also happened to an ordinary bank alert just after a restart. PaisaPilot looks at the same notification again after 1, 4 and 15 seconds. If the text is still hidden, Settings counts it, and you add that payment by hand.

**Payment review, new in v0.3.1.** Money received and repayments stay out of spending. If the alert leaves the purpose unclear or the details disagree, check the amount and reference in your payment app before choosing a type. To correct a purchase or non-spending entry, open **Transactions → All**, select the entry and choose **Change transaction type**. One that came from a screenshot, statement or recording can also be removed there. These decisions stay on the phone.

Android group summaries are ignored. A regular notification can contain two complete lines with separate numeric references and opposite directions. Each must independently confirm a payment before the app splits the pair. One ambiguous line cannot establish a second transaction. The tests use fictional alerts and cannot establish the wording of a real notification or recover a missing one.

### Live Sarvam evidence (25 December 2026)

The [live check](gateway/scripts/live_check.py) returned valid category suggestions for all three fictional hint sets: `print, xerox` → Education; `mobile, repair, shop` → Other; `general, store` → Shopping. This verifies the gateway's connection to the actual Sarvam 105B API, not categorisation accuracy. Suggestions still require user confirmation. No amounts, identifiers, private notifications or real transaction records were sent.

### Live strategy evidence (26 December 2026)

The [strategy check](gateway/scripts/live_strategy_check.py) asked the real Sarvam 105B about four generic situations. All four answers passed the gateway's checks, in 7 to 12 seconds.

| Situation, obstacle, priority | Steps, in order |
| --- | --- |
| Café visits, habit, keep enjoying it | Fixed days, then have something ready |
| Café visits, other people, keep enjoying it | Suggest the plan yourself, then set a cap |
| Online shopping, offers, least effort | Turn off the offers, then set a cap |
| Food delivery, easy option, biggest change | Have something ready, then fixed days |

- **The answer follows the obstacle.** The first two differ only in what gets in the way, and the first step changes with it.
- **It varies between runs.** An earlier run gave the same first steps but some different second ones.
- **It really reasons.** Each answer used 2,658 to 4,732 reasoning tokens. With a structured output schema, Sarvam 105B reported 0 reasoning tokens. So this request sends no schema, and the gateway checks the answer instead. The check fails if any answer comes back without reasoning.
- **This isn't proof that the advice works.** Four answers show the connection and the checks, nothing more.

We also ran it once from the browser demo, where the answer passed the app's checks too. One tap on **Send once** made one request with exactly the previewed text, and the page contacted nothing but the two local servers.

### Live gateway evidence (26 December 2026)

The [gateway check](gateway/scripts/live_gateway_check.py) ran the gateway as its own process on a computer, with the real Sarvam 105B and made-up choices. It made four billed calls.

- **The phone app's own code made one of them.** Started from its real entry point, it connected with an access code, showed the exact message and sent it once. It got a two-step plan in 9 seconds, then disconnected and deleted the code. This ran in a test on a computer, with stand-ins for the phone's secure storage and folders.
- **The cap held.** With its budget spent, the gateway was killed and restarted, and still refused. Of 12 requests at once with room for two, two were answered and ten refused.
- **Failures cost nothing.** It called no model with no code, a wrong code, a removed code, a word outside the list, no budget or a wiped budget.
- **The log was clean.** It held no key, access code or choice.

The same limits are tested against SQLite and a real Postgres. None of this ran on a phone.

### Live trial and own-key evidence (26 December 2026)

The [choice check](gateway/scripts/live_choice_check.py) ran the phone app's own code from its entry point, on a computer, with made-up choices. It made two billed calls to the real Sarvam 105B.

- **Own key, one call.** Setup took the project's own key and sent nothing. One approved word, `print`, went straight to Sarvam and came back in 1 second. The answer was valid but unsure, so the app suggested nothing and left the category to the person. **Erase key** then deleted it.
- **Free trial, one call.** The app got a trial pass from a gateway with a real Postgres, sent one approved message and showed a plan in 13 seconds.
- **The counters held.** The gateway was killed and restarted, and the trial still had one use. It refused a trial that was set to ten uses, a third trial when two were allowed, and everything once trials were switched off. One call had been paid for.
- **Nothing leaked.** The gateway's log and the app's output held no key, pass or choice.
- **One test bug.** The trial run ended with a test error after its plan arrived, because the test stopped while a connection was still open. We fixed the test and ran it again against a stand-in server, without another billed call.

Tests with a stand-in for Sarvam cover exactly 10 and 11 requests, 40 at once from several gateways, restarts, expiry, lost counters and requests for too many trials. They run on SQLite and Postgres.

### Live public gateway evidence (26 December 2026)

We checked the gateway at `https://paisapilot-gateway.onrender.com` after putting it on Render's free plan. The check made one billed call, with made-up choices, from a computer.

- **One real plan.** A strategy request on a free trial returned 200 and two steps from Sarvam 105B.
- **The count held.** The trial went from 10 requests to 9, and was still at 9 after the service restarted.
- **Not covered.** No released APK has been used with this gateway, and Sarvam's categories haven't been tried through it.

### Live Ask your money evidence (28 December 2026)

After the public gateway was updated, we sent it one billed question from a computer, on a free trial, with made-up shares. It was sent once and not repeated.

| Sent | What came back | Time |
| --- | --- | --- |
| Where should I start? Food 40%, up and mostly repeating. Shopping 30%, up and mostly a one-off. Travel 10%. Not up for change 20%, waiting for review 10%, goal 25% | Food, as the largest. It relied on Food, the share that isn't up for change and the goal. Steps: do it a little less often, and set a cap | 14.9 s |

- **It passed every check.** Food was the largest share sent, and both steps fit it. The same answer is now a test case for the gateway and the app.
- **Checked without cost first.** The question was refused without a pass, and an empty one was refused with it.
- **The count is right.** The trial went from 10 requests to 9.
- **Not covered.** The other three questions, the app itself with the real Sarvam, and how useful the answers are. Food was also mostly repeats, which our own rules would have named first.

### Live voice evidence (26 December 2026)

The [voice check](gateway/scripts/live_voice_check.py) sent every sample and passage to the real Saaras v4 and Bulbul v4 Flash. All five answers passed the gateway's checks.

| Sent | What came back | Time |
| --- | --- | --- |
| “I paid two hundred and forty rupees at Neem Café.” | I paid ₹240 at Neem Cafe. | 0.3 s |
| “मैंने गुलमोहर मेट्रो में साठ रुपये दिए।” | I paid ₹60 in Gulmohar Metro. | 0.3 s |
| “Please remind me to water the plants tomorrow morning.” | The same sentence, so no expense | 0.3 s |
| English explanation | A 20-second MP3 | 1.6 s |
| Hindi explanation | A 21-second MP3 | 2.3 s |

- **In the browser too.** In Chrome, the Hindi sample became a ₹60 Travel draft, and saving it raised the week from ₹1,788 to ₹1,848. A new Hindi reading from Bulbul played. Each **Send once** made one request with exactly the previewed text, and the page contacted only the two local servers.
- **The readings say the right thing.** We had Saaras write down both new readings, and the sentences and amounts matched. No Hindi speaker has reviewed them yet.
- **The samples are easy.** They're clean computer voices made with Bulbul, so this doesn't show how well Saaras handles real people, noise or accents.
- **How many calls.** We made 17 speech requests in all, including five to make the bundled recordings.

### Live missed-payment evidence (26 December 2026)

The [capture check](gateway/scripts/live_capture_check.py) sent one made-up item to each of the four real services, once. All four answers passed the gateway's checks. The costs are worked out from the usage Sarvam reported, before GST.

| Service | Sent | Time | Cost |
| --- | --- | --- | --- |
| Document AI Extract | A drawn receipt, one page | 3.6 s | ₹1.00 |
| Dictate | 2.5 seconds in a computer voice | 1.6 s | ₹0.02 |
| Bulbul v4 Flash | "1 kharcha: metro ₹60. Sahi hai?" | 0.6 s | ₹0.06 |
| Prism | One pair of made-up records | 0.7 s | under ₹0.01 |

Every field on the receipt was right. One easy receipt and one clear recording don't show how well Sarvam handles real ones.

### On a real phone (26 December 2026)

We ran the new features on a Moto Edge 70 with Android 17. It was a test build of the same code, changed in two ways: a computer stood in for our server and Sarvam, and made-up alerts posted from that computer counted as Kotak811's. It ignored every real app.

| Tried | What happened |
| --- | --- |
| Shared a sample receipt with the app closed and offline | It waited, and was still there after a restart of the app |
| Turned on a trial, then **Send once** | Nothing left before that tap. The ₹112 payment was found and added |
| Shared the same receipt again | **Already added**, and not counted twice |
| Posted the kind of Kotak811 alert that v0.3.1 missed | Caught as ₹73 to Mira Fern, and waiting for a type. An advert, a balance and a payment request added nothing |
| Posted alerts with the app's screen closed, and after its process was stopped | Both were kept |
| Recorded for 30 seconds | It stopped by itself, sent 119 KB after approval, showed the list and offered it aloud |
| Evening reminder | Arrived 8 seconds after its time |
| Quick Settings tile | Opened the recorder with the app closed and open. Android's **Add tile** question works |

### v0.4.1 on a real phone (27 December 2026)

On the same Moto Edge 70, with Sarvam off and made-up files put there from a computer. The first four rows are from the released APK. The rest are from a signed build made earlier that day, before the reading of statements was corrected.

| Tried | What happened |
| --- | --- |
| A bank's CSV that the earlier build had added | All six payments were marked **Already added** |
| The same file after one amount was corrected | Still marked **Already added** |
| A credit card's CSV | Four payments, with the right one as money in. Two instalments with one loan number stayed separate, and the opening balance was left out |
| An Excel file with a password | It opened, and its three payments were recognised |
| The bank's CSV for the first time | All six were read on the phone, with names in place of the bank's lines, and added |
| A wrong password | Refused, and nothing changed |
| A PDF with a password | It opened, then waited, because Sarvam was off |
| Renaming an entry, and changing its category and **Paid via** | Saved, and Insights followed. The recorded name stayed in the details |
| **Add from PDF, CSV or Excel** | Opened Android's file chooser. The files were shared to the app instead, so choosing one there wasn't tried |

### Not yet verified

- How other banks and payment apps word their alerts. We have only seen Kotak811's.
- The phone app with the real Sarvam, apart from one category request with a person's own key on 27 December. The other phone tests used a stand-in.
- A screenshot or recording read through our public server, from the app or the judges' page. The live checks of those services ran on a computer.
- Real statements, receipts and histories, real voices, accents and noise. We don't know how each bank lays out its files.
- The released files of v0.4.5, v0.5.0 and v0.5.2 to v0.6.0 on a phone. v0.5.1 was installed on one without a full test. The updates to v0.5.0, v0.5.1, v0.5.2, v0.5.3, v0.5.4, v0.5.5 and v0.6.0 were tried on an emulator.
- **Find missing payments** with a real statement, and the new rules for bank debits, copies and refunds with real alerts. Everything they were tested with is made up.
- The opening animation on a phone that chooses 120 Hz by itself. The Moto ran it at 90 frames a second with two or three brief hitches, and at 120 only when set to that.
- The question about a new payment and the widgets on a phone. Other makers' home screens and battery savers may treat them differently.
- A real recharge, card or bank SMS. The wordings it reads are made up from common patterns.
- **Ask your money** in the app with the real Sarvam. It has [answered one question](#live-ask-your-money-evidence-28-december-2026), sent from a computer.
- The Hindi text and the nine other languages, by people who read them. They were written with an AI model, and tests can only check that nothing is missing, in the wrong script or cut off.
- The nine new languages on a phone. The pictures and layout tests use the web demo's fonts.
- A share from another app's own share button, tapping the reminder, and restarting the phone.
- How long Sarvam really keeps files, and whether it trains on them.
- Anything on an iPhone. The missed payments page in Safari or Firefox.
- Pausing alerts, and taking notification access away, on a phone. Both are covered by Kotlin and Flutter tests with made-up alerts.

## Milestones

| Day | Goal |
| --- | --- |
| **25 Dec, done** | Ledger rules, four main screens, browser demo, Sarvam gateway and first live 105B checks. Also Android payment alerts, setup, savings goals, UPI app discovery and the first signed APK |
| **26 Dec** | Done early: savings from repeated habits, Sarvam strategy reasoning, Saaras and Bulbul with sample content, a public gateway, and a beta with the three Sarvam choices. Still to do: privacy and quality checks on a real phone, using made-up payments |
| **27 Dec, done** | Statements from files, editing, Insights, nine more languages, goal progress and a new welcome page |
| **28 Dec** | Fixes for refunds and large ledgers, an iOS check, and claims compared with the code. The phone checks that are left need the phone |
| **29 Dec** | Final APK, release checks and submission |

The event closes at 12 AM IST on 30 December. The [roadmap](docs/ROADMAP.md) has the details.

## Try it

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.50 or later.

```bash
git clone https://github.com/Priyanshu-Iron/paisapilot.git
cd paisapilot/app
flutter pub get
flutter run -d chrome
```

It opens like the app does on a new Android phone. Go through setup, or tap **Skip to sample week**. Then tap **Play a sample alert**, turn on alerts if it asks, open **Sri Print Point** in Transactions and choose what it was for. To see Save at work, open the menu and tap **Try Save with a month of payments**. Start a week there, and the bar offers to skip to its end.

The screens, money rules and alert reading are the app's own. The phone is pretend, with made-up UPI apps, notification access and alerts, and so is Sarvam. You can try the free trial and own-key choices, but prepared examples answer, nothing leaves the page and there's nowhere to type a key. **Start again** is in the menu at the top.

For local development with fictional examples only, [start the gateway](gateway/README.md#run-it-on-your-own-computer) on your own machine and make an access code with `--voice`. To connect the browser demo, run the following command.

```bash
flutter run -d chrome --web-port 8080 --dart-define=PAISAPILOT_GATEWAY=http://localhost:8000
```

In Settings, tap **Connect Sarvam**, enter the code and switch the assistant on. The page forgets the code when you close it. Then try each product:

- **Sarvam 105B:** open **Save**, then **Ways to spend less**.
- **Saaras:** on **Today**, open **Try a spoken expense**.
- **Bulbul:** open **Save**, then **Hear how an estimate works**.

**What about the phone app?** It takes `PAISAPILOT_GATEWAY` too, plus `PAISAPILOT_TRIAL=true` and `PAISAPILOT_BYOK=true` for the [other choices](app/README.md#sarvam-in-a-build). A release gets internet permission only if it has a gateway or lets people use their own key. v0.4.5 is built with all three settings, like every beta since v0.3.0. A build with none of them has no internet permission, so Android itself blocks any connection. The [public web demo](https://priyanshu-iron.github.io/paisapilot/demo/) can't connect to Sarvam. It uses the built-in guide, prepared example answers, the typed samples and the saved recordings, each labelled.

Run the tests with `flutter test` in `app`, `./gradlew :app:testDebugUnitTest` in `app/android` (JDK 21 and Android SDK), and `uv run pytest` in `gateway`. CI checks formatting, analysis, Flutter and Kotlin tests, web and Android builds, dependency vulnerabilities and secret scanning.

## How it's built

| Part | What it does |
| --- | --- |
| [`app`](app/README.md) | Flutter app for Android, iOS and the browser demo. All the money rules run here |
| [`gateway`](gateway/README.md) | Small FastAPI service that holds PaisaPilot's Sarvam key. It stores usage counters and hashes of trial passes, and nothing else |
| [`shared`](shared) | The word list, sample week, voice samples and test cases both sides use |
| [`docs`](docs/README.md) | [Build plan](docs/README.md), [roadmap](docs/ROADMAP.md), [product rules](docs/PRODUCT_SPEC.md), [screen design](docs/UI_UX_DESIGN.md) and [research](docs/research-input.md) |

There are no bank logins, ads or tracking, and PaisaPilot can't open your messages. It sees one only if you share or paste it. Apps such as [axio](https://www.axio.co.in/), [Fold](https://fold.money/) and the open-source [PennyWise](https://github.com/sarim2000/pennywiseai-tracker) already track spending well. We're focused on what comes after: getting the number right, then choosing one realistic thing to change.

## AI tools

AI coding tools assisted with the code, tests and documentation. Priyanshu directs the project; automated and device verification is recorded in the development notes.

## Community

Read the [contribution guidelines](CONTRIBUTING.md), [code of conduct](CODE_OF_CONDUCT.md), and [security policy](SECURITY.md) before contributing. Please use fictional data for every issue and pull request, and report vulnerabilities privately.

## License

[MIT](LICENSE). The bundled Noto Sans fonts use the [SIL Open Font License](app/assets/fonts/OFL.txt). On phones, Hindi uses the phone's own font. The recordings in [`shared/voice`](shared/voice) were made with Bulbul, so [Sarvam's terms](https://www.sarvam.ai/terms-of-service) apply to them, not the MIT license.
