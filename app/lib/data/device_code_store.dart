import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../assistant/gateway.dart';

/// Keeps one secret for the assistant in Android Keystore-backed storage or the iOS Keychain, on this
/// device only. It is separate from the ledger and from the ledger's key.
class DeviceCodeStore implements CodeStore {
  /// A gateway access code or trial token.
  const DeviceCodeStore.gateway() : _name = 'assistant_code_v1';

  /// The person's own Sarvam key.
  const DeviceCodeStore.ownKey() : _name = 'sarvam_key_v1';

  final String _name;
  static const _storage = FlutterSecureStorage(
    // The ledger's key is kept by the same plugin. Its default would delete that too after a
    // read error.
    aOptions: AndroidOptions(resetOnError: false),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.unlocked_this_device),
  );

  @override
  Future<String?> read() => _storage.read(key: _name);
  @override
  Future<void> write(String code) => _storage.write(key: _name, value: code);
  @override
  Future<void> delete() => _storage.delete(key: _name);
}
