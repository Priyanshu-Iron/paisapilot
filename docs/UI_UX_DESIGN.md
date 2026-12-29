# Quiet Ledger screen handoff

**Design reference for Android, iOS and the browser demo**
[Build plan](README.md) · [Product rules](PRODUCT_SPEC.md) · [Grayscale wireframe](design/PaisaPilot-Wireframe.png) · [Ledger Figma file](design/PaisaPilot-Quiet-Ledger-Figma.fig) · [AI and wireframe Figma file](design/PaisaPilot-Figma-AI-and-Wireframe.fig)

[![Seven revised screens from Welcome to Local coach](design/PaisaPilot-Quiet-Ledger-Revised.png)](design/PaisaPilot-Quiet-Ledger-Revised.png)

Open the image at full size for layout and copy. Use the wireframe to check reading order without color. The [original concept](design/PaisaPilot-Quiet-Ledger-UI-Concept.png) and [six-state HTML preview](design/preview/index.html) are earlier explorations. The revised board sets the visual direction. Where it differs from the text here, follow the text.

**Built so far:** Welcome, Capture choice, Savings goal, Today, Transactions, Review, Insights, Save, Add expense, entry editing, Add from files and Settings. **Hindi so far:** everything except Save, Add from files, voice and Sarvam's screens. **Nine more languages:** the everyday screens only, with consent, keys, erasing and Settings [kept in English on purpose](../README.md#languages). Ask your money took the place of the planned Local coach. The setup screens haven't been checked on a phone or with a screen reader.

## Navigation

| Starting point | Action | Destination and return |
|---|---|---|
| First launch, on a ledger nobody has used | Get started → choose capture → set or skip a goal | Today. Back returns to the page before. A finished setup, or a ledger already in use, goes straight to Today. |
| Transactions, Insights or Save | Back | Today, then out of the app. |
| Today, browser demo | Try a spoken expense | Pick a sample, then send it or use the written version. A clear expense opens the manual editor, filled in. |
| Today or Transactions | Add expense | Manual editor. Save or discard returns to the caller. |
| Today | Check 1 possible duplicate / View all / goal | Review / Transactions / the goal, carrying the selected period. |
| Today | Add from PDF, CSV or Excel | The phone's file chooser, a password if the file needs one, then the payments found. Adding them returns to Today. |
| Transaction | Edit | A sheet with the name and Paid via, and the amount and day if they can be changed. Save changes or Back returns to the entry. |
| Transactions | Open a flagged row | Review. Back restores query, filters and scroll position. |
| Insights | Ask your money | Opens the page with **Where should I start?** picked. Back returns to Insights. |
| Review, unknown shop | Ask Sarvam, if the assistant is on | Choose purpose words, then preview the exact message. Send once or decline. Either way, return to the same entry. |
| Today | Settings icon | Language, capture, privacy, cloud controls and reset. |

**Proposed additions to the artwork.** The board does not show Settings, Insights or the send sheet. Keep **Today / Transactions / Insights / Save** as the only bottom destinations. Insights was added on 27 December at the owner's request. Hide navigation during setup, Review and focused editing. Never open a cloud service from Ask your money automatically.

## Visual system

- Use the 392 × 904 phone frames as a layout reference. Allow content to grow. Follow system insets, use 20dp side margins at reference width, 16dp on narrow screens, 16–20dp card corners, 1dp outlines and 12–18dp internal padding.
- Use warm canvas `#FAFAF6`, white cards, ink `#142F2B`, muted text `#4D655F`, dark summary cards `#103E36`, teal actions `#086052`, pale mint `#DCF1E7`, soft gray-green `#EAF0EA` and borders `#D8E2DB`. Use lime for emphasis on dark surfaces, amber for review and red for errors. Pair each state with words and an icon.
- The board sets setup headings in a serif. No serif is bundled, so the app uses Noto Sans Bold and keeps the lime second line. Use Noto Sans for controls and labels. The bundled files have no Indian scripts, so those languages use the phone's own fonts. The web demo loads a small Noto Sans font for each. Bundle them with the phone app only if a device check shows a problem. Start at 48sp for hero amounts, 26sp for screen titles, 16sp for body and 13–14sp for metadata. Use tabular numerals, Indian grouping and enough room for paise.
- Reuse a period switch, summary card, labeled category bar, transaction row, review banner, source comparison, numeric stepper, expandable question and approval sheet. Use stable value regions without count-up animation. Keep touch targets at least 48dp, including each stepper button.
- Check text contrast at 4.5:1 for normal text. Allow wrapping, stacked controls and vertical scrolling at large font sizes. Keep amount, state and source readable together. Announce selection, expanded state and changed results to TalkBack. Respect reduced motion.

