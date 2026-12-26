# <img src="docs/branding/mark.png" alt="Compass needle beside two ledger lines" width="44" height="44" align="middle"> PaisaPilot

**Know where your money went. Decide what to save next.**

**[Download the Android beta, v0.2.0](https://github.com/Priyanshu-Iron/paisapilot/releases/download/v0.2.0/paisapilot-v0.2.0.apk)** (APK, 60.1 MB) · [SHA-256 checksum](https://github.com/Priyanshu-Iron/paisapilot/releases/download/v0.2.0/SHA256SUMS) · [Read this before installing](#android-beta-v020)

[Product website](https://priyanshu-iron.github.io/paisapilot/) · [Try the fictional-data web demo](https://priyanshu-iron.github.io/paisapilot/demo/) · [Roadmap](docs/ROADMAP.md) · [Website source and deployment](site/README.md)

PaisaPilot is a spending ledger for people in India who pay for almost everything with UPI. It works out what each payment really was, asks you only when it can't tell, and turns one everyday habit into a savings plan. Your ledger stays on your phone.

It's being built with Flutter for Android and iOS, for the **Save More Money** track of the [Sarvam Year-End Hackathon 2026](https://www.sarvam.ai/year-end-hackathon).

<p>
  <img src="docs/design/app/today.png" width="240" alt="Today screen with the week's spending by category, two entries to check and a savings idea">
  <img src="docs/design/app/review.png" width="240" alt="Review screen asking what a ₹120 payment to a print shop was for">
  <img src="docs/design/app/save.png" width="240" alt="Save screen showing ₹200 potential savings from a lower cap on café visits">
</p>

These are from the browser demo, which runs on a sample week.

## Why we're building this

A ₹40 chai, a ₹120 auto, a ₹250 café bill. None of them feels like much, and by Sunday it's hard to say where the money went.

Most merchant payments on UPI are this small: [86% were under ₹500](https://ddnews.gov.in/en/upi-completes-10-years-emerges-as-worlds-largest-real-time-payment-system/) in 2025–26. In a small [IIIT Delhi survey](https://arxiv.org/html/2401.09937v3) of 235 people, 74% said they spend more since they started using UPI.

A list of payments only goes so far. Failed payments, refunds and repeated alerts can throw off the total, and even a correct total doesn't tell you what to change.

## Who it's for

- **Everyday UPI users** whose small payments add up faster than they expect.
- **Students and people in their first jobs** who want to save a little without running a full budget.
- **People who use more than one payment app** and want one place to look.

## How it helps

**Capture.** Type an expense and optionally choose **Paid via**. Transaction details show the payment app or method separately from how the entry was added. On Android, **Paid via** also lists the UPI apps on your phone, including bank apps that open UPI links. PaisaPilot can read payment alerts from four of them: PhonePe, Google Pay, Paytm and BHIM. Turn on the ones you want and explicitly allow notification access in Settings. Every other app is manual only and never needs that access. Capture is opt-in, with a pause switch and manual fallback. On iPhone, manual entry works; local file import is planned.

**Clarify.** Refunds are matched, failed payments are left out and possible duplicates wait for you. A shop the app doesn't know is counted once as Uncategorised until you say what it was. Change your mind and every total updates, with undo.

**Save.** PaisaPilot suggests a cap only for a habit it can see: the same place, paid on at least three separate days in the last 30. Four recorded café visits averaging ₹250 with a ₹200 cap could save ₹200, if you go four times again. One purchase is never turned into a habit. Phones, furniture and purchases far above the usual price are treated as one-offs, and you can mark others yourself. With too little history the app says so. You can still try your own numbers, clearly labelled as a what-if. It's simple arithmetic on your phone, and it's always shown as an estimate.

**Ways to spend less.** Pick a general situation, what gets in the way and what matters most, and get two or three steps to try. A built-in guide answers offline. With the assistant connected, you can ask Sarvam 105B to think it through instead.

**The first time you open it,** three short pages cover language, privacy, how you'll add expenses and an optional savings goal. Manual entry is always one tap away, and nothing asks for permission until you choose to set up payment alerts. A ledger that's already in use skips all of this.

## Ask Sarvam, on your terms

PaisaPilot uses three Sarvam products. All three have answered live through our local gateway, with made-up content only.

| Product | What it does here | Evidence |
| --- | --- | --- |
| **Sarvam 105B** | Suggests a category, or steps to spend less | [25 December](#live-sarvam-evidence-25-december-2026), [26 December](#live-strategy-evidence-26-december-2026) |
| **Saaras v4** | Turns a sample recording into an expense draft | [26 December](#live-voice-evidence-26-december-2026) |
| **Bulbul v4 Flash** | Reads an explanation of the savings estimate aloud | [26 December](#live-voice-evidence-26-december-2026) |

The app works without any of them.

<img src="docs/design/app/ask-sarvam.png" alt="A sheet titled Send this word, showing the whole message, with Send once and Don't send buttons" width="280" align="right">

If a purchase is still Uncategorised, you can choose a category yourself. With the optional assistant [connected and switched on](#connecting-the-phone-app), you can also ask **Sarvam 105B** for a suggestion. Choose one to five generic purpose words from a [fixed list](shared/purpose_hints.json). The picker always starts empty.

**You see the whole message first.** Tap **Send once** to approve that exact message. Changing the entry or turning the assistant off cancels outstanding approvals.

**Your ledger stays local.** The app never extracts words for the assistant from shop names or alerts. Only the words you pick go in the request. The app checks them before making a request and the gateway checks them again.

**You have the last word.** The answer is only a suggestion until you save it. If Sarvam is unsure or you're offline, you simply pick a category yourself.

### Connecting the phone app

The phone app can now connect to a PaisaPilot gateway by itself. **No published build can do this yet,** because no gateway is online. v0.2.0 says the assistant isn't connected, and that's still right.

- **Off until you choose it.** In Settings, enter an access code from whoever runs the gateway, then switch the assistant on. The code goes to that one gateway for a check, and nothing else is sent.
- **Settings says where it stands:** offline, not set up, switched off, on but not checked yet, connected, or what went wrong.
- **You can leave at any time.** **Disconnect** cancels anything still waiting and deletes the code. So does erasing the ledger.
- **The code stays in the phone's secure storage.** The gateway's address is fixed when the app is built and has to be https. The app never holds the Sarvam key.
- **It never runs in the background.** The app contacts the gateway only when you connect, check the connection or tap **Send once**.
- **105B only.** The voice samples stay in the browser demo.

The [gateway](gateway/README.md#limits) refuses anyone without a code, and reserves the cost of each call from a fixed budget before making it. If it can't read that budget, it makes no call.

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

These are live answers in the browser demo on 26 December, through a gateway on the same computer. Both features are only in the browser demo, not in the phone app.

**Saaras turns speech into a draft.** Pick a made-up recording in English or Hindi and **Saaras v4** writes it down in English. The app then looks for one amount at one of six made-up places. If it finds them, it fills in the expense form for you to check, edit and save. One sample isn't an expense, so nothing is filled in.

**Bulbul explains the estimate.** **Bulbul v4 Flash** reads a prepared example of a savings estimate in English or Hindi. Nothing plays until you press Play.

**You can't send your own voice or words.** There's no microphone, upload or text box. The app sends only a code such as `{"sample":"metro_hindi"}`, and there are five of them in all. The gateway sends Sarvam its own copy of that recording or text, which the approval sheet shows first.

**It works without Sarvam too.** A typed version of each sample goes through the same steps, and each passage has a saved recording. Both are labelled as not live.

<br clear="right">

## Android beta, v0.2.0

This is a test build. **Enter made-up expenses only, and don't turn on alerts for your real payments.**

| | |
| --- | --- |
| Download | [`paisapilot-v0.2.0.apk`](https://github.com/Priyanshu-Iron/paisapilot/releases/download/v0.2.0/paisapilot-v0.2.0.apk), 60.1 MB (57 MiB) |
| Needs | Android 7.0 (API 24) or later, on arm64-v8a, armeabi-v7a or x86_64 |
| Version | 0.2.0, version code 2 |
| Checksum | [`SHA256SUMS`](https://github.com/Priyanshu-Iron/paisapilot/releases/download/v0.2.0/SHA256SUMS) |

To check the download, run `shasum -a 256 paisapilot-v0.2.0.apk` and compare the result with `SHA256SUMS`. It should be `73d6ef36b1aeef6d718dd82ae0f7237f916f5670c2cff969247bdd047bf758ee`.

- **Savings estimates are fixed.** v0.1.0 could suggest a cap from a single purchase and assumed four visits. A suggestion now needs the same habit on three or more separate days. A plan saved in v0.1.0 shows no estimate until you confirm its visits.
- **Update by installing over v0.1.0.** Both have the same signing key. Don't uninstall first, because that deletes your ledger.
- **Sarvam isn't connected in this APK**, or in the web demo. Both are built without a gateway address, so uncategorised entries are yours to sort by hand. The APK also has no internet permission, and no voice features or recordings.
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
- [x] CI passes on both feature branches, and the combined website and demo check passes

Implemented and locally verified (605 Flutter, 308 gateway and 46 Kotlin tests; native iOS build and device verification pending):

- [x] Opt-in Sarvam connection for the phone app, and a gateway with access codes, rate limits and a spending cap that survives a restart. [Checked live](#live-gateway-evidence-26-december-2026) on a computer, not on a phone

- [x] Savings ideas from repeated visits in your own ledger, after refunds and duplicates, with one-off purchases left out. Tested on made-up ledgers and in the browser demo, not on a phone
- [x] Sarvam 105B strategy reasoning from three generic choices, with an offline guide. Checked live through the local gateway and the browser demo

- [x] Saaras voice entry and Bulbul read-aloud with bundled samples, in the browser demo only. Checked live through the local gateway and the browser demo

- [x] First-launch setup, an empty Today screen, branded launch screens and a savings goal you can set, change or remove. The goal is a target to keep in view. It doesn't track progress
- [x] Hindi for setup, goals, payment alerts, the menu and Today's main labels. Everything else is still in English, and the app says so where you choose the language

- [x] [Installed UPI app discovery](docs/upi-app-discovery.md) in Android setup, Settings and Add expense. Payment apps are listed only when detected on the phone; additional UPI-capable banking apps support manual entry. Tested with fictional app fixtures, not real bank apps.

Not yet:

- [ ] Update a phone from v0.1.0 to v0.2.0 and check that it opens
- [ ] On-device persistence and real payment notification flow verification (synthetic Kotlin-to-Flutter delivery passed)
- [ ] iOS build and device run
- [ ] A gateway online. The code and a free Render setup are ready, but [the owner has to set it up](gateway/README.md#putting-it-online) and check that its spending cap survives a restart there
- [ ] An APK that can connect to it. That waits for the gateway
- [ ] Local file import on iOS
- [ ] Hindi on the other screens and goal progress

### Android capture: privacy and coverage

Android grants broad notification access only after user approval. PaisaPilot filters the selected payment-app packages before reading notification content, ignores OTPs and old alerts, and never logs, persists or uploads raw alert text. At most 50 alerts wait in memory for up to 30 seconds; pause, access loss and reconnect invalidate outstanding alerts. Restart or disconnection may cause missed payments: add them manually. Failed or contradictory alerts and uncertain duplicate payments are never silently counted as purchases. Automatic capture is experimental and has not been tested with real payment notifications.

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

The same limits are tested against SQLite and a real Postgres. Nothing has been tested on Render or on a phone.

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

## Milestones

| Day | Goal |
| --- | --- |
| **25 Dec, done** | Ledger rules, four main screens, browser demo, Sarvam gateway and first live 105B checks. Also Android payment alerts, setup, savings goals, UPI app discovery and the first signed APK |
| **26 Dec** | Done early: savings from repeated habits, Sarvam strategy reasoning, and Saaras and Bulbul with sample content. Still to do: privacy and quality checks on a real phone, using made-up payments |
| **27 Dec** | Anything left from the phone checks |
| **28 Dec** | Saaras and Bulbul were done on 26 December. Time for fixes and the demo video |
| **29 Dec** | iOS build and file import if feasible, then final packaging, demo video and submission |

The event closes at 12 AM IST on 30 December. The [roadmap](docs/ROADMAP.md) has the details.

## Try it

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.50 or later.

```bash
git clone https://github.com/Priyanshu-Iron/paisapilot.git
cd paisapilot/app
flutter pub get
flutter run -d chrome
```

Tap **Play a sample alert**, open **Sri Print Point** in Transactions and choose what it was for.

For local development with fictional examples only, [start the gateway](gateway/README.md#run-it-on-your-own-computer) on your own machine and make an access code with `--voice`. To connect the browser demo, run the following command.

```bash
flutter run -d chrome --web-port 8080 --dart-define=PAISAPILOT_GATEWAY=http://localhost:8000
```

In Settings, tap **Connect Sarvam**, enter the code and switch the assistant on. The page forgets the code when you close it. Then try each product:

- **Sarvam 105B:** open **Save**, then **Ways to spend less**.
- **Saaras:** on **Today**, open **Try a spoken expense**.
- **Bulbul:** open **Save**, then **Hear how an estimate works**.

**What about the phone app?** A debug build takes the same `--dart-define`. A release accepts only an https address, and gets internet permission only if it's given one. Published builds aren't, so Android itself blocks any connection. The [public web demo](https://priyanshu-iron.github.io/paisapilot/demo/) can't connect either. It uses the built-in guide, the typed samples and the saved recordings.

Run the tests with `flutter test` in `app`, `./gradlew :app:testDebugUnitTest` in `app/android` (JDK 21 and Android SDK), and `uv run pytest` in `gateway`. CI checks formatting, analysis, Flutter and Kotlin tests, web and Android builds, dependency vulnerabilities and secret scanning.

## How it's built

| Part | What it does |
| --- | --- |
| [`app`](app/README.md) | Flutter app for Android, iOS and the browser demo. All the money rules run here |
| [`gateway`](gateway/README.md) | Small FastAPI service that holds the Sarvam key. It stores usage counters and nothing else |
| [`shared`](shared) | The word list, sample week, voice samples and test cases both sides use |
| [`docs`](docs/README.md) | [Build plan](docs/README.md), [roadmap](docs/ROADMAP.md), [product rules](docs/PRODUCT_SPEC.md), [screen design](docs/UI_UX_DESIGN.md) and [research](docs/research-input.md) |

There are no bank logins, SMS reading, ads or tracking. Apps such as [axio](https://www.axio.co.in/), [Fold](https://fold.money/) and the open-source [PennyWise](https://github.com/sarim2000/pennywiseai-tracker) already track spending well. We're focused on what comes after: getting the number right, then choosing one realistic thing to change.

## AI tools

AI coding tools assisted with the code, tests and documentation. Priyanshu directs the project; automated and device verification is recorded in the development notes.

## Community

Read the [contribution guidelines](CONTRIBUTING.md), [code of conduct](CODE_OF_CONDUCT.md), and [security policy](SECURITY.md) before contributing. Please use fictional data for every issue and pull request, and report vulnerabilities privately.

## License

[MIT](LICENSE). The bundled Noto Sans fonts use the [SIL Open Font License](app/assets/fonts/OFL.txt). On phones, Hindi uses the phone's own font. The recordings in [`shared/voice`](shared/voice) were made with Bulbul, so [Sarvam's terms](https://www.sarvam.ai/terms-of-service) apply to them, not the MIT license.
