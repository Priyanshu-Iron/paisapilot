import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/data/encrypted_ledger_store.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/entry.dart';

import '../shared.dart';

/// Stands in for Keystore or Keychain, which only exist on a device.
class FakeKeyVault implements KeyVault {
  String? key;
  @override
  Future<String?> read() async => key;
  @override
  Future<void> write(String value) async => key = value;
  @override
  Future<void> delete() async => key = null;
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
