import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app/ledger_controller.dart';
import 'data/device_key_vault.dart';
import 'data/encrypted_ledger_store.dart';
import 'launch.dart';
import 'ui/device_app.dart';

Future<void> launch() async {
  final hints = await bundledHints();
  final support = await getApplicationSupportDirectory();
  final random = Random.secure();
  runApp(
    DeviceApp(
      controller: LedgerController(
        store: EncryptedLedgerStore(
          file: File(p.join(support.path, 'ledger', 'ledger.db')),
          vault: const DeviceKeyVault(),
        ),
        hints: hints,
        clock: DateTime.now,
        newId: () =>
            [for (var i = 0; i < 16; i++) random.nextInt(256).toRadixString(16).padLeft(2, '0')]
                .join(),
        ai: connectedAssistant(hints),
      ),
    ),
  );
}
