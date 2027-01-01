// Runs on a real phone, in a separate app. Start it with tool/device_test.sh, which runs it twice
// with a stop in between. tool/update_test.sh installs it over the same test from an earlier
// version instead, and it then checks the ledger which that one left behind.
//
// Never use `flutter test -d` or `flutter run` for this. They can uninstall the PaisaPilot that is
// already on the phone, and its ledger goes with it.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/data/device_key_vault.dart';
import 'package:paisapilot/data/encrypted_ledger_store.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/launch.dart' show bundledHints;
import 'package:paisapilot/domain/goal.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/launch_device.dart' as device;
import 'package:paisapilot/privacy_policy.dart';
import 'package:paisapilot/ui/device_app.dart';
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

  /// Whether the ledger is the one an earlier version's test saved, before this was installed
  /// over it. That version had read about its own news only.
  var isUpdate = false;

  EncryptedLedgerStore open() => EncryptedLedgerStore(file: file, vault: vault);

  /// Only a check that ran to its end says so. The script counts these.
  void done(String check) => debugPrint('CHECKED $check');

  /// Waits for what comes only once the ledger has been opened or saved. Settling waits for
  /// animations, and a phone with animations off has none to wait for.
  Future<void> until(WidgetTester tester, Finder target, {int seconds = 10}) async {
    final waited = Stopwatch()..start();
    while (target.evaluate().isEmpty && waited.elapsed < Duration(seconds: seconds)) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  // Verify the persisted evidence independently of the older canonical week.
  Future<void> checkPayments(LedgerData stored) async {
    final ledger = Ledger.resolve(
      stored.entries.where((e) => e.id.startsWith('qa-')).toList(),
      rules: stored.rules,
      hints: await bundledHints(),
    );
    expect(ledger.needsReview, isEmpty);
    final purchase = ledger['qa-1']!;
    expect(purchase.category, Category.travel);
    expect(purchase.entry.actualApp, isNull);
    expect(purchase.entry.instrument, PaymentInstrument.upi);
    expect(ledger['qa-2']!.state, EntryState.merged);
    expect(ledger['qa-3']!.relatedId, purchase.entry.id);
    final totals = ledger.summary(Period.month(purchase.entry.at));
    expect((totals.grossPaise, totals.refundPaise, totals.netPaise), (4000, 2000, 2000));
    expect(totals.byDay[IstDay.of(ledger['qa-3']!.entry.at)], -2000);
    final widgets = await const MethodChannel('paisapilot/widgets')
        .invokeMapMethod<String, Object?>('status');
    expect(widgets?['amounts'], isFalse);
  }

  setUpAll(() async {
    if (!const bool.fromEnvironment('PAISAPILOT_DEVICE_TEST')) {
      throw StateError('Use the isolated device test build.');
    }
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
    var number = 0;
    final parser = AlertParser(allowedSources: AlertParser.sources, newId: () => 'qa-${++number}');
    Entry event(int day, String message) => parser.parse(
      source: AlertParser.bankApps.keys.singleWhere((p) => AlertParser.nameOf(p) == 'Kotak811'),
      receivedAt: DateTime.utc(2027, 1, day, 6, number),
      text: message,
    )!;
    const debit = '₹20 debited from a/c XX1234 to Sample Bike Service Centre via UPI.';
    data = LedgerData(
      entries: [
        event(5, '$debit Ref 123456789012'),
        event(5, '$debit Ref 123456789012'),
        event(6, 'Refund of ₹20 from Sample Bike Service Centre credited. Ref 123456789012'),
        event(7, '$debit Ref 123456789013'),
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
    if (!isFirst) {
      final store = open();
      isUpdate = (await store.load()).newsSeen < currentBuild;
      await store.close();
    }
  });

  test('update: the earlier version’s ledger opens with everything in it', () async {
    if (!isUpdate) return;
    final store = open();
    final old = await store.load();
    // The earlier test saved the week and the goal, without the payments above.
    final week = data.entries.where((e) => !e.id.startsWith('qa-'));
    expect(old.entries, isNotEmpty);
    expect(
      jsonEncode([for (final e in old.entries) e.toJson()]),
      jsonEncode([for (final e in week) e.toJson()]),
    );
    expect(jsonEncode(old.goal!.toJson()), jsonEncode(data.goal!.toJson()));
    expect(old.setup, SetupStage.done);
    // As for somebody who read the privacy notice in that version. It would come first.
    await store.save(old.copyWith(privacySeen: privacyVersion));
    await store.close();
    done('update: the earlier ledger opened whole');
  });

  testWidgets('update: the app says once what is new and keeps every payment', (tester) async {
    if (!isUpdate) return;
    await device.launch();
    await until(tester, find.text(s.newIn(currentVersion)));
    final controller = tester.widget<DeviceApp>(find.byType(DeviceApp)).controller;
    final before = jsonEncode([for (final e in controller.data.entries) e.toJson()]);
    expect(controller.data.entries, isNotEmpty);
    expect(find.text(s.newIn(currentVersion)), findsOneWidget);
    expect(find.text(s.newShops), findsOneWidget);
    final read = find.text(s.gotIt);
    await tester.ensureVisible(read);
    await tester.pumpAndSettle();
    await tester.tap(read);
    final home = find.byType(NavigationBar);
    await until(tester, home);
    expect(home, findsOneWidget);
    expect(find.text(s.newIn(currentVersion)), findsNothing);

    final store = open();
    final kept = await store.load();
    await store.close();
    expect(kept.newsSeen, currentBuild);
    expect(jsonEncode([for (final e in kept.entries) e.toJson()]), before);
    expect(kept.goal!.asidePaise, 50000);
    done('update: news read once, ledger kept');
  });

  test('first run: saves a ledger that can’t be read as text', () async {
    if (!isFirst) return;
    final store = open();
    await store.load();
    await store.save(data);
    await checkPayments(await store.load());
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
    if (isFirst || isUpdate) return;
    final store = open();
    final restored = await store.load();
    expect(jsonEncode(restored.toJson()), expected);
    await checkPayments(restored);
    await store.erase();
    expect(file.parent.listSync(), isEmpty);
    expect(await vault.read(), isNull);
    done('second: same after a stop, then erased');
  });

  testWidgets('second run: the app sets a goal and counts what was put aside', (tester) async {
    if (isFirst || isUpdate) return;
    Future<void> tap(String text) async {
      final target = find.text(text);
      await until(tester, target, seconds: 3);
      if (target.evaluate().isEmpty) {
        await tester.scrollUntilVisible(target, 150, scrollable: find.byType(Scrollable).first);
      }
      await tester.ensureVisible(target.last);
      await tester.pumpAndSettle();
      await tester.tap(target.last);
      await tester.pumpAndSettle();
    }

    await device.launch();
    await until(tester, find.text(s.getStarted));
    await tap(s.getStarted);
    await tap(s.useManual);
    await until(tester, find.widgetWithText(TextFormField, s.goalName));
    await tester.enterText(find.widgetWithText(TextFormField, s.goalName), 'Fern Fund');
    await tester.enterText(find.widgetWithText(TextFormField, s.goalAmount), '12000');
    await tap(s.saveGoal);
    // The form has the goal's name too, until the goal is saved and setup closes.
    await until(tester, find.byType(NavigationBar));
    await tap('Fern Fund');
    await until(tester, find.widgetWithText(TextFormField, s.asideAmount));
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
