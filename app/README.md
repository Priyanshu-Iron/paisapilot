# PaisaPilot app

Flutter app for Android and iOS, plus a browser demo that runs the same app on a pretend phone.

```bash
flutter pub get
flutter test
flutter run -d chrome                 # pretend phone, nothing is stored
flutter run -d <your phone>           # encrypted ledger on the device
```

## Sarvam in a build

A build is offline unless you say otherwise. Never build an access code, trial pass or key into the app. None of these settings is a secret:

| `--dart-define` | What people can choose |
| --- | --- |
| Nothing | Offline only |
| `PAISAPILOT_BYOK=true` | Their own Sarvam key, or offline. Needs no gateway |
| `PAISAPILOT_GATEWAY=https://…` and `PAISAPILOT_TRIAL=true` | A free trial, or offline. The gateway has to [allow trials](../gateway/README.md#free-trials) |
| All three | A free trial, their own key, or offline |
| `PAISAPILOT_GATEWAY=https://…` alone | An access code in Settings, for testers |

A release accepts only an https address with nothing after the host. On Android, `android/app/src/online` adds the internet permission only to a release with a gateway or `PAISAPILOT_BYOK=true`. A release with a trial but no gateway doesn't build. The microphone, reminder and Quick Settings tile come with the same releases. An offline release has none of them and asks for no permission. The browser demo ignores the trial and key settings. Without a gateway, Sarvam is pretend there and prepared examples answer. With one, it connects with an access code:

```bash
flutter run -d chrome --web-port 8080 --dart-define=PAISAPILOT_GATEWAY=http://localhost:8000
```

`test_live` runs the phone app from its entry point. `flutter test` leaves it out, because three of its four files make a real 105B call. [`live_gateway_check.py`](../gateway/scripts/live_gateway_check.py) and [`live_choice_check.py`](../gateway/scripts/live_choice_check.py) start them. `screenshots_test.dart` makes no request, and draws most of the pictures in `docs/design/app`.

### On a phone

`sh tool/device_test.sh` tests the encrypted ledger on a connected, unlocked Android phone. It checks the package and manifest before installing `io.github.priyanshuiron.paisapilot.devicetest` with made-up payments. It refuses a pre-existing QA installation and removes its own installation afterwards. Use a disposable emulator where possible. The debug QA overlay removes the real listener and share targets. Flutter retains its debug VM connection. Assistant settings are rejected. Set `ANDROID_HOME` and `JAVA_HOME` first.

Without a phone, the [Simulators workflow](../.github/workflows/ios.yml) goes through Ask your money and a week on Save on an iPhone simulator and an Android emulator, with made-up payments and a stand-in for Sarvam. It also runs the ledger test on the emulator. Start it by hand on GitHub.

**Don't use `flutter test -d` or `flutter run` on a phone that has the real PaisaPilot.** Flutter can uninstall it, and the ledger goes with it.

### Before a release

The [Release candidate workflow](../.github/workflows/candidate.yml) runs on a branch that is about to become a release. It holds no signing key.

- **It builds** the separate test app and the release, unsigned, with the three settings below. [`tool/check_apk.py`](../tool/check_apk.py) compares what the release declares with the last published APK: the package, a later version code, and the same permissions, components and actions, with everything its dependencies add. Anything to do with text messages fails.
- **The test app on an emulator.** `tool/device_test.sh` as above, then [`tool/update_test.sh`](../tool/update_test.sh), which installs this version's test over the last release's test and reads the ledger that one saved.
- **The release on an emulator.** [`tool/release_apk_test.py`](../tool/release_apk_test.py) taps through setup, adds one made-up expense, stops the app and opens it again. Android installs no unsigned APK, so this uses a copy signed with a key that is made for the check and thrown away.

The signed file is tried last. After signing, `tool/apk_signature.py take` writes out what the signing added. The Simulators workflow, started with that, puts the signed APK together again from the unsigned one, checks its SHA-256 and certificate, and installs it over the last published APK on an offline emulator. A signature is part of every published APK and is not a key.

For a hosted demo, add `--no-web-resources-cdn` to `flutter build web` so that the page loads nothing from other sites.

| Folder | What it does |
| --- | --- |
| `lib/domain` | Money, dates, matching, categories, insights, savings and the answers in Ask your money. Plain Dart with no network or storage. |
| `lib/capture` | Reads a payment alert into an entry, then drops the text. Also reads CSV and Excel statements, takes in shared screenshots, PDFs and recordings, and turns Sarvam's reading of them into payments to check. |
| `lib/discovery` | Lists the UPI apps on an Android phone. It can't read their alerts. |
| `lib/assistant` | Holds the connections, sends what was approved to the gateway or straight to Sarvam, and checks the answer. |
| `lib/data` | Encrypted SQLite, the device key and the stored access code, trial pass or Sarvam key. |
| `lib/app` | One controller that every screen reads from. |
| `lib/ui` | Screens. |
| `lib/demo` | The browser demo: a pretend Android and Sarvam behind the app's own channels and clients, the sample week and alerts, and the voice samples. Also the judges' page for missed payments. |

First-launch setup is in `lib/ui/setup_screen.dart`, and `lib/ui/device_app.dart` decides who sees it. The browser demo starts with it too, and **Start again** in its menu goes back there. To see it again on a phone, use **Erase everything** in Settings, which also deletes that phone's ledger.

### Languages

`lib/ui/strings.dart` lists every translated text, with English and Hindi. The other nine languages are in `lib/ui/languages/`, one file each. They extend `SafetyInEnglish`, which keeps consent, keys, erasing, recovery and Settings in English, so only the everyday texts are theirs to write. A language that misses one doesn't compile.

- **A new text** goes into `Strings`, `_English` and `_Hindi`, then either into all nine files or into `safety_in_english.dart`. Add it to `test/everyday_texts.dart` if it's an everyday one.
- **A new language** needs a value in `AppLanguage`, its own file, month and day names from CLDR and a font for the web demo in `assets/demo/`.
- **When a screen moves from English to a language**, change `languageCoverage`, the sentence under the language choice.

`test/ui/languages_test.dart` checks that every text is there, in the right script and with its amounts, and opens the everyday screens in each language on a 320 px phone at 200% text. It can't tell whether a translation is good.

`lib/launch_live.dart` has its own `main` and is the judges' page at `/live/`. It's the only code that opens a browser's file chooser or microphone, and phone builds don't include it. `tool/make_samples.py` draws its images.

`assets/shared` and `assets/voice` hold copies of the files in `/shared`. `assets/voice`, `assets/demo` and `assets/samples` are bundled for the web only, so phone builds don't carry the recordings. After changing those, run `tool/sync_shared.sh`.

## Android beta signing

The public [v0.6.0 beta](https://github.com/Priyanshu-Iron/paisapilot/releases/tag/v0.6.0) is built with all three Sarvam settings, so it has internet permission and starts offline:

```bash
flutter build apk --release \
  --dart-define=PAISAPILOT_GATEWAY=https://paisapilot-gateway.onrender.com \
  --dart-define=PAISAPILOT_TRIAL=true --dart-define=PAISAPILOT_BYOK=true
```

Release builds have no signing configuration, so this produces an unsigned APK. Debug signing is reserved for development. The published v0.6.0 APK was built unsigned by the [Release candidate workflow](../.github/workflows/candidate.yml), then signed on the maintainer's computer with the dedicated release certificate using Android SDK `apksigner`, and verified with `apksigner verify`, `zipalign -c -P 16 4`, [`tool/check_apk.py`](../tool/check_apk.py) and SHA-256. Keep the maintainer release key and password outside Git. Verify the [published signer and package](../docs/reliability-roadmap.md#signing-continuity) before any future update. Never use the debug key for a public release. No app-store account is needed for this GitHub beta. The signed beta cannot update a debug build. Keep any installation whose local ledger you still need.
