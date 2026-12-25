import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:sqlite3/sqlite3.dart';

import '../domain/entry.dart';
import '../domain/savings.dart';
import 'ledger_store.dart';

/// Where the database key lives. On a phone this is Keystore or Keychain.
abstract interface class KeyVault {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

/// The ledger file exists but cannot be opened with the key on this device.
///
/// It is never replaced automatically. The person decides whether to erase it.
class LedgerLocked implements Exception {
  const LedgerLocked();
  @override
  String toString() => 'LedgerLocked';
}

/// An encrypted SQLite file, readable only with a random key held by [KeyVault].
class EncryptedLedgerStore implements LedgerStore {
  EncryptedLedgerStore({required this.file, required this.vault});

  final File file;
  final KeyVault vault;
  Database? _db;

  Future<Database> _open() async {
    if (_db case final db?) return db;
    final exists = file.existsSync();
    var key = await vault.read();
    if (exists && key == null) throw const LedgerLocked();
    if (key == null) {
      key = _newKey();
      await vault.write(key);
    }
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(key)) throw const LedgerLocked();

    file.parent.createSync(recursive: true);
    final db = sqlite3.open(file.path);
    try {
      db
        ..execute("PRAGMA cipher = 'chacha20'")
        ..execute("PRAGMA hexkey = '$key'");
      _checkUnlocked(db);
      db
        ..execute('PRAGMA secure_delete = ON')
        ..execute('PRAGMA temp_store = MEMORY')
        ..execute('CREATE TABLE IF NOT EXISTS entries (id TEXT PRIMARY KEY, body TEXT NOT NULL)')
        ..execute('CREATE TABLE IF NOT EXISTS settings (name TEXT PRIMARY KEY, body TEXT NOT NULL)')
        ..execute('PRAGMA user_version = 1');
    } on Object {
      db.close();
      rethrow;
    }
    return _db = db;
  }

  static void _checkUnlocked(Database db) {
    try {
      db
        ..select('SELECT count(*) FROM sqlite_master')
        // Fails on a build without encryption, instead of quietly writing plain text.
        ..select('SELECT sqlite3mc_version()');
    } on SqliteException catch (error) {
      if (error.resultCode == SqlError.SQLITE_NOTADB) throw const LedgerLocked();
      rethrow;
    }
  }

  @override
  Future<LedgerData> load() async {
    final db = await _open();
    final settings = {
      for (final row in db.select('SELECT name, body FROM settings'))
        row['name'] as String: jsonDecode(row['body'] as String) as Object?,
    };
    return LedgerData(
      entries: [
        for (final row in db.select('SELECT body FROM entries ORDER BY rowid'))
          Entry.fromJson(jsonDecode(row['body'] as String) as Map<String, dynamic>),
      ],
      rules: {
        for (final rule in (settings['rules'] as Map<String, dynamic>? ?? const {}).entries)
          rule.key: Category.values.byName(rule.value as String),
      },
      plan: switch (settings['plan']) {
        final Map<String, dynamic> plan => SavingsPlan.fromJson(plan),
        _ => null,
      },
      aiEnabled: settings['ai_enabled'] == true,
    );
  }

  @override
  Future<void> save(LedgerData data) async {
    final db = await _open();
    final json = data.toJson();
    db.execute('BEGIN IMMEDIATE');
    try {
      db
        ..execute('DELETE FROM entries')
        ..execute('DELETE FROM settings');
      final entry = db.prepare('INSERT INTO entries (id, body) VALUES (?, ?)');
      for (final e in data.entries) {
        entry.execute([e.id, jsonEncode(e.toJson())]);
      }
      entry.close();
      final setting = db.prepare('INSERT INTO settings (name, body) VALUES (?, ?)');
      for (final name in ['rules', 'plan', 'ai_enabled']) {
        setting.execute([name, jsonEncode(json[name])]);
      }
      setting.close();
      db.execute('COMMIT');
    } on Object {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  @override
  Future<void> erase() async {
    await close();
    for (final suffix in ['', '-journal', '-wal', '-shm']) {
      final part = File('${file.path}$suffix');
      if (part.existsSync()) part.deleteSync();
    }
    await vault.delete();
  }

  Future<void> close() async {
    _db?.close();
    _db = null;
  }

  static String _newKey() {
    final random = Random.secure();
    return [for (var i = 0; i < 32; i++) random.nextInt(256).toRadixString(16).padLeft(2, '0')]
        .join();
  }
}
