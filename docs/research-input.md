# Evidence and constraints — 24 December 2026
> **Historical notes.** The [revised build plan](README.md) and [assistant contract](PRODUCT_SPEC.md#assistant-contract) supersede the early scope decisions below. The current design allows individual, approved cloud actions in Android. Public replay remains fictional. Recheck event and provider details at kickoff.

This is a solo project with a five-day build window. Prepare docs only, not implementation before the Dec 25 kickoff. The chosen track is Save More Money. Working concept: PaisaPilot, household bill comparison and evidence-backed spending decisions. No use of private bank/email data. No secrets or account access requests. Prepare plan around synthetic or user-consented redacted receipts with deterministic arithmetic. This is not financial advice.

Primary sources checked on 24 Dec:
- Official event https://www.sarvam.ai/year-end-hackathon — Dec 25–30, online, solo/max four, open to all, eight tracks (seven resolutions plus exclusive Beta Testers), one track each, each has one winner. Leaderboard 10%, judges 90%; at least one Sarvam product. Public repository, genuine daily commits, updates with registered email, social posts tracked through form; final submission details shared on Discord before Dec 30. Current product feedback form offers 10 points once. Do not assume unlisted rubric, total points or final submission cutoff time. Official event describes kickoff Dec 25; no pre-kickoff implementation. Event registration confirmation asks Indus login before Dec 25 for hackathon credit allocation; actual credits unverified.
- Event https://luma.com/b6qvpfh5. Seven resolution names: Read More Books, Hit the Gym, Save More Money, Learn a New Skill, Stop Procrastinating, Call Family More, Post More Online. Beta testers involves early Bulbul v4 Pro, not required for Save More Money.
- https://docs.sarvam.ai/doc-ai/extract/overview — schema-driven document fields, tables, JSON/CSV/XLSX, source locations. https://docs.sarvam.ai/api/api-guides-tutorials/document-ai/how-to/extract — per-field confidence and source boxes, test schema; preserve user correction and raw input references.
- https://docs.sarvam.ai/api/api-guides-tutorials/speech-to-text/overview — Saaras v4, 22 Indic languages and English, REST up to 30sec, code-mixed mode; do not claim all dialects supported.
- https://docs.sarvam.ai/api/token-factory/chat-completions — Sarvam 105B structured output and tool calls, validate JSON with Pydantic. Model should describe rather than compute savings or fabricate alternatives. 
- https://docs.sarvam.ai/api/api-guides-tutorials/models — Bulbul v4 Flash useful for TTS; use available official model names and request fields from docs during implementation. Pro beta optional.
- https://docs.sarvam.ai/api/getting-started/pricing — ₹100 signup credits for verified user; event credits are additional if allocated, balance must be checked; quota 402, rate limit 429. Do not purchase credits.
- https://fold.money/faq and https://www.axio.co.in/faq — incumbent apps already track/categorise recurring payments. Avoid general tracker. Distinguish decisions based on actual receipts, comparable unit-price/tax/pack/quantity, specific household constraints, and evidence; no unsupported claims of uniqueness or real live price availability.

- https://docs.sarvam.ai/doc-ai/extract/response-format — separate one Extract job per receipt; multiple inputs are merged and overlapping fields may be resolved from either. Retain source identity, page and bounding box. Review partial results.
- https://docs.sarvam.ai/doc-ai/resources/data-retention — Sarvam Document AI's default upstream retention was read as 45 days for both documents and results. On 29 December, https://docs.sarvam.ai/api/platform/data-retention said data is kept with no end date until an owner sets a period, with no Document AI override yet, and Sarvam's privacy policy said 30 days after last access by default. Document AI's page still said 45 days. Which one applies to our account is unverified. Public MVP synthetic-only; deleting local files does not guarantee provider deletion.

## December 24 redesign research — capture to actionable savings

- NPCI official monthly UPI statistics: https://www.npci.org.in/product/upi/product-statistics — Nov 2026, 24.715 billion transactions, ₹31.13 lakh crore value, 763 banks (not addressable user count).
- Axio: https://www.axio.co.in/blogs/managing-money-with-axio — SMS-based automatic tracking, categorization and budgets already exist.
- Fold: https://fold.money/faq — AA-based bank connection, automatic categories, recurring bills and AI chat.
- NPCI MyUPI: https://www.npci.org.in/product/myupi.html — multilingual unified UPI assistance/history/mandate features on supported routes. A unified history alone is not novel.
- Android notification service: https://developer.android.com/reference/android/service/notification/NotificationListenerService — explicit user-enabled access; only scoped, supported payment notifications; no historical transaction database.
- Android 15 privacy: https://developer.android.com/about/versions/15/behavior-changes-all — detected OTP redaction; no bypass.
- SMS permission exception: https://support.google.com/googleplay/android-developer/answer/10208820?hl=en — conditional Google Play approval for core money-management use; defer direct SMS and do not use notification access to circumvent restrictions.
- Android Sharesheet: https://developer.android.com/develop/ui/compose/sharing/receive — user-directed text import, confirmation/edit fallback.
- Google Play User Data policy: https://support.google.com/googleplay/android-developer/answer/10144311 — privacy, disclosure, consent and sensitive financial information handling.
- Sahamati FIU onboarding: https://sahamati.org.in/financial-information-user-fiu/ — regulated participant requirements; no direct production AA integration at hackathon.
- Sarvam structured outputs: https://docs.sarvam.ai/api/token-factory/chat-completions — schema validate explanations; all math remains deterministic.

Earlier decision (superseded) — private native capture is time-boxed, web demo always uses synthetic data, prioritize ledger -> savings action -> Sarvam 105B; receipt comparison, voice, and native capture after core stability. No app code before kickoff.

## Earlier offline-only design (superseded)

- https://developer.android.com/privacy-and-security/keystore — non-exportable keys and hardware-backed protection when supported; verify security level/device constraints.
- https://developer.android.com/privacy-and-security/cryptography — authenticated AES-GCM and secure key handling.
- https://developer.android.com/identity/data/autobackup — explicitly exclude database/key material from cloud and device transfer.
- https://developer.android.com/training/data-storage/room — Room is a SQLite abstraction, not encryption; verify a compatible encrypted SQLite integration or authenticated encrypted record storage before using real data.

Earlier decision (superseded) — private Android mode has no INTERNET permission, no central database, no personal model inputs. Offline rules and bundled generic AI-generated templates apply locally. Public web demo is stateless and only uses server-controlled synthetic events/receipts/audio. Four planned Sarvam products are labeled at their respective synthetic demo touchpoints. No implementation yet.
