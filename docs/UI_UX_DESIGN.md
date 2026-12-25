# Quiet Ledger screen handoff

**Design reference for the Android build**
[Build plan](README.md) · [Product rules](PRODUCT_SPEC.md) · [Grayscale wireframe](design/PaisaPilot-Wireframe.png) · [Ledger Figma file](design/PaisaPilot-Quiet-Ledger-Figma.fig) · [AI and wireframe Figma file](design/PaisaPilot-Figma-AI-and-Wireframe.fig)

[![Seven revised screens from Welcome to Local coach](design/PaisaPilot-Quiet-Ledger-Revised.png)](design/PaisaPilot-Quiet-Ledger-Revised.png)

Open the image at full size for layout and copy. Use the wireframe to check reading order without color. The [original concept](design/PaisaPilot-Quiet-Ledger-UI-Concept.png) and [six-state HTML preview](design/preview/index.html) are earlier explorations. The revised board and [AI assistant](#08-ai-assistant) govern implementation.

## Navigation

| Starting point | Action | Destination and return |
|---|---|---|
| First launch | Get started → choose capture | Today. Returning users skip completed setup. |
| Today or Transactions | Add expense | Manual editor. Save or discard returns to the caller. |
| Today | Check 1 possible duplicate / View all / potential savings | Review / Transactions / Save plan, carrying the selected period or scenario. |
| Transactions | Open a flagged row | Review. Back restores query, filters and scroll position. |
| Today or Save | How was my spend calculated? / Local coach | Local coach opens the relevant question. Back restores the caller. |
| Local coach | Optional AI assistant link below the questions | AI assistant with no preapproved data. Back preserves the local explanation. |
| Manual editor | Optional Record voice shortcut | AI assistant with Saaras expanded. Return a reviewed draft to the editor. |
| Today | Settings icon | Language, capture, privacy, cloud controls and reset. |

**Proposed additions to the artwork.** The board does not show how to enter AI assistant or Settings. Use the secondary links above and keep **Today / Transactions / Save** as the only bottom destinations. Keep Save selected in Local coach as drawn. Hide navigation during setup, Review, AI assistant and focused editing. Never open a cloud service from a local question automatically.

## Visual system

- Use the 392 × 904 phone frames as a layout reference. Allow content to grow. Follow system insets, use 20dp side margins at reference width, 16dp on narrow screens, 16–20dp card corners, 1dp outlines and 12–18dp internal padding.
- Use warm canvas `#FAFAF6`, white cards, ink `#142F2B`, muted text `#4D655F`, dark summary cards `#103E36`, teal actions `#086052`, pale mint `#DCF1E7`, soft gray-green `#EAF0EA` and borders `#D8E2DB`. Use lime for emphasis on dark surfaces, amber for review and red for errors. Pair each state with words and an icon.
- Reserve serif display type and italic emphasis for setup. Use Noto Sans and Noto Sans Devanagari or tested equivalents for controls, labels and Hindi. Start at 48sp for hero amounts, 26sp for screen titles, 16sp for body and 13–14sp for metadata. Use tabular numerals, Indian grouping and enough room for paise.
- Reuse a period switch, summary card, labeled category bar, transaction row, review banner, source comparison, numeric stepper, expandable question and approval sheet. Use stable value regions without count-up animation. Keep touch targets at least 48dp, including each stepper button.
- Check text contrast at 4.5:1 for normal text. Allow wrapping, stacked controls and vertical scrolling at large font sizes. Keep amount, state and source readable together. Announce selection, expanded state and changed results to TalkBack. Respect reduced motion.

## 01 Welcome

Show **1 of 2**, “Your spending stays yours.” and the dark sample panel. Label the 22 Nov card **Sample ledger**. Neem Café ₹250 and Gulmohar Metro ₹600 total ₹850. This is an illustration and must never seed the user's ledger.

Offer English / हिन्दी and update copy immediately. Keep **Get started** visible. Clarify the offline message with “Your ledger works offline. Optional AI asks before sending.” No account, permissions or cloud call on launch.

## 02 Capture choice

Show **2 of 2** and “How will you add expenses?” Lead with **Use manual entry**. The secondary Notifications card reads **Optional** and offers **Set up notifications**.

Explain the scope of Android access, supported sources and local filtering before opening system settings. Allow app selection, Back and skipping. On return, show enabled, denied or unavailable with a manual path in every case. Granting access never enables microphone use or cloud processing.

## 03 Today

1. Title and **Add expense**. Keep Settings secondary.
2. Dark **Recorded spend** card with Week / Month, ₹1,788, 16–22 Nov 2026 and “After ₹20 refund.” Show one segmented bar labeled Food ₹900, Transport ₹600, Groceries ₹288. Period changes update the card, reviews, recent list and explanation together.
3. Amber **Check 1 possible duplicate** with “Neem Café · ₹250 not counted.” Give unresolved items priority over planning. Hide the banner when resolved.
4. **Recent transactions** with View all. Show the recorded ₹250 and ₹600 rows. Keep the unresolved alert in its own banner.
5. Mint **₹200 potential savings** with “₹50 less on 4 café visits next month.” Open the editable scenario. End with **How was my spend calculated?**

On a fresh ledger show “No expenses recorded yet” and Add expense. Offer **Set a spending target** when assumptions are missing. When capture pauses, show the last active time and incomplete coverage. The paused state never blocks manual entry.

## 04 Transactions

Keep **Add expense**, local merchant or amount search and **All / Review / Expenses / Refunds**. Group the [canonical rows](PRODUCT_SPEC.md#canonical-week) by date in descending time order. All shows ₹850, ₹638 and ₹300 for the three days. During filtering, label totals as full-day totals or hide them to avoid implying a filtered sum.

Use amber and **Review** for the 18:43 candidate, **Recorded** for the 18:42 manual entry and **+₹20 Refund** for the credit. Keep Excluded, Pending and Failed legible. Open normalized details for corrections and show a clear-filter action for no matches. Never reveal raw alerts.

## 05 Review

Ask **One expense or two?** Explain “Same café and amount, one minute apart. The alert stays out until you decide.” Compare Manual entry ₹250 at 18:42 **Counted** with Notification ₹250 at 18:43 **Not counted**. Stack these panels at narrow widths.

| Action | Visible result |
|---|---|
| Edit alert details | Change normalized details and refresh both previews before confirmation. |
| Mark as duplicate | Count the manual entry only. Preview ₹1,788 week total. |
| Keep both expenses | Count both. Preview ₹2,038 week total. |
| Decide later or Back | Return unchanged with the alert still under review. |
| Undo after a decision | Restore the prior state, totals and review banner. |

Keep both records. Return to the originating list after a decision and announce the result. A category-only edit updates affected groups without changing the total.

## 06 Save plan

Lead with **Potential savings in December** and ₹200. Show ₹250 now, ₹200 cap and ₹50 less on one labeled bar. Use editable numeric controls for **Current cost**, **Spending cap** and **Planned visits**. Support direct entry and labeled plus/minus buttons. Recalculate in place without shifting focus.

Four visits at ₹50 less give ₹200. Two give ₹100. If the cap exceeds current cost, show ₹0 potential reduction. Explain invalid input inline. Keep **Actual savings aren’t measured yet** separate from the projection. **Set this plan** persists the reviewed values. Offer Edit plan and End plan after confirmation. Leave the Local coach shortcut in the header.

## 07 Local coach

Show **Calculated on this phone** and “Uses only your ledger. No online chat.” Use expandable bilingual questions and bundled answers. Match the board's expanded spending and savings examples and collapsed review question. Let the selected language lead.

| Question | Local evidence |
|---|---|
| How was my spend calculated? · मेरे खर्च का हिसाब कैसे हुआ? | 16–22 Nov 2026. ₹1,808 − ₹20 = ₹1,788. Explain exclusions and link to Transactions. |
| How could I save ₹200? · मैं ₹200 कैसे बचा सकता हूँ? | ₹50 less × 4 café visits. Name the future month and link to Save plan. |
| Why is an entry in review? · इस खर्च की जाँच क्यों करनी है? | Show the matching evidence and open Review if unresolved. |

Replace sample values with the selected period and draft. When evidence is missing, explain what to add. Keep the optional AI assistant link visually separate from the offline answers.

## 08 AI assistant

![Opt-in assistant with voice entry, spending coach and listening](design/PaisaPilot-AI-Assistant-Opt-in.png)

Show a back arrow, **Cloud features are optional** and “Review what is sent before continuing.” Match the example card order. Label illustrative transcripts and wording as examples and replace them with actual results only on success. Keep the footer **Ledger on device · cloud actions ask first**.

| Card | Interaction | Alternative |
|---|---|---|
| **Saaras · voice entry** | Record voice → explain and request microphone access → record and stop → replay or discard → approve clip → review transcript → edit fields → Save expense. Example “₹250 at Neem Café.” | Denied, offline or unclear speech → enter manually. Preserve any existing draft until replacement is confirmed. |
| **Sarvam 105B · spending coach** | Choose spend or plan → inspect selected figures → approve summary → display validated explanation with the local formula. Example “Try a lower café cap.” | Unsupported response, timeout or changed figures → show current local explanation. |
| **Bulbul · listen** | Expand → select exact passage and language → approve text → play or stop. | Keep the passage readable when playback fails. |

**Approval sheet.** Name the operation, what will travel through the PaisaPilot relay to Sarvam, why it is needed and how it may be retained. Render the [approved fields](PRODUCT_SPEC.md#assistant-contract) or offer local audio playback. Provide **Cancel** and a specific button such as **Send summary once**. Microphone access, recording, card expansion and prior approvals are separate from this decision.

**Request states.** Disable duplicate submissions while sending. On cancellation before send, discard approval. After send, allow stopping playback or dismissing the result without suggesting the request can be recalled. On failure, show the local option first. Retry requires another preview. No automatic transition from a transcript to 105B or from an answer to Bulbul.

## Supporting screens

- **Expense editor** — Amount in ₹, merchant, date/time, category and kind, with Save expense and Discard. Show inline errors, flag possible matches and offer Undo after save. Voice is always optional.
- **Settings and safety** — Language, source selection, pause, access status, system revocation, optional assistant controls, privacy explanation and confirmed erase. Turning off cloud actions clears outstanding approvals. Explain that erase removes the local copy and cannot recall earlier requests.
- **Locked or invalid key** — Stop capture, hide sensitive values, explain the recovery limit and require explicit confirmation before reset.
- **Judge demo** — Persistent Fictional demo data banner, replay and reset controls, preset inputs, visible live or fallback labels. Never request microphone or notification access in the browser.

## Acceptance walkthrough

1. At 392dp compare all eight screens against the supplied images. Check order in grayscale. Test 320, 360 and 412dp widths up to 200% font scale in English and Hindi. Verify matra clearance, currency grouping, focus order, 48dp targets and labeled controls.
2. Complete setup with permissions declined. Add a manual item offline. In the separate fictional scenario, ask a first-time user to identify the recorded amount and next action within ten seconds. Record observed results.
3. Find N1 through search and Review. Try both decisions, Undo and Decide later. Confirm navigation restores context and all weekly views agree.
4. Change four visits to two. Verify the projection and Local coach change together before saving. Leave an unconfirmed edit and verify the saved plan is unchanged.
5. Open every AI card and cancel each preview. Verify zero requests. Approve a fictional example, change the selection and check stale results cannot replace new content. Deny the microphone, simulate offline and check manual and local alternatives.
6. Confirm an authorized voice result still requires review, a second tap cannot save twice and listening requires fresh approval. Repeat with TalkBack.

## Design references

- [Ronas IT: Spending Tracker](https://dribbble.com/shots/17143552-Spending-Tracker-App) — a friendly onboarding and readable transaction timeline; adapt clear separation between introduction and activity.

- [Keitoto: Budget & Expense Tracker](https://dribbble.com/shots/27750473-Budget-Expense-Tracker-UI) — light canvas, category limits and fast numeric input; adapt a focused savings control.

- [MakeMeBirthday Finance Tracker](https://dribbble.com/shots/27742460-MakeMeBirthday-Finance-Tracker) — goal-oriented daily metric; connect home to one actionable target.

- [GOAT AI Savings Goals](https://dribbble.com/shots/27348031-GOAT-AI-Savings-Goals-App) — small habits and progress; use concrete and editable savings assumptions rather than opaque AI scores.

- [Fold Android](https://fold.money/releases/android/1-9-4) — recognizable category icons and drilldown for an Indian audience; avoid a big banking dashboard.

- [Monzo Trends](https://monzo.com/help/monzo-perks/trends-spending-and-balance-web) — separate period, category and target; never imply a bank balance or full spend coverage.

- **Additional references used for review:** [Paisa Budget App](https://dribbble.com/shots/26929297-Paisa-budget-app-ui), [Personal Spending Tracker](https://dribbble.com/shots/24992161-Personal-Spending-Tracker-Mobile-App), [Monarch Budget Details](https://mobbin.com/explore/screens/7cf520fb-6839-490d-87c4-b95ac02b9a18), [Monzo category editing](https://monzo.com/help/monzo-plus/advanced-budgeting-custom-categories), [YNAB target progress](https://www.ynab.com/whats-new/noticed-a-change-to-your-progress-bars). Reference patterns only; use our own brand and screen composition.
