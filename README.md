# PaisaPilot

**Know where your money went. Decide what to save next.**

PaisaPilot is an Android spending ledger for people who pay for almost everything with UPI. It keeps your records on your phone, helps you fix what was counted wrong, and turns one everyday habit into a savings plan you can follow. It's planned in English and Hindi, with an AI assistant that asks before it sends anything.

We're building it for the **Save More Money** track of the [Sarvam Year-End Hackathon 2026](https://www.sarvam.ai/year-end-hackathon).

![PaisaPilot app design, from setup and daily spending to review, savings plan and local coach](docs/design/PaisaPilot-Quiet-Ledger-Revised.png)

## Why we're building this

A ₹40 chai, a ₹120 auto, a ₹250 café bill. None of them feels like much, and by Sunday it's hard to say where the money went.

Most merchant payments on UPI are this small: [86% were under ₹500](https://ddnews.gov.in/en/upi-completes-10-years-emerges-as-worlds-largest-real-time-payment-system/) in 2025–26. In a small [IIIT Delhi survey](https://arxiv.org/html/2401.09937v3) of 235 people, 74% said they spend more since they started using UPI.

A list of payments only goes so far. Failed payments, refunds and repeated alerts can throw off the total, and even a correct total doesn't tell you what to change.

## Who it's for

- **Everyday UPI users** whose small payments add up faster than they expect.
- **Students and people in their first jobs** who want to save a little without running a full budget.
- **People who use more than one payment app** and want one place to look.
- **Anyone more comfortable in Hindi**, or who would rather say an expense than type it.

## How it helps

| | What you do | What you get |
| --- | --- | --- |
| **See** | Add an expense yourself, or allow alerts from the payment apps you pick. | Weekly and monthly spending by category. |
| **Check** | Settle anything that looks like a duplicate. | A total you can trust, with refunds subtracted and failed payments left out. |
| **Save** | Pick one habit and set a cap. | A clear estimate. ₹50 less on four café visits is ₹200 you could save next month. |

## Meet the AI assistant

<img src="docs/design/PaisaPilot-AI-Assistant-Opt-in.png" alt="AI assistant screen with voice entry, a spending coach and a listen option" width="290" align="right">

The assistant is there when typing is slow or a number needs explaining. Each part uses a Sarvam model for one job.

**Say it with Saaras.** "₹250 at Neem Café" becomes a draft expense. You check it before it's saved.

**Understand it with Sarvam 105B.** Choose a spending summary or savings plan and get a plain-language explanation. The app does the maths and the model explains it.

**Hear it with Bulbul.** Pick a piece of text and listen to it.

**You stay in control.** Before anything leaves the phone, you see exactly what will be sent and can cancel. The assistant never gets your full ledger, and the rest of the app works without it.

<br clear="right">

## The plan

The app comes in two parts:

- **On your phone:** the ledger, duplicate checks, savings maths and a local coach that answers common questions offline. We're using Kotlin, Jetpack Compose and an encrypted Room database.
- **In the cloud, only when you approve it:** a small FastAPI service that passes one request at a time to Sarvam and keeps the API keys off the phone.

There will also be a browser demo with sample data, so you can try the idea without installing anything.

We won't ask for bank logins, read your SMS or make payments. Apps such as [axio](https://www.axio.co.in/), [Fold](https://fold.money/) and the open-source [PennyWise](https://github.com/sarim2000/pennywiseai-tracker) already track spending well. Our focus is the step after tracking: checking the number, then choosing one realistic thing to change.

## Milestones

| Day | Goal |
| --- | --- |
| **25 Dec** | Spending calculations with tests, encrypted storage working on Android, first Sarvam 105B call |
| **26 Dec** | Add expenses, browse transactions, review duplicates and undo |
| **27 Dec** | Savings plan, local coach and the 105B explanation with its approval step |
| **28 Dec** | Voice entry with Saaras, listening with Bulbul, payment alerts |
| **29 Dec** | Final testing, demo video, setup guide and submission |

## Current progress

- [x] Problem research and product scope
- [x] Main app screens and AI assistant design
- [x] Ledger rules, savings maths and test cases written down
- [ ] Spending calculations in code
- [ ] Android app
- [ ] Sarvam integrations
- [ ] Browser demo

The design is ready and the build is starting, so there's no app to install yet. Setup steps will go here with the first working version.

## Look closer

- [Build plan](docs/README.md): architecture, daily tasks and release checks
- [Product specification](docs/PRODUCT_SPEC.md): how spending, refunds and savings are calculated
- [Screen design](docs/UI_UX_DESIGN.md): what each screen does
- [Research notes](docs/research-input.md): sources behind the early decisions

## License

[MIT](LICENSE)
