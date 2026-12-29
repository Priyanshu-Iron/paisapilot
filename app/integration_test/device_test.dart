// Runs on a real phone, in a separate app. Start it with tool/device_test.sh, which runs it twice
// with a stop in between.
//
// Never use `flutter test -d` or `flutter run` for this. They can uninstall the PaisaPilot that is
// already on the phone, and its ledger goes with it.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/data/device_key_vault.dart';
import 'package:paisapilot/data/encrypted_ledger_store.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/goal.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/launch_device.dart' as device;
import 'package:paisapilot/ui/strings.dart';
import 'package:paisapilot/ui/whats_new.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const s = Strings.english;
  const vault = DeviceKeyVault();
  late File file;
  late LedgerData data;
  late String expected;

  /// Whether this run found no ledger. The run after it checks what this one left behind.
  late bool isFirst;

  EncryptedLedgerStore open() => EncryptedLedgerStore(file: file, vault: vault);

  /// Only a check that ran to its end says so. The script counts these.
  void done(String check) => debugPrint('CHECKED $check');

  setUpAll(() async {
    final support = await getApplicationSupportDirectory();
    // Before anything is opened. The real app's folder doesn't have this in its name.
    if (!support.path.contains('.devicetest')) {
      throw StateError('This is not the separate test app. Use tool/device_test.sh.');
    }
    // The same file and key as launch_device.dart.
    file = File(p.join(support.path, 'ledger', 'ledger.db'));
    isFirst = !file.existsSync();
    final week = jsonDecode(
      await rootBundle.loadString('assets/shared/canonical_week.json'),
    ) as Map<String, dynamic>;
    data = LedgerData(
      entries: [
        for (final e in week['entries'] as List<dynamic>) Entry.fromJson(e as Map<String, dynamic>),
      ],
      setup: SetupStage.done,
      newsSeen: currentBuild,
      goal: SavingsGoal(
        name: 'Fern Fund',
        targetPaise: 1200000,
        aside: [SetAside(at: DateTime.parse(week['now'] as String), paise: 50000)],
      ),
    );
    expected = jsonEncode(data.toJson());
  });

  test('first run: saves a ledger that can’t be read as text', () async {
    if (!isFirst) return;
    final store = open();
    await store.load();
    await store.save(data);
    final files = file.parent.listSync().whereType<File>().toList();
    expect(files.map((f) => f.path), contains(file.path));
    for (final f in files) {
      final text = latin1.decode(f.readAsBytesSync());
      for (final words in ['SQLite format', 'Neem', 'amount_paise', 'Fern Fund', 'aside']) {
        expect(text, isNot(contains(words)), reason: p.basename(f.path));
      }
    }
    // Left open, so that the stop after this is an abrupt one.
    done('first: unreadable as text');
  });

  test('first run: without its key the ledger locks and is kept', () async {
    if (!isFirst) return;
    final key = (await vault.read())!;
    final before = file.readAsBytesSync();
    try {
      await vault.delete();
      await expectLater(open().load(), throwsA(isA<LedgerLocked>()));
      await vault.write(key.split('').reversed.join());
      await expectLater(open().load(), throwsA(isA<LedgerLocked>()));
      expect(file.readAsBytesSync(), before);
    } finally {
      await vault.write(key);
    }
    final again = open();
    expect(jsonEncode((await again.load()).toJson()), expected);
    await again.close();
    done('first: locks without its key');
  });

  test('second run: the ledger is as it was before the app was stopped', () async {
    if (isFirst) return;
    final store = open();
    expect(jsonEncode((await store.load()).toJson()), expected);
    await store.erase();
    expect(file.parent.listSync(), isEmpty);
    expect(await vault.read(), isNull);
    done('second: same after a stop, then erased');
  });

  testWidgets('second run: the app sets a goal and counts what was put aside', (tester) async {
    if (isFirst) return;
    Future<void> tap(String text) async {
      final target = find.text(text);
      if (target.evaluate().isEmpty) {
        await tester.scrollUntilVisible(target, 150, scrollable: find.byType(Scrollable).first);
      }
      await tester.ensureVisible(target.last);
      await tester.pumpAndSettle();
      await tester.tap(target.last);
      await tester.pumpAndSettle();
    }

    await device.launch();
    await tester.pumpAndSettle();
    await tap(s.getStarted);
    await tap(s.useManual);
    await tester.enterText(find.widgetWithText(TextFormField, s.goalName), 'Fern Fund');
    await tester.enterText(find.widgetWithText(TextFormField, s.goalAmount), '12000');
    await tap(s.saveGoal);
    await tap('Fern Fund');
    await tester.enterText(find.widgetWithText(TextFormField, s.asideAmount), '500');
    await tap(s.addAside);
    // Settling waits for animations, not for the encrypted save.
    final standing = find.text('₹500 of ₹12,000 put aside');
    final waited = Stopwatch()..start();
    while (standing.evaluate().isEmpty && waited.elapsed < const Duration(seconds: 10)) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(standing, findsOneWidget);

    final store = open();
    expect((await store.load()).goal!.asidePaise, 50000);
    await store.close();
    done('second: goal set in the app');
  });
}
