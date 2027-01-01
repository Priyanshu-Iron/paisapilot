# SMS money management review draft

**Internal proposal, 1 January 2027. No permission requested or approved.** The [Play SMS policy](https://support.google.com/googleplay/android-developer/answer/10208820?hl=en) lists both `READ_SMS` and `RECEIVE_SMS` under SMS-based money management. The exception depends on review. The [declaration instructions](https://support.google.com/googleplay/android-developer/answer/9214102?hl=en) cover active test tracks too. Keep every distributed build permission-free. Recheck policy and the review process before preparing any permission-bearing artifact. Do not submit this draft as evidence of a working Android integration.

## Run the isolated preview

From `app/` with the locked dependencies, run the widget test against the debug entrypoint.

```sh
flutter test --no-pub --dart-define=PAISAPILOT_DEVICE_TEST=true \
  --dart-define=PAISAPILOT_SMS_LAB=true test/capture/sms_lab_test.dart
```

Both defines and debug mode are required. The normal entrypoint never imports the preview. For any later Android QA use a disposable emulator and verify the existing `.devicetest` application ID suffix before installation. Never use an owner's inbox, payment apps or notifications.

- Start with no issuers selected and both scopes off. Declining clears the selection. Select Sample Card and seven days to see a ₹160 café purchase. Select Sample Bank and 30 days to include a ₹20 repair from ten days ago.
- Future alerts can run alone. Simulate arrivals, pause, resume and revoke. Pause keeps the preview but excludes the gap. Revoke or a fresh launch clears the session. History runs once over the interval starting at the selected cutoff and ending just before consent.
- The demo uses an in-memory ledger and a fixed clock. Only two exact fictional headers and a small set of full English transaction formats are recognized. Unknown templates are dropped. A header does not prove authenticity. The preview cannot be used to connect an inbox.
- Tests inject fictional bank alerts and statement entries alongside SMS. Common references combine by direction. Uncertain matches stay in Review. A known time uses a ten-minute window. Compare a day-only statement across that IST day. Refunds offset an eligible purchase and card bill payments contribute zero.

## Proposed declaration text for a future approved integration

**Core purpose.** PaisaPilot helps people track spending and manage budgets. Bank and card SMS can report purchases missing from app alerts, particularly card purchases. Manual entry, share, paste and statements remain available if the person declines.

**History.** Request `READ_SMS` only after a person chooses issuers and asks for a one-time 7-day or 30-day import. Query the selected dates and headers first. Read bodies only for eligible rows. Stop at the cutoff and stop on denial, cancellation or revocation.

**New transactions.** Request `RECEIVE_SMS` independently after the person enables future messages. Check the selected issuers and effective start time. Never replay a pause interval. No send, write, MMS, call log, accessibility or messaging-notification access.

**Data handling.** Discard personal texts, codes, requests, promotions and unrelated messages. Extract only payment fields and issuer on device. Exclude raw content, sender addresses and account or card numbers from storage, diagnostics, analytics and backups. Never send SMS or derived information to the gateway, AI or any third party. Recheck live consent at the write boundary. Explain how to stop access, remove imported records and erase the ledger.

## Before review

1. Confirm eligibility, necessity of each scope, Android permission behavior, distribution path and the proposed disclosure with privacy and Play reviewers. Document why user-initiated import alone is insufficient for the requested use.
2. Review the issuer registry, redaction, replay protection and handling of missing messages. Prove that SMS data and resulting aggregates cannot reach AI, analytics, exports or home-screen surfaces accidentally. A real ledger integration needs source tracking after merges and undo.
3. Verify denial, partial grants, revocation in Android settings, process death, erasure, data retention and no network traffic on disposable test devices. Inspect all merged manifests and final packaged permissions. Preserve a permission-free fallback.
4. Prepare accurate store copy, an updated privacy policy and Data safety answers. Provide reviewer steps and a video using fictional data that shows the actual feature and OS prompts. The current mock cannot substitute for that evidence. Complete the Play declaration for the reviewed scope only and re-evaluate it on changes.
