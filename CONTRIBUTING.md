# Contributing to PaisaPilot

Thanks for helping make private expense tracking better. PaisaPilot is an early hackathon beta: please discuss substantial changes in an issue before implementing them. Follow our [code of conduct](CODE_OF_CONDUCT.md) and [product rules](docs/PRODUCT_SPEC.md).

## Get started

1. Read the [README](README.md) and [roadmap](docs/ROADMAP.md). Fork the repository and make a topic branch from `main`.
2. Run `flutter pub get --enforce-lockfile` in `app`, then `dart format .`, `flutter analyze`, and `flutter test`.
3. For Android changes, build the debug APK and run `./gradlew :app:testDebugUnitTest` from `app/android` with JDK 21 and Android SDK. For gateway changes, run `uv run pytest` in `gateway`. For web changes, run `python3 site/check.py` and `bash site/build.sh` from the repository root.
4. Add relevant regression tests, describe what you verified and could not verify, and open a small pull request. All new code must pass CI before merging.

## Safety and privacy

Never submit real transaction records, notifications, UPI references, bank credentials, audio, screenshots containing personal data, API keys or signing material. Use made-up fixtures. No central ledger, broad app inventory or SMS access. Explicit user approval is required for capture, and Sarvam requests may contain only the allowed synthetic or generic input. Do not publish new product claims without evidence. Report vulnerabilities privately through [SECURITY.md](SECURITY.md).

Contributions are covered by the project's [MIT license](LICENSE). Disclose meaningful AI-assisted work honestly and make sure your changes are reviewed and tested. No paid service or app-store account is required to contribute.
