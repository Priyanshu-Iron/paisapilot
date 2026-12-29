# UPI app discovery

**Lists the UPI apps on an Android phone, including bank apps, so a person can say which ones they use**

[Product rules](PRODUCT_SPEC.md) · [Build plan](README.md)

> Locally analysed, tested and built. Actual installed bank-app detection and capture on a phone remain to be independently verified.

## How it works

| Part | File | What it does |
|---|---|---|
| Manifest | `AndroidManifest.xml` | One `<queries>` intent: `ACTION_VIEW`, scheme `upi`, host `pay`. No `QUERY_ALL_PACKAGES` |
| Native | `upi/UpiApps.kt`, `upi/UpiAppsChannel.kt` | Asks `PackageManager.queryIntentActivities` for `upi://pay`. Returns each enabled, installed app with a public handler once, then any of the ten readable apps that are installed but open no UPI links |
| Bridge | `lib/discovery/upi_discovery.dart` | `UpiDiscovery`: checking, ready, unavailable or unsupported |
| Data | `lib/domain/payment_app.dart` | `PaymentApp`: package and cleaned name |
| Control | `lib/ui/upi_app_picker.dart` | `UpiAppPicker`: a switch for each app |
| Fixture | `test/fake_upi_apps.dart` | Stands in for Kotlin. Its bank package names are made up |

The channel is `paisapilot/upi_apps`. Its only method is `installed`, which returns `[{package, label}]` or the error `discovery_unavailable`.

## Rules

- **Finding an app doesn't make it readable.** Only the ten apps in `supportedSources` in Kotlin, `AlertParser.sources` in Dart and the manifest have a reader: four UPI apps and six bank apps. Every other app is manual only. A bank app with a reader is listed whenever it's installed, even if it opens no UPI links, and asks before its switch turns on.
- **Nothing is opened or paid.** The link that is looked up has no payee or amount, and the channel has no method for opening an app.
- **Nothing is sent.** The list stays in memory. The encrypted ledger keeps only the apps the person turns on, and the name of an app they choose for an expense. A Sarvam request has no field for either.
- **A refresh never changes a choice.** An app that was picked and then uninstalled stays on, marked "Not found on this phone", until the person turns it off. If the look fails, no app is called missing.
- **Names are not trusted.** Kotlin cuts them to 100 characters. Dart removes hidden characters and keeps 40. The four readable apps always show our own name for them, matched by exact package.
- **No icons.** Android decodes another app's icon before its size can be limited, so the list uses names only.

An app is listed because it says it handles UPI links. That doesn't prove it is a real payment app, and a bank app that doesn't register `upi://pay` won't be listed unless its alerts can be read. Apps in a work profile or a cloned space aren't listed either.

## Stored fields

| Field | Where | Older data | Older app version |
|---|---|---|---|
| `payment_app` | An entry, only when `payment_platform` is `otherUpi` | Missing, so it shows "Other UPI" | Ignores it and shows "Other UPI" |
| `payment_apps` | Settings, as `[{package, name}]` | Missing, so the list is empty | Ignores it |

The database version stays at 1. An older app version drops both fields the next time it saves.

An entry keeps the name it was saved with, even if the app is renamed or removed from the list.

## Where it is used

`launch_device.dart` makes one `UpiDiscovery` and passes it through `DeviceApp` to setup and to `PaisaPilotApp`. Every screen shares it. It describes the phone and not the ledger, so erasing the ledger leaves it alone.

| Screen | What it shows |
|---|---|
| Setup, after **Set up payment alerts** | `CaptureSettings`, which starts with `UpiAppPicker` |
| Settings | The same `CaptureSettings` |
| Add expense | Under **Paid via**, just before **Other UPI**: only confirmed installed UPI apps on Android, including supported apps by their canonical names. Generic payment choices remain available when discovery fails |
| Edit, and files or messages to add | The same, plus what was recorded, and **Another app** for the built-in apps that aren't installed, apps that were picked, and apps that earlier payments name |

- **Turning on one of the four readable apps** goes to `DeviceCapture.choose`. If Android can't say which alerts are on, those switches are locked and say so.
- **Turning on any other app** goes to `LedgerController.usePaymentApp`. That keeps it for Paid via, under **Another app** once it is uninstalled, and nothing else. The notification access button stays off until a readable app is on.
- **Continue with manual entry** in setup turns every alert off and keeps the manual apps.
- **Each look at the phone** happens when the picker or Add expense opens, and when the person comes back to PaisaPilot with one of them open.
- **During an erase** the controller refuses new picks, and drops any that were still waiting, so none can reach the new ledger.
- **On iPhone** there is no picker and Add expense offers the built-in choices. The browser demo has no `UpiDiscovery` at all.

**Adding another readable app** means changing `supportedSources`, the manifest's `<package>` list and `AlertParser` together, after its parser is tested on made-up alerts. Take the package ID from the maker's own Google Play page. `source_lists_test.dart` fails if the three lists differ. A bank app goes in `AlertParser.bankApps`, which leaves Paid via empty, because a bank reports a debit whichever app made the payment. People who had picked it as a manual app must still turn its alerts on themselves.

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
- [ ] Setup with only a manual app turned on never opens notification access
- [ ] Turning on Kotak811 asks first, turns on nothing else, and its next debit appears once
- [ ] Add expense offers a bank app that was never turned on
- [ ] TalkBack reads each switch with its name and what it does
- [ ] Choices survive an app update
- [ ] The list opens without a visible stutter
