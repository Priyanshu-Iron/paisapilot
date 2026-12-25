# PaisaPilot app

Flutter app for Android and iOS, plus a browser demo that only ever holds sample data.

```bash
flutter pub get
flutter test
flutter run -d chrome                 # sample week, nothing is stored
flutter run -d <your phone>           # encrypted ledger on the device
```

The assistant is left out unless the build is given a gateway address:

```bash
flutter run -d chrome --web-port 8080 --dart-define=PAISAPILOT_GATEWAY=http://localhost:8000
```

For a hosted demo, add `--no-web-resources-cdn` to `flutter build web` so that the page loads nothing from other sites.

| Folder | What it does |
| --- | --- |
| `lib/domain` | Money, dates, matching, categories and savings. Plain Dart with no network or storage. |
| `lib/capture` | Reads a payment alert into an entry, then drops the text. |
| `lib/discovery` | Lists the UPI apps on an Android phone. It can't read their alerts. |
| `lib/assistant` | Sends approved words to the gateway and checks the answer. |
| `lib/data` | Encrypted SQLite and the device key. |
| `lib/app` | One controller that every screen reads from. |
| `lib/ui` | Screens. |
| `lib/demo` | The sample week and alerts. |

`assets/shared` holds copies of the files in `/shared`. After changing those, run `tool/sync_shared.sh`.
