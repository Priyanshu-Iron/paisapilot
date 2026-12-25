# UPI app discovery

**Lists the UPI apps on an Android phone, including bank apps, so a person can say which ones they use**

[Product rules](PRODUCT_SPEC.md) · [Build plan](README.md)

> Not verified yet. This was written without Flutter, Gradle or a phone available. Run the [checks](#checks-to-run) before relying on it.

## How it works

| Part | File | What it does |
|---|---|---|
| Manifest | `AndroidManifest.xml` | One `<queries>` intent: `ACTION_VIEW`, scheme `upi`, host `pay`. No `QUERY_ALL_PACKAGES` |
| Native | `upi/UpiApps.kt`, `upi/UpiAppsChannel.kt` | Asks `PackageManager.queryIntentActivities` for `upi://pay`. Returns each enabled, installed app with a public handler once |
| Bridge | `lib/discovery/upi_discovery.dart` | `UpiDiscovery`: checking, ready, unavailable or unsupported |
| Data | `lib/domain/payment_app.dart` | `PaymentApp`: package and cleaned name |
| Control | `lib/ui/upi_app_picker.dart` | `UpiAppPicker`: a switch for each app |
| Fixture | `test/fake_upi_apps.dart` | Stands in for Kotlin. Its bank package names are made up |

The channel is `paisapilot/upi_apps`. Its only method is `installed`, which returns `[{package, label}]` or the error `discovery_unavailable`.

## Rules

- **Finding an app doesn't make it readable.** `supportedSources` in Kotlin and `AlertParser.platforms` in Dart still name the same four apps. Every other app is manual only, including every bank app.
- **Nothing is opened or paid.** The link that is looked up has no payee or amount, and the channel has no method for opening an app.
- **Nothing is sent.** The list stays in memory. Only apps the person picks are saved, in the encrypted ledger. A Sarvam request has no field for them.
- **A refresh never changes a choice.** An app that was picked and then uninstalled stays on, marked "Not found on this phone", until the person turns it off. If the look fails, no app is called missing.
- **Names are not trusted.** Kotlin cuts them to 100 characters. Dart removes hidden characters and keeps 40. The four readable apps always show our own name for them, matched by exact package.
- **No icons.** Android decodes another app's icon before its size can be limited, so the list uses names only.

An app is listed because it says it handles UPI links. That doesn't prove it is a real payment app, and a bank app that doesn't register `upi://pay` won't be listed. Apps in a work profile or a cloned space aren't listed either.

## Stored fields

| Field | Where | Older data | Older app version |
|---|---|---|---|
| `payment_app` | An entry, only when `payment_platform` is `otherUpi` | Missing, so it shows "Other UPI" | Ignores it and shows "Other UPI" |
| `payment_apps` | Settings, as `[{package, name}]` | Missing, so the list is empty | Ignores it |

The database version stays at 1. An older app version drops both fields the next time it saves.

An entry keeps the name it was saved with, even if the app is renamed or removed from the list.

## Connecting it to onboarding and Settings

Nothing shows `UpiAppPicker` yet, so no app can be picked and Paid via looks the same as before. `MainActivity` already opens the native channel.

1. In `launch_device.dart`, make one `UpiDiscovery(supported: Platform.isAndroid)` and pass it down next to `DeviceCapture`. Don't make it inside `build`.
2. Show the picker where it rebuilds when the ledger or capture changes:

   ```dart
   UpiAppPicker(
     discovery: discovery,
     sources: capture?.status?.chosen,
     saved: controller.data.paymentApps,
     onSource: (package, on) => capture?.choose(package, on: on),
     onManual: (app, on) => controller.usePaymentApp(app, on: on),
   )
   ```

3. Use it in place of the four switches in `CaptureSettings`, not beside them, or PhonePe and the others appear twice. The switches also list readable apps that aren't installed, and the picker doesn't. `capture_settings_test.dart` expects the current switches, so its app list tests need updating.
4. Keep the notification access step separate. Picking only manual apps must not lead to it.

The picker refreshes itself when it appears and when the person comes back to PaisaPilot. `DeviceApp` needs no change for that.

**Likely merge overlaps:** `MainActivity.kt`, `launch_device.dart`, `ledger_store.dart` and `ledger_controller.dart`. If onboarding adds its own `LedgerData` setting, keep both, and give both a value in the "every setting survives a restart" test.

**Adding a fifth readable app** means changing `supportedSources`, the manifest's `<package>` list, `AlertParser.platforms` and `PaymentPlatform` together, after its parser is tested on made-up alerts. People who had picked it as a manual app must still turn its alerts on themselves.

## Checks to run

```bash
cd app
flutter pub get --enforce-lockfile
dart format .
flutter analyze
flutter test
flutter build apk --debug --target-platform android-arm64
cd android && ./gradlew :app:testDebugUnitTest
```

`ManifestTest` reads only our own manifest. After the build, check that no plugin added a permission: `aapt2 dump permissions build/app/outputs/flutter-apk/app-debug.apk`, run from `app`.

Then, on a phone:

- [ ] Bank apps that handle UPI links are listed, and apps that don't are not
- [ ] Installing and uninstalling an app shows up after switching back to PaisaPilot
- [ ] A picked app that was uninstalled can be turned off
- [ ] Choices survive an app update
- [ ] The list opens without a visible stutter
