import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/encrypted_ledger_store.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/goal.dart';
import 'package:paisapilot/domain/payment_app.dart';
import 'package:paisapilot/domain/setup.dart';

import '../shared.dart';

const goal = SavingsGoal(name: 'Goa trip', targetPaise: 1200000);

LedgerController controllerFor(LedgerStore store) => LedgerController(
  store: store,
  hints: hints,
  strategies: strategies,
  clock: () => DateTime.parse(canonicalWeek['now'] as String),
  newId: () => 'typed',
);

class FullDisk extends MemoryLedgerStore {
  bool full = true;

  @override
  Future<void> save(LedgerData data) async {
    if (full) throw Exception('disk full');
    await super.save(data);
  }
}

void main() {
  group('which ledgers get first-time setup', () {
    LedgerData read(Map<String, dynamic> json) =>
        LedgerData.fromJson(jsonDecode(jsonEncode(json)) as Map<String, dynamic>);

    /// What the app saved before setup existed.
    Map<String, dynamic> older(LedgerData data) => data.toJson()
      ..remove('setup')
      ..remove('language')
      ..remove('goal');

    test('a new ledger does', () {
      expect(const LedgerData().needsSetup, isTrue);
      expect(read({'entries': <Object?>[]}).needsSetup, isTrue);
    });

    test('an older ledger with entries does not', () {
      final data = LedgerData(entries: maps(canonicalWeek['entries']).map(Entry.fromJson).toList());
      final opened = read(older(data));
      expect(opened.needsSetup, isFalse);
      expect(opened.entries, hasLength(data.entries.length));
      expect(opened.language, AppLanguage.english);
    });

    test('an older ledger with settings but no entries does not', () {
      expect(read(older(const LedgerData(aiEnabled: true))).needsSetup, isFalse);
      expect(
        read(older(const LedgerData())).needsSetup,
        isFalse,
        reason: 'something was saved once, so somebody has been using it',
      );
    });

    test('entries end setup, wherever it had got to', () {
      final entries = [Entry.fromJson(maps(canonicalWeek['entries']).first)];
      for (final stage in SetupStage.values) {
        expect(
          LedgerData(entries: entries, setup: stage).needsSetup,
          isFalse,
          reason: stage.name,
        );
      }
    });

    test('a setup that was started but not finished still does', () {
      expect(read(const LedgerData(setup: SetupStage.started).toJson()).needsSetup, isTrue);
      expect(read(const LedgerData(setup: SetupStage.done).toJson()).needsSetup, isFalse);
    });

    test('payment apps picked during setup neither end it nor get lost', () {
      final kotak = PaymentApp.of('com.example.kotak', 'Kotak Bank')!;
      final opened = read(LedgerData(setup: SetupStage.started, paymentApps: [kotak]).toJson());
      expect(opened.needsSetup, isTrue);
      expect(opened.paymentApps.single.name, 'Kotak Bank');
    });

    test('goal-only ledgers skip setup regardless of the saved marker', () {
      for (final stage in [null, ...SetupStage.values]) {
        final opened = read({'goal': goal.toJson(), 'setup': stage?.name});
        expect(opened.needsSetup, isFalse);
        expect(opened.goal!.targetPaise, goal.targetPaise);
      }
    });

    test('invalid goals are isolated and preserved until replaced', () {
      for (final raw in <Object>[
        'broken',
        {'name': 1, 'target_paise': 2},
        for (final name in [' ', 'a' * 41]) {'name': name, 'target_paise': 1},
        for (final target in [null, '10', 1.5, -1, 0, 1000000001])
          {'name': 'Trip', 'target_paise': target},
      ]) {
        final data = read({'setup': 'started', 'goal': raw, 'entries': canonicalWeek['entries']});
        expect(data.entries, isNotEmpty);
        expect(data.goal, isNull);
        expect(data.copyWith(entries: []).needsSetup, isFalse);
        expect(data.copyWith(aiEnabled: true).toJson()['goal'], raw);
        expect(data.copyWith(goal: () => goal).invalidGoal, isNull);
      }
    });

    test('an unfamiliar language falls back to English', () {
      expect(read({'entries': <Object?>[], 'language': 'klingon'}).language, AppLanguage.english);
    });
  });

  group('setup choices', () {
    test('survive closing and reopening the encrypted ledger, unreadable on disk', () async {
      final dir = Directory.systemTemp.createTempSync('paisapilot_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/ledger.db');
      final vault = FakeKeyVault();
      final store = EncryptedLedgerStore(file: file, vault: vault);
      final controller = controllerFor(store);
      await controller.load();
      await controller.chooseLanguage(AppLanguage.hindi);
      await controller.startSetup();
      await controller.finishSetup(goal: goal);
      await store.close();

      final text = latin1.decode(file.readAsBytesSync());
      expect(text, isNot(contains('Goa trip')));
      expect(text, isNot(contains('hindi')));

      final again = controllerFor(EncryptedLedgerStore(file: file, vault: vault));
      await again.load();
      expect(again.data.language, AppLanguage.hindi);
      expect(again.data.goal!.name, 'Goa trip');
      expect(again.data.goal!.targetPaise, 1200000);
      expect(again.data.needsSetup, isFalse);
    });

    test('a language chosen before Get started does not skip the welcome', () async {
      final store = MemoryLedgerStore();
      await controllerFor(store).chooseLanguage(AppLanguage.hindi);
      final stored = await store.load();
      expect(stored.setup, SetupStage.fresh);
      expect(stored.needsSetup, isTrue);
    });

    test('a failed save leaves setup and the goal as they were', () async {
      final store = FullDisk();
      final controller = controllerFor(store);
      await controller.load();
      await expectLater(controller.finishSetup(goal: goal), throwsException);
      expect(controller.data.goal, isNull);
      expect(controller.data.needsSetup, isTrue);

      store.full = false;
      await controller.finishSetup(goal: goal);
      expect((await store.load()).goal!.name, 'Goa trip');
      expect((await store.load()).setup, SetupStage.done);
    });

    test('a goal never changes what was spent', () async {
      final entries = maps(canonicalWeek['entries']).map(Entry.fromJson).toList();
      final controller = controllerFor(MemoryLedgerStore(LedgerData(entries: entries)));
      await controller.load();
      final before = [for (final r in controller.ledger.all) r.contributionPaise];
      await controller.setGoal(goal);
      expect([for (final r in controller.ledger.all) r.contributionPaise], before);
      await controller.setGoal(null);
      expect(controller.data.goal, isNull);
    });

    test('erasing makes the ledger new again', () async {
      final controller = controllerFor(MemoryLedgerStore());
      await controller.chooseLanguage(AppLanguage.hindi);
      await controller.finishSetup(goal: goal);
      expect(controller.timesErased, 0);
      await controller.eraseAll();
      expect(controller.timesErased, 1);
      expect(controller.data.needsSetup, isTrue);
      expect(controller.data.goal, isNull);
      expect(controller.data.language, AppLanguage.english);
    });
  });
}