## Who sees setup

The board shows two setup pages. The app has three, because the savings goal has its own page.

| Ledger when the app opens | What happens |
|---|---|
| Never saved to, and no payment apps chosen | Setup, from Welcome |
| Language picked, but Get started not tapped | Welcome again, in that language |
| Get started tapped, setup not finished | Setup, from Capture choice. Android can close the app while its own settings are open |
| Any entry, remembered shop, plan or other saved setting, including from an older version | Today. Nothing is reset |
| Empty, but payment apps are already chosen on Android | Today. The choices stay as they are |
| Locked, or can't be opened | The explanation and Try again. Never setup |
| Erased, from Settings or from the locked screen | Welcome, with a note that everything was erased |

Each time the app starts, the logo fills the screen for a second, edge to edge on the brand's teal `#086052`:

| From | To | |
| --- | --- | --- |
| 0 ms | 640 ms | The two ledger lines slide in, the needle swings onto its course and the name rises into place |
| 640 ms | 800 ms | It holds still. The app is built under it now, so a slow frame can't be seen |
| 800 ms | 1000 ms | It fades into the first screen |

The phone's own launch screen is the same plain teal, on Android and iPhone, so there is no flash and never a second logo. The time is counted from Flutter's first frame. The ledger opens meanwhile. If it isn't ready, the finished logo waits for it, with a small spinner after 700 ms more. Taps do nothing until the fade starts, because nobody can see what they would hit. A link, share or notification still leads where it should.

It plays when the app starts, not when someone comes back to it. With motion reduced, the logo is still, says “Opening your ledger” and goes as soon as the ledger is open. It is drawn at the rate the phone's display is running, and the app doesn't ask for another. The browser demo leaves it out, because it starts over often.

Erasing the ledger or trying again to open it shows the mark and name on the canvas colour, for only as long as that takes. That screen, the launch and the locked screen are always in English, because the language choice is inside the encrypted ledger.

## What's new

After an update, one page says what changed, in the app's language and without a network. It takes the place of the first screen until **Got it**, which saves that this version was read and never shows it again. Closing the app doesn't count as reading it. If saving fails, let the person in anyway and show it again next time. A tap on a widget, a question about a payment or a shared file goes where it leads, and the page waits for the next start. A new ledger, or one started over, never sees the page for the version it began with. Leave out what the phone can't do: an iPhone isn't told about payment alerts.

Before each release, look at what the page says. A test fails until its version matches the one being built.

The language, the goal and how far setup got are saved to the encrypted ledger before anything changes on screen. If saving fails, stay on the page, keep what was typed, say that nothing changed and let the person try again. The browser demo starts with setup too, but keeps everything in memory.

## 01 Welcome

This is the one page where the brand leads. It fills the screen in dark green `#103E36`, with a large mark, the name and “Your spending stays yours.” under a small **1 of 3**. The ledger lines of the mark run in from the left edge and the needle turns to its course once, in 1.3 seconds. With reduced motion on, the mark is still. The other setup pages and the app stay on the light canvas, and Today carries a small mark, the name and the day.

Below that comes the language choice, and then the sample panel. Label the 22 Nov card **Sample ledger**. Neem Café ₹250 and Gulmohar Metro ₹600 total ₹850. This is an illustration and must never seed the user's ledger. Say so on the card.

Offer English and ten Indian languages as chips that wrap, each named in its own script, and update copy immediately. Say beneath the choice, whichever language is selected, which parts are translated so far and that no reader has checked them. Then explain privacy in three points: the ledger stays on this phone and can't be recovered if it's lost, it works offline, and nothing is sent without approval. Keep **Get started** visible. No account, permissions or cloud call on launch.

