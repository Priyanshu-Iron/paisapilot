# Tracking bank and card SMS: a design for later

**Status: a proposal. Nothing here is built.** PaisaPilot has no SMS permission today. It reads a message only when the person shares or pastes it.

[Product rules](PRODUCT_SPEC.md) · [Security](../SECURITY.md)

## Decision needed

Whether to apply to Google Play for the SMS permissions after the hackathon. Our recommendation is to try it with a small group first, because of two limits:

- **Google may say no.** Play restricts SMS access. It lists ["SMS-based money management"](https://support.google.com/googleplay/android-developer/answer/10208820?hl=en), for "apps that track and manage budget", among its temporary exceptions, each subject to its review and approval. Being on that list isn't approval.
- **SMS will cover less.** From 1 January 2027, commercial banks in India [don't have to send an SMS](https://www.rbi.org.in/Scripts/NotificationUser.aspx?Id=13543) for electronic payments of ₹500 or less. Small UPI payments still need app alerts, statements or typing in.

What SMS would add is mostly card spending, larger debits, and phones where a bank's app sends no alerts.

## What it would do

| Step | Rule |
|---|---|
| **Ask** | Off by default, with its own switch in Settings and never part of setup. A full page comes before Android's own question. It says what is read, what is kept, that nothing is sent, and how to turn it off. **Not now** is as easy to tap as **Turn on**. |
| **Permission** | `RECEIVE_SMS` only, for new messages. `READ_SMS` would open every old message, so it isn't in the first version. Never ask for sending, MMS or call logs. |
| **Sender** | Check the sender before the text. Keep a list, in the app, of the registered sender headers of named banks and card issuers. Drop anything else unread, including every ordinary phone number. The person picks which banks. A header can be faked, so it lowers noise and proves nothing. |
| **Text** | Refuse OTPs, passwords, requests, offers, reminders and limits first, with the same rules as alerts. Then read amount, direction, place, day and reference. A message that isn't clear goes to Review. |
| **Keep** | Only the ledger's own fields, and the name of the bank that reported it. Never the text, the sender's number, or any digit of a card or account. Nothing goes in a log, crash report or file. |
| **Network** | None. Nothing read from an SMS is sent to Sarvam or our gateway, even with approval. |
| **While closed** | Android wakes the app for one message. It goes in the same in-memory queue that alerts use, with only a count kept if the app is stopped. |
| **Turn off** | The switch stops reading at once and links to Android's own setting. Erasing the ledger turns it off too. If Android takes the permission away, the app says so and goes on without it. |

## Counting each payment once

One card payment can arrive as an SMS, a bank app's alert and a payment app's alert.

1. The same reference and direction is one payment.
2. Without a reference, the same amount within 10 minutes is held in Review as a possible duplicate. It isn't dropped, because two teas can cost the same.
3. An SMS never fills in **Paid via**. Only wording such as "using your credit card", without "UPI", means Card.

| Message | Counted as |
|---|---|
| Debit, or card used at a shop | Spending, once |
| Credit | Money in, never spending |
| Refund or reversal | Taken off the purchase it belongs to, or Review if that isn't clear |
| **Paying the card's bill** | Neither spending nor income. The purchases on the card were counted already. If those weren't recorded, the person can say so in Review. |
| Declined, pending, limit, balance or bill due | Not counted |

The share and paste path already has these rules, except the 10 minutes, because a shared message rarely has a time. `test/capture/message_reader_test.dart` has the made-up wordings.

## Before asking Google

- [ ] Real wording from at least five banks and card issuers, given with consent, with every private part replaced before it is saved.
- [ ] A test that OTPs and personal messages are dropped before their text is parsed.
- [ ] A privacy policy, and an in-app notice shown before Android's question. The same page asks for both.
- [ ] A store description that puts tracking spending from bank SMS up front. Google needs the permission to serve the app's main purpose.
- [ ] The Permissions Declaration Form in Play Console, sent again whenever the use changes.
- [ ] A build without the permission that still does everything else, in case Google refuses.
- [ ] The policy read again on that day. This note quotes the page as it was on 29 December 2026.

## Limits outside Play

Google's page is about apps on Google Play. For an APK installed by hand, Android can block sensitive permissions until the person allows them, and Play Protect can warn about the app or block it. We'd explain that and stop there: no steps for getting around either one, and no separate build with more access.

## What we won't do

- Read messages through the Messages app's notifications. That would use one permission to get around the limits on another, and it would see OTPs and personal messages.
- Read the screen through accessibility access.
- Ask to be the phone's default SMS app.
