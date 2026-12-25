import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:sqlite3/sqlite3.dart';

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
  EncryptedLedgerStore({required this.file, required this.vault, this.protectDirectory});

  final File file;
  final KeyVault vault;

  /// On iOS the directory must already be excluded when SQLite creates or
  /// recovers the database, journals, WAL and shared memory files.
  final Future<void> Function(Directory directory)? protectDirectory;
  Database? _db;

  Future<Database> _open() async {
    file.parent.createSync(recursive: true);
    await protectDirectory?.call(file.parent);
    if (_db case final db?) return db;
    // A failed directory read must never be treated as a missing database.
    final exists = file.parent.listSync(followLinks: false).any((entry) => entry.path == file.path);
    var key = await vault.read();
    if (exists && key == null) throw const LedgerLocked();
    if (!exists) {
      // An interrupted erase can leave sidecars and an orphan key. Never open
      // a new database over those files or reuse the old key.
      _deleteSidecars();
      if (key != null) await vault.delete();
      key = null;
    }
    if (key == null) {
      key = _newKey();
      await vault.write(key);
    }
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(key)) throw const LedgerLocked();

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
    Object? decodeSetting(String name, String body) {
      try {
        return jsonDecode(body) as Object?;
      } on FormatException {
        if (name == 'goal') return body;
        rethrow;
      }
    }

    final settings = {
      for (final row in db.select('SELECT name, body FROM settings'))
        row['name'] as String: decodeSetting(row['name'] as String, row['body'] as String),
    };
    return LedgerData.fromJson({
      ...settings,
      'entries': [
        for (final row in db.select('SELECT body FROM entries ORDER BY rowid'))
          jsonDecode(row['body'] as String),
      ],
    });
  }

  @override
  Future<void> save(LedgerData data) async {
    final db = await _open();
    // Everything but the entries is a setting, so a new one can't be forgotten here.
    final settings = data.toJson()..remove('entries');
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
      for (final MapEntry(key: name, :value) in settings.entries) {
        setting.execute([name, jsonEncode(value)]);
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
    if (file.existsSync()) file.deleteSync();
    _deleteSidecars();
    await vault.delete();
  }

  void _deleteSidecars() {
    for (final suffix in ['-journal', '-wal', '-shm']) {
      final part = File('${file.path}$suffix');
      if (part.existsSync()) part.deleteSync();
    }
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
