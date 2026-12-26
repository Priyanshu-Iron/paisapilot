# PaisaPilot app

Flutter app for Android and iOS, plus a browser demo that only ever holds sample data.

```bash
flutter pub get
flutter test
flutter run -d chrome                 # sample week, nothing is stored
flutter run -d <your phone>           # encrypted ledger on the device
```

The assistant is left out unless the build is given a gateway address. The address isn't a secret. Never build an access code or key into the app:

```bash
flutter run -d chrome --web-port 8080 --dart-define=PAISAPILOT_GATEWAY=http://localhost:8000
```

A release accepts only an https address with nothing after the host. On Android, that address is also what adds the internet permission, through `android/app/src/gateway`. A person then connects in Settings with an access code.

`test_live` runs the phone app from its entry point against a gateway on this computer, and makes one real 105B call. `flutter test` doesn't include it. [`live_gateway_check.py`](../gateway/scripts/live_gateway_check.py) starts it with `PAISAPILOT_APP_CHECK=1`.

For a hosted demo, add `--no-web-resources-cdn` to `flutter build web` so that the page loads nothing from other sites.

| Folder | What it does |
| --- | --- |
| `lib/domain` | Money, dates, matching, categories and savings. Plain Dart with no network or storage. |
| `lib/capture` | Reads a payment alert into an entry, then drops the text. |
| `lib/discovery` | Lists the UPI apps on an Android phone. It can't read their alerts. |
| `lib/assistant` | Holds the connection, sends approved words or choices to the gateway and checks the answer. |
| `lib/data` | Encrypted SQLite, the device key and the stored access code. |
| `lib/app` | One controller that every screen reads from. |
| `lib/ui` | Screens. |
| `lib/demo` | The sample week and alerts, and the voice samples. |

First-launch setup is in `lib/ui/setup_screen.dart`, and `lib/ui/device_app.dart` decides who sees it. The browser demo never does. To see it again on a phone, use **Erase everything** in Settings, which also deletes that phone's ledger.

Text that exists in both languages is in `lib/ui/strings.dart`. When you translate more, update the sentence there that tells people what is in Hindi.

`assets/shared` and `assets/voice` hold copies of the files in `/shared`. `assets/voice` and `assets/demo` are bundled for the web only, so phone builds don't carry the recordings. After changing those, run `tool/sync_shared.sh`.

## Android beta signing

The public [v0.2.0 beta](https://github.com/Priyanshu-Iron/paisapilot/releases/tag/v0.2.0) is built without a gateway define or internet permission. A local reproducible Flutter build uses the developer debug signing configuration; the published APK was separately signed with a dedicated release certificate using Android SDK `apksigner`, then verified with `apksigner verify`, `zipalign -c -P 16 4`, and SHA-256. Keep the maintainer release key and password outside Git; future release updates must use the same release key. Never use the debug key for a public release. No app-store account is needed for this GitHub beta. The signed beta cannot update a debug build; do not uninstall a debug app if you need its local ledger.
