import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'encrypted_ledger_store.dart';

/// Keeps the ledger key in Android Keystore-backed storage or the iOS Keychain.
///
/// The key stays on this device: it is not synced or restored to another phone.
class DeviceKeyVault implements KeyVault {
  const DeviceKeyVault();

  static const _name = 'ledger_key_v1';
  static const _storage = FlutterSecureStorage(
    // By default the plugin deletes everything after a read error, which would make the
    // ledger unreadable for good. Report the error instead.
    aOptions: AndroidOptions(resetOnError: false),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.unlocked_this_device),
  );

  @override
  Future<String?> read() => _storage.read(key: _name);
  @override
  Future<void> write(String value) => _storage.write(key: _name, value: value);
  @override
  Future<void> delete() => _storage.delete(key: _name);
}