## 02 Capture choice

Show **2 of 3** and “How will you add expenses?” Lead with **Use manual entry**. The secondary Payment alerts card reads **Optional** and offers **Set up payment alerts**.

**On iPhone,** offer manual entry only and explain why. iOS doesn't let apps read other apps' notifications, so don't show that card. Add Import a file here once it is built.

**On Android,** say on the manual card that Paid via lists the UPI apps on the phone. Set up payment alerts opens the same controls as Settings, on the same page: the UPI apps on this phone, the scope of notification access, and a button to Android's settings that works only after an app whose alerts can be read is turned on.

List what Android finds, not a fixed four. Under each name say whether PaisaPilot can read its alerts or it is **Manual only**. Before a bank app's alerts are turned on, explain what is read and offer **Not now**. Turning on only manual apps leads to **Continue with manual entry** and never to notification access. Keep a chosen app that has been uninstalled, marked “Not found on this phone”, until the person turns it off. If the look fails, say so and offer Try again.

While access is off and an app is chosen, explain that Android can block access for an app installed from a file, where **Allow restricted settings** is, and to use it only if they trust where they got PaisaPilot.

On return, show on, denied or unavailable. The main button reads **Continue** only when access is on, and **Continue with manual entry** otherwise. Granting access never enables microphone use or cloud processing.

The apps whose alerts are on, and pause, stay in Android's private app storage, not in the ledger, because the listener has to check them before it reads anything. Manual apps are kept in the encrypted ledger, because only Paid via uses them.

## Savings goal

Show **3 of 3** and “Set a savings goal”. Ask for a name and a target in rupees, with **Save goal** and **Skip for now**. Say that it's optional, that PaisaPilot doesn't move money and that progress counts only what the person says they put aside.

Afterwards, show the goal on Today and at the top of Save, with “₹500 of ₹12,000 put aside”, or “Nothing put aside yet.” Tapping it shows a bar with the same words above it, a field for an amount with **Add to goal** and **I took some out**, and a way to take back the last amount added. Below that they can change or remove the goal. Adding, taking out, taking back and removing offer Undo. Taking out more than is there is refused, with the amount there is. Never suggest an amount from their spending. A goal never affects a total.

## 03 Today

1. Title and **Add expense**. Keep Settings secondary.
2. Dark **Recorded spend** card with Week / Month, ₹1,788, 16–22 Nov 2026 and “After ₹20 refund.” Show one segmented bar labeled Food ₹900, Travel ₹600, Groceries ₹288. Period changes update the card, reviews, recent list and explanation together.
3. Amber **Check 1 entry** naming the newest entry and whether it is counted. Give unresolved items priority over planning. Hide the banner when resolved.
4. **Recent transactions** with View all. Show the recorded ₹250 and ₹600 rows. Keep the unresolved alert in its own banner.
5. The savings goal, if there is one. No estimate appears here, because one line can't say what it rests on. End with **How was my spend calculated?**

On an empty ledger show one card with “No expenses recorded yet” and **Add expense**, then the savings goal or an offer to set one. When capture pauses, show the last active time and incomplete coverage. The paused state never blocks manual entry.

## 04 Transactions

