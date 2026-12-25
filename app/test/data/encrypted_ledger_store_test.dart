import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/data/encrypted_ledger_store.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/payment_app.dart';
import 'package:paisapilot/domain/savings.dart';

import '../shared.dart';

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

  test('old, null and unfamiliar payment platforms load as unknown', () {
    final legacy = maps(canonicalWeek['entries']).first;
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
      unreadDeliveries: {'delivery-1', 'delivery-2'},
      paymentApps: [PaymentApp.of('com.example.kotak', 'Kotak Bank')!],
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

  test('a ledger saved before alerts were counted still opens', () {
    final older = data.toJson()..remove('unread_deliveries');
    final opened = LedgerData.fromJson(jsonDecode(jsonEncode(older)) as Map<String, dynamic>);
    expect(opened.unreadAlerts, 0);
    expect(opened.entries, hasLength(data.entries.length));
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
