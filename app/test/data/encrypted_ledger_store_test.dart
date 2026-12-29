import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/data/ios_backup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/data/encrypted_ledger_store.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/ai_route.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/coverage.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/goal.dart';
import 'package:paisapilot/domain/payment_app.dart';
import 'package:paisapilot/domain/savings.dart';
import 'package:paisapilot/domain/setup.dart';

import '../domain/opportunities_test.dart' show matched;
import '../domain/week_plan_test.dart' show planFor;
import '../shared.dart';

class FailingVault extends FakeKeyVault {
  bool fail = true;
  @override
  Future<void> delete() async {
    if (fail) throw Exception('key deletion failed');
    await super.delete();
  }
}

void main() {
  late Directory dir;
  late FakeKeyVault vault;
  late File file;
  final data = LedgerData(
    entries: maps(canonicalWeek['entries']).map(Entry.fromJson).toList(),
    rules: const {'sri print point': Category.education},
    aiEnabled: true,
  );

  EncryptedLedgerStore open() => EncryptedLedgerStore(file: file, vault: vault);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('paisapilot_test');
    file = File('${dir.path}/nested/ledger.db');
    vault = FakeKeyVault();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> saveAndClose() async {
    final store = open();
    await store.load();
    await store.save(data);
    await store.close();
  }

  test('starts empty and reads back what was saved after a restart', () async {
    expect((await open().load()).toJson(), const LedgerData().toJson());
    await saveAndClose();
    expect(jsonEncode((await open().load()).toJson()), jsonEncode(data.toJson()));
  });

  test(
    'a corrected outgoing alert survives encrypted close and reopen without private text',
    () async {
      final store = open();
      final controller = LedgerController(
        store: store,
        hints: hints,
        strategies: strategies,
        clock: DateTime.now,
        newId: () => 'typed',
        parser: AlertParser(allowedSources: const {'com.phonepe.app'}, newId: () => 'alert'),
      );
      final entry = await controller.captureAlert(
        source: 'com.phonepe.app',
        texts: ['You sent ₹73 to mira@fiction from a/c XX9912. UTR 720000000001'],
        receivedAt: DateTime.utc(2026, 11, 22),
      );
      await controller.clarifyKind(entry!.id, EntryKind.transfer);
      await store.close();
      final reopened = open();
      final e = (await reopened.load()).entries.single;
      expect(
        (e.direction, e.reference, e.userKind, e.merchant),
        (PaymentDirection.outgoing, '720000000001', EntryKind.transfer, unknownPayee),
      );
      for (final secret in ['mira', 'fiction', '9912', 'You sent']) {
        expect(jsonEncode(e.toJson()), isNot(contains(secret)));
      }
      await reopened.close();
    },
  );

  test('old, null and unfamiliar payment platforms load as unknown', () {
    final legacy = {...maps(canonicalWeek['entries']).first}..remove('payment_platform');
    expect(legacy.containsKey('payment_platform'), isFalse);
    for (final row in [
      legacy,
      for (final value in [null, 'futureApp', 42]) {...legacy, 'payment_platform': value},
    ]) {
      final entry = Entry.fromJson(row);
      expect(entry.paymentPlatform, PaymentPlatform.unknown);
      expect(entry.source.name, legacy['source']);
    }
  });

  test(
    'every Paid via value survives encrypted close and reopen independently of origin',
    () async {
      final entries = [
        for (final platform in PaymentPlatform.values)
          data.entries[platform.index].withDecision(paymentPlatform: platform),
      ];
      final store = open();
      await store.save(LedgerData(entries: entries));
      await store.close();
      final reopened = await open().load();
      expect(reopened.entries.map((e) => e.paymentPlatform), PaymentPlatform.values);
      expect(reopened.entries.map((e) => e.source), entries.map((e) => e.source));
      expect(latin1.decode(file.readAsBytesSync()), isNot(contains('phonePe')));
    },
  );

  test('every setting survives a restart', () async {
    final full = data.copyWith(
      plan: () => SavingsPlan(
        merchant: 'Neem Café',
        costPaise: 25000,
        capPaise: 20000,
        visits: 4,
        month: Period.month(DateTime.parse('2026-12-01T00:00:00+05:30')),
      ),
      aiRoute: AiRoute.ownKey,
      goal: () => const SavingsGoal(name: 'Goa trip', targetPaise: 1200000),
      unreadDeliveries: {'delivery-1', 'delivery-2'},
      paymentApps: [PaymentApp.of('com.example.kotak', 'Kotak Bank')!],
      language: AppLanguage.hindi,
      setup: SetupStage.done,
      balances: [BalanceCheck(at: DateTime.utc(2026, 12, 26, 9), paise: 81000)],
      leaveAlone: {Category.food},
      weekPlan: () => planFor(matched()),
      keepPlaces: {'Neem Café'},
      alsoIn: {Category.travel},
    );
    // Every setting is away from its default, so one that is dropped can't go unnoticed.
    final defaults = const LedgerData().toJson();
    full.toJson().forEach((name, value) => expect(value, isNot(defaults[name]), reason: name));

    final store = open();
    await store.save(full);
    await store.close();
    final again = await open().load();
    expect(jsonEncode(again.toJson()), jsonEncode(full.toJson()));
    expect(again.unreadAlerts, 2);
  });

  test('a v0.5.0 ledger opens, saves the same, and takes the new kinds of record', () async {
    // As that version wrote it. A bank alert didn't say which bank.
    final old = <String, dynamic>{
      ...const LedgerData().toJson(),
      'entries': [
        {
          'id': 'bank',
          'source': 'alert',
          'at': '2026-12-20T06:30:00.000Z',
          'merchant': 'Fern Petroleum',
          'amount_paise': 50000,
          'kind': 'unknown',
          'status': 'settled',
          'direction': 'outgoing',
          'user_kind': 'expense',
          'category': 'travel',
        },
        {
          'id': 'typed',
          'source': 'manual',
          'at': '2026-12-20T07:30:00.000Z',
          'merchant': 'Tea Stall',
          'amount_paise': 4000,
          'kind': 'expense',
          'status': 'settled',
        },
      ],
    };
    final loaded = LedgerData.fromJson(old);
    expect(loaded.entries.map((e) => (e.id, e.userCategory, e.alertSource)), [
      ('bank', Category.travel, null),
      ('typed', null, null),
    ]);
    final once = jsonEncode(loaded.toJson());
    expect(once, isNot(contains('alert_source')));
    expect(
      jsonEncode(LedgerData.fromJson(jsonDecode(once) as Map<String, dynamic>).toJson()),
      once,
    );

    Entry added(String id, EntrySource source, [String? from]) => Entry(
      id: id,
      source: source,
      alertSource: from,
      at: DateTime.utc(2026, 12, 21),
      merchant: 'Neem Cafe',
      amountPaise: 8000,
      kind: EntryKind.expense,
      status: EntryStatus.settled,
    );
    final store = open();
    await store.load();
    await store.save(
      loaded.copyWith(
        entries: [
          ...loaded.entries,
          added('new', EntrySource.alert, 'com.sbi.lotusintouch'),
          added('message', EntrySource.message),
        ],
      ),
    );
    await store.close();
    final reopened = (await open().load()).entries;
    expect(reopened.map((e) => (e.id, e.source, e.alertSource, e.userKind)), [
      ('bank', EntrySource.alert, null, EntryKind.expense),
      ('typed', EntrySource.manual, null, null),
      ('new', EntrySource.alert, 'com.sbi.lotusintouch', null),
      ('message', EntrySource.message, null, null),
    ]);
  });

  group('going back to v0.5.0', () {
    // All that version knows. Any other name stops it from opening the ledger.
    const known = {'manual', 'alert', 'import', 'screenshot', 'voice', 'statement'};
    Entry entry(String id, EntrySource source, {Set<EntrySource> also = const {}}) => Entry(
      id: id,
      source: source,
      alsoFrom: also,
      at: DateTime.utc(2026, 12, 21),
      merchant: 'Neem Cafe',
      amountPaise: 8000,
      kind: EntryKind.expense,
      status: EntryStatus.settled,
    );
    Map<String, dynamic> stored(Entry e) =>
        jsonDecode(jsonEncode(e.toJson())) as Map<String, dynamic>;

    test('every source is stored under a name that it knows, and read back', () {
      for (final source in EntrySource.values) {
        for (final also in [
          const <EntrySource>{},
          {
            for (final other in EntrySource.values)
              if (other != source) other,
          },
          if (source != EntrySource.message) const {EntrySource.message},
        ]) {
          final json = stored(entry('a', source, also: also));
          expect(known, contains(json['source']));
          expect(known, containsAll(json['also_from'] as List<dynamic>? ?? const <dynamic>[]));
          final back = Entry.fromJson(json);
          expect(back.source, source);
          // Nothing has imported since the first versions, and the two look alike there.
          expect(back.alsoFrom.difference({EntrySource.import}), {
            for (final other in also)
              if (other != EntrySource.import) other,
          });
        }
      }
    });

    test('and forward again loses only the word for where it came from', () {
      final json = stored(entry('a', EntrySource.message))..remove('from_message');
      final back = Entry.fromJson(json);
      expect((back.source, back.amountPaise), (EntrySource.import, 8000));
    });

    test('a test build that stored the new name itself still opens, and is put right', () {
      final json = stored(entry('a', EntrySource.manual))
        ..['source'] = 'message'
        ..['also_from'] = ['message', 'alert'];
      final back = Entry.fromJson(json);
      expect(back.source, EntrySource.message);
      expect(back.alsoFrom, contains(EntrySource.alert));
      expect(known, contains(stored(back)['source']));
    });
  });

  test('a ledger saved before alerts were counted still opens', () {
    final older = data.toJson()..remove('unread_deliveries');
    final opened = LedgerData.fromJson(jsonDecode(jsonEncode(older)) as Map<String, dynamic>);
    expect(opened.unreadAlerts, 0);
    expect(opened.entries, hasLength(data.entries.length));
  });

  test('backup exclusion gates first open and cached writes, including channel failure', () async {
    const channel = MethodChannel('paisapilot/backup');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final store = EncryptedLedgerStore(
      file: file,
      vault: vault,
      protectDirectory: excludeLedgerFromBackup,
    );
    final unavailable = throwsA(isA<BackupProtectionUnavailable>());
    await expectLater(store.load(), unavailable);
    expect(file.existsSync(), isFalse);
    expect(vault.key, isNull);
    var allowed = false;
    final paths = <Object?>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      paths.add(call.arguments);
      return allowed;
    });
    await expectLater(store.save(data), unavailable);
    expect(file.existsSync(), isFalse);
    allowed = true;
    await store.save(data);
    allowed = false;
    await expectLater(store.save(const LedgerData()), unavailable);
    await store.close();
    expect(paths, List.filled(3, file.parent.path));
    expect((await open().load()).entries.length, data.entries.length);
  });

  test('partial key deletion hides old state and cold restart cleans orphan files', () async {
    final failing = FailingVault();
    vault = failing;
    await saveAndClose();
    final oldKey = vault.key;
    final controller = LedgerController(
      store: open(),
      hints: hints,
      strategies: strategies,
      clock: DateTime.now,
      newId: () => 'x',
    );
    await controller.load();
    expect(controller.data.entries, isNotEmpty);
    await expectLater(controller.eraseAll(), throwsException);
    expect(controller.data.entries, isEmpty);
    expect(controller.timesErased, 0);
    await expectLater(controller.setAiEnabled(true), throwsException);
    expect(file.existsSync(), isFalse);
    for (final suffix in ['-wal', '-shm', '-journal']) {
      File('${file.path}$suffix').writeAsStringSync('synthetic');
    }
    failing.fail = false;
    final cold = open();
    expect((await cold.load()).toJson(), const LedgerData().toJson());
    expect(vault.key, isNot(oldKey));
    await cold.close();
    expect(file.parent.listSync().map((f) => f.path), [file.path]);
  });

  test('uses a random 256-bit key', () async {
    await saveAndClose();
    final first = vault.key!;
    expect(first, matches(RegExp(r'^[0-9a-f]{64}$')));
    file.deleteSync();
    vault.key = null;
    await saveAndClose();
    expect(vault.key, isNot(first));
  });

  test('nothing readable reaches the disk', () async {
    await saveAndClose();
    final files = dir.listSync(recursive: true).whereType<File>().toList();
    expect(files, isNotEmpty);
    for (final f in files) {
      final text = latin1.decode(f.readAsBytesSync());
      for (final word in ['SQLite format 3', 'Banyan', 'banyan', 'settled', 'entries']) {
        expect(text, isNot(contains(word)), reason: f.path);
      }
    }
  });

  test('a wrong key is reported and the file is left untouched', () async {
    await saveAndClose();
    final before = file.readAsBytesSync();
    vault.key = 'ab' * 32;
    await expectLater(open().load(), throwsA(isA<LedgerLocked>()));
    expect(file.readAsBytesSync(), before);
  });

  test('a missing key is reported, never replaced', () async {
    await saveAndClose();
    final before = file.readAsBytesSync();
    vault.key = null;
    await expectLater(open().load(), throwsA(isA<LedgerLocked>()));
    expect(vault.key, isNull);
    expect(file.readAsBytesSync(), before);
  });

  test('erase removes the file and the key, then starts fresh', () async {
    await saveAndClose();
    final store = open();
    await store.load();
    final oldKey = vault.key;
    await store.erase();
    expect(dir.listSync(recursive: true).whereType<File>(), isEmpty);
    expect(vault.key, isNull);
    expect((await store.load()).entries, isEmpty);
    expect(vault.key, isNot(oldKey));
  });

  test('erase works on a ledger that cannot be opened', () async {
    await saveAndClose();
    vault.key = null;
    final store = open();
    await expectLater(store.load(), throwsA(isA<LedgerLocked>()));
    await store.erase();
    expect((await store.load()).entries, isEmpty);
  });
}