Keep **Add expense**, local merchant or amount search and **All / Review / Expenses / Refunds**. **Date**, **Category** and **Paid via** open a list of what is in the ledger and work together with the others. They sit on one line that scrolls sideways. While anything is narrowed, show only how many payments are left, because some of them may not be counted. **Reset filters** sits next to that. Group the [canonical rows](PRODUCT_SPEC.md#canonical-week) by date in descending time order. All shows ₹850, ₹638 and ₹300 for the three days. During filtering, label totals as full-day totals or hide them to avoid implying a filtered sum.

Use amber and **Review** for the 18:43 candidate, **Recorded** for the 18:42 manual entry and **+₹20 Refund** for the credit. Keep Excluded, Pending and Failed legible. Open normalized details for corrections and show a clear-filter action for no matches. Never reveal raw alerts.

## 05 Review

Each entry asks one question.

| Why it is here | Question | Counted meanwhile? |
|---|---|---|
| Unknown shop | What was this for? | Yes, once, as Uncategorised |
| Possible duplicate | One expense or two? | No |
| Money sent, purpose unclear | Was this spending? | No |
| Status unclear, or records disagree | Did this go through? | No |
| Refund without a purchase | Which order was this for? The possible orders, with their dates and amounts, or none of them | No |

For an unknown shop, show the categories, a box to remember the shop on this phone, and Save category. Ask Sarvam sits below as a secondary button and appears only for an uncategorised purchase when the assistant is connected and switched on.

For a possible duplicate, ask **One expense or two?** Explain “Same café and amount, one minute apart. The alert stays out until you decide.” Compare Manual entry ₹250 at 18:42 **Counted** with Notification ₹250 at 18:43 **Not counted**. Stack these panels at narrow widths.

| Action | Visible result |
|---|---|
| Edit alert details | Change normalized details and refresh both previews before confirmation. |
| Mark as duplicate | Count the manual entry only. Preview ₹1,788 week total. |
| Keep both expenses | Count both. Preview ₹2,038 week total. |
| Decide later or Back | Return unchanged with the alert still under review. |
| Undo after a decision | Restore the prior state, totals and review banner. |

**Editing.** The name and Paid via of any entry can be edited. So can the amount and day, unless they came from a payment alert or from more than one record. Then the sheet says why they stay. What was first recorded stays in the details under **Recorded as**, and a later copy of the same payment is still recognised.

Keep both records. Return to the originating list after a decision and announce the result. A category-only edit updates affected groups without changing the total.

## 06 Save

Replaces the plan on the board. English only for now. From the top:

1. The goal, or an offer to set one.
2. **Worth a look**, with the dates it covers and “Worked out on this device.”
3. Up to three cards. Each has the name, how many times and how much after refunds, the usual number, a line about weekends if at least two thirds were Friday to Sunday, the range, **Try this for a week**, the payments behind it and **Leave this alone**. Only the first has a filled button. Never fill a space with a weak idea.
4. **Not suggested**, closed: where the rest of the money went, what was left alone, and the switches for Travel and Groceries.
5. **Ways to spend less**.

**Check first** takes the place of every amount on a card when a refund or second record could change it.

**Choosing** opens a page with the seven dates, a number with labelled minus and plus buttons, the range for that number, and the four earlier weeks with their amounts. A week can be unticked, down to three. **Start this week** stays in view, with “This is an estimate. Nothing has been saved yet.”

**The week** takes the place of the cards: “Zaika Express · day 4 of 7”, then “1 time so far, ₹410. You chose 2 this week.” Offer See payments, Change and Stop. Never count down.

**The review** asks “Was this a normal week, with everything recorded?” before it compares anything. Then lead with one result, the range of the compared weeks, and that it can't show why. After a lower week, say that the money is still wherever they keep it, and let them type what they moved to the goal, with nothing filled in. End with **Same again**, **Done with this** and **Change my answer**.

**Ways to spend less** opens three groups of choices with nothing selected. Once all three are picked, show the built-in guide straight away. Ask Sarvam 105B sits below it, uses the same send sheet and says “Sarvam is thinking” while it waits. Always say whether a plan is from Sarvam or the built-in guide.

## 07 Ask your money

Replaces the Local coach on the board. Opened from Insights, for the week or month shown there.

- **Questions** are five chips, one picked. No text field, because nothing typed is answered.
- **Worked out on this device** is always the first card. Lead with the answer, then the exact amounts, an estimate marked **not a promise**, the payments behind it and two steps with their catch.
- **Sarvam 105B, if you ask it** is a second card in another colour. Its answer never replaces the first card. Label it **Picked by Sarvam 105B**, or **Prepared example of a Sarvam answer** in the web demo.
- **What could change this** lists what waits in Review, has no category or isn't counted. Each opens its payments.
- **Leave Food alone** sits under the answer. What was left alone is listed with a way to take it back.
- With nothing to point at, say why. Never fill the space with a general tip.

The page is in English only, as Save is. The link to it is translated and says so.

## 08 Ask Sarvam

**Choosing how, page 3 of 4 in setup.** ![Setup page with the three choices](design/app/ai-choice.png)

Only a build that can reach Sarvam has this page. Others keep three pages. Show **Try it free**, **Use my own Sarvam key** and **Stay offline** with equal weight, and select offline. Say who pays and where messages go. Settings uses the same cards. Picking a way that isn't set up opens a sheet, and cancelling the sheet changes nothing, even while a key or pass is being stored. If it is stored but the phone can't save the switch, say exactly that.

When the trial is used up, keep the last answer on screen. Put “Your free trial is over” where the Ask button was, with **Use my own Sarvam key** and **Stay offline**.

![The send sheet, showing the whole message before it is sent](design/app/ask-sarvam.png)

The assistant is not a separate screen. It appears where it is useful, on an unknown shop in Review.

**Choose purpose words.** Open the same empty selection for every purchase. Pick one to five distinct words from the fixed catalog. Never suggest words based on a shop or alert. Preview stays disabled until the person chooses a word. Cancel sends nothing.

**The send sheet.** Title it “Send this word?” or “Send these words?”. Show the complete message as it will be sent, then who receives it, what stays on the phone and that it can't be taken back. Offer **Send once** and **Don't send**.

| After sending | Show |
|---|---|
| A suggestion | “Sarvam suggests Education” with a fixed reason. Preselect it unless the person already picked a category. Nothing changes until Save category. |
| Unsure | “Sarvam isn't sure”. Preselect nothing. |
| No usable answer | What went wrong in one sentence, and the categories to pick from. |
| The entry changed meanwhile | Discard the stale answer and clear the old suggestion. |

Never word a suggestion as a fact, show text written by the model, or ask again automatically.

The [earlier assistant concept](design/PaisaPilot-AI-Assistant-Opt-in.png) let people send spending summaries. That no longer fits, and summaries stay on the phone. Since 26 December, a person can send a recording or screenshot of their own after seeing it and tapping **Send once**.

**Voice samples, browser demo only.** **Try a spoken expense** sits under Add expense on Today, and **Hear how an estimate works** is on Save. Each starts with nothing selected and shows the words before anything can be played or sent. The send sheet shows the code that is sent and the words the gateway passes on. Say whether each result is live, typed in advance or a saved recording. Never play sound on its own, and turn Play into Stop while it plays.

## Supporting screens

- **How this total was worked out** — Opens from the total on Today, for the week or month shown. Expenses less refunds, then every record left out, each with its reason. An entry opens from here, and a decision made on it changes the sum.
- **Expense editor** — Enter the amount in ₹ and shop or note. **Paid via** and category are optional. On Android, Paid via also offers the apps the person turned on and any other UPI app on the phone. Default to Unknown and show a known payment method in transaction details alongside the entry origin. Offer Undo after save.
- **Insights** — Week or Month, with arrows to earlier ones. Lead with the total and one line that compares it with the period before, over the same number of days if this one isn't over. Then six bars for the last six periods, with the chosen one in teal and the rest in a paler teal. Then spending by payment app and by category, each as a ring with a list under it, largest first and clockwise from the top. Then the places where most of it went. Each category keeps its colour in every period. The list has every name, share and amount, so colour is never the only way to tell parts apart. **Category** and **Paid via** sit under the period, with **Reset filters** once one is set. Tapping a category or app opens its transactions. Say how many entries wait in Review and aren't counted. **Ask your money** comes right after the bars.
- **Add from files** — For CSV and Excel, say **Read on this device. The file isn’t sent anywhere.** For a file with a password, ask for it once, say that it isn't saved or sent, and offer to skip the file. Keep the password hidden unless the person chooses to see it.
- **Settings and safety** — Language, source selection, pause, access status, system revocation, how to use Sarvam, privacy explanation and confirmed erase. In a build for testers, the assistant shows one status line: offline, not set up, switched off, on but not checked, connected, or the problem. Connect opens a sheet that hides the typed code and names the gateway it goes to. Disconnect asks first, and needs no network. Turning off cloud actions clears outstanding approvals. Explain that erase removes the local copy and cannot recall earlier requests.
- **Locked or invalid key** — Stop capture, hide sensitive values, explain the recovery limit and require explicit confirmation before reset.
- **Browser demo** — The phone app under a Web demo bar. The bar offers Skip to sample week during setup, then Load sample week or Play a sample alert, which shows the alert before reading it. With the week loaded, its menu has Try Save with a month of payments, which replaces the sample week and says so. Once a weekly plan is running, the bar offers Skip to the end of the week. The menu also has Start again and About this demo. Amber notes mark whatever is pretend. Opening notification access shows a stand-in page. Never request microphone or notification access in the browser.

## Outside the app (Android)

- **Question** — “What was ₹457 for?”, then the shop and time. Opened up, it has six categories in two rows, then **Type it** and **Decide later**. It makes a sound but isn't a banner, which could cover the app that is showing the payment. A locked phone shows only “A payment needs your answer”.
- **Widgets** — the app's cream, ink and teal, with a dark version. One large line, which shrinks to fit, because a total that is cut off reads as a different amount. **Check** is amber only while something waits.
- **Settings** has a switch for questions, a button to add each widget, and a switch for amounts that says who can see them.

## Acceptance walkthrough

1. At 392dp compare the screens against the supplied images. Check order in grayscale. Test 320, 360 and 412dp widths up to 200% font scale in every language. Verify matra clearance, currency grouping, focus order, 48dp targets and labeled controls.
2. Complete setup with permissions declined. Add a manual item offline. In the separate fictional scenario, ask a first-time user to identify the recorded amount and next action within ten seconds. Record observed results.
3. Find N1 through search and Review. Try both decisions, Undo and Decide later. Confirm navigation restores context and all weekly views agree.
4. In the month of payments, pick the refunded order and check that the amount appears. Change the number of times and check the range. Start the week, skip to its end, answer, and compare the result with the payments. Leave the page without starting and check that nothing was saved.
5. Turn the assistant on, choose purpose words, preview and decline. Verify zero requests. Approve once and compare the request with the sheet. Settle the entry while waiting and check that the late answer is ignored. Go offline and check that the categories still work.
6. Repeat with TalkBack and VoiceOver.

## Design references

- [Ronas IT: Spending Tracker](https://dribbble.com/shots/17143552-Spending-Tracker-App) — a friendly onboarding and readable transaction timeline; adapt clear separation between introduction and activity.

- [Keitoto: Budget & Expense Tracker](https://dribbble.com/shots/27750473-Budget-Expense-Tracker-UI) — light canvas, category limits and fast numeric input; adapt a focused savings control.

- [MakeMeBirthday Finance Tracker](https://dribbble.com/shots/27742460-MakeMeBirthday-Finance-Tracker) — goal-oriented daily metric; connect home to one actionable target.

- [GOAT AI Savings Goals](https://dribbble.com/shots/27348031-GOAT-AI-Savings-Goals-App) — small habits and progress; use concrete and editable savings assumptions rather than opaque AI scores.

- [Fold Android](https://fold.money/releases/android/1-9-4) — recognizable category icons and drilldown for an Indian audience; avoid a big banking dashboard.

- [Monzo Trends](https://monzo.com/help/monzo-perks/trends-spending-and-balance-web) — separate period, category and target; never imply a bank balance or full spend coverage.

- **Additional references used for review:** [Paisa Budget App](https://dribbble.com/shots/26929297-Paisa-budget-app-ui), [Personal Spending Tracker](https://dribbble.com/shots/24992161-Personal-Spending-Tracker-Mobile-App), [Monarch Budget Details](https://mobbin.com/explore/screens/7cf520fb-6839-490d-87c4-b95ac02b9a18), [Monzo category editing](https://monzo.com/help/monzo-plus/advanced-budgeting-custom-categories), [YNAB target progress](https://www.ynab.com/whats-new/noticed-a-change-to-your-progress-bars). Reference patterns only; use our own brand and screen composition.
