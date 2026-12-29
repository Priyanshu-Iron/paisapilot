import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app/ledger_controller.dart';
import 'capture/alert_parser.dart';
import 'capture/app_openings.dart';
import 'capture/ask_what_for.dart';
import 'capture/device_capture.dart';
import 'capture/device_player.dart';
import 'capture/device_recorder.dart';
import 'capture/device_reminder.dart';
import 'capture/photo_picker.dart';
import 'capture/home_widgets.dart';
import 'capture/recap_tile.dart';
import 'capture/recorder.dart';
import 'capture/shared_intake.dart';
import 'capture/waiting_files.dart';
import 'data/device_code_store.dart';
import 'data/device_key_vault.dart';
import 'data/ios_backup.dart';
import 'data/encrypted_ledger_store.dart';
import 'data/waiting_folder.dart';
import 'discovery/upi_discovery.dart';
import 'launch.dart';
import 'ui/device_app.dart';
import 'ui/whats_new.dart';

void ensureBinding() => WidgetsFlutterBinding.ensureInitialized();

Future<void> launch() async {
  final hints = await bundledHints();
  final strategies = await bundledStrategies();
  final support = await getApplicationSupportDirectory();
  final random = Random.secure();
  String newId() =>
      [for (var i = 0; i < 16; i++) random.nextInt(256).toRadixString(16).padLeft(2, '0')].join();

  // iOS doesn't let an app read other apps' notifications, so it stays manual.
  final readsAlerts = Platform.isAndroid;
  const pass = DeviceCodeStore.gateway();
  const key = DeviceCodeStore.ownKey();
  final assistant = assistantFor(pass, offersTrial: buildOffersTrial);
  // An iPhone never backs up its cache folder. Android doesn't back up this app at all.
  final cache = await getApplicationCacheDirectory();
  await DeviceRecorder.forget(cache);
  final waiting = WaitingFiles(
    WaitingFolder(Directory(p.join((Platform.isIOS ? cache : support).path, 'waiting'))),
    clock: DateTime.now,
    newId: newId,
  );
  final controller = LedgerController(
    store: EncryptedLedgerStore(
      file: File(p.join(support.path, 'ledger', 'ledger.db')),
      vault: const DeviceKeyVault(),
      protectDirectory: Platform.isIOS ? excludeLedgerFromBackup : null,
    ),
    hints: hints,
    strategies: strategies,
    clock: DateTime.now,
    newId: newId,
    // Kotlin passes on only the apps the person chose. This is the most they can choose from.
    parser: readsAlerts ? AlertParser(allowedSources: AlertParser.sources, newId: newId) : null,
    assistant: assistant,
    ownKey: buildOffersOwnKey ? await ownKeyConnection(key) : null,
    inactiveStores: [if (assistant == null) pass, if (!buildOffersOwnKey) key],
    waiting: waiting,
  );
  // Without Sarvam there is nobody to listen, and the build has no microphone permission.
  final listens = assistant != null || buildOffersOwnKey;
  // That build has no permission to show notifications either.
  final ask = readsAlerts && listens ? AskWhatFor(controller, allow: allowNotifications) : null;
  runApp(
    DeviceApp(
      controller: controller,
      capture: readsAlerts ? DeviceCapture(controller, onRecorded: ask?.recorded) : null,
      // Made once and never disposed, because every screen shares it for as long as the app runs.
      discovery: UpiDiscovery(supported: Platform.isAndroid),
      intake: SharedIntake(
        waiting,
        clock: DateTime.now,
        picker: Platform.isAndroid || Platform.isIOS ? pickPhotos : null,
        chooser: Platform.isAndroid ? chooseOnAndroid : null,
        unlocker: Platform.isAndroid ? unlockOnAndroid : null,
      ),
      recap: listens ? RecapTools(recorder: DeviceRecorder(cache), player: DevicePlayer()) : null,
      reminder: listens ? DeviceReminder(clock: DateTime.now) : null,
      tile: listens && Platform.isAndroid ? RecapTile() : null,
      ask: ask,
      widgets: Platform.isAndroid ? HomeWidgets(controller) : null,
      openings: Platform.isAndroid ? AppOpenings() : null,
      newsBuild: currentBuild,
      launch: true,
    ),
  );
}
