import 'dart:convert';
import 'dart:io';

import 'package:paisapilot/data/encrypted_ledger_store.dart';
import 'package:paisapilot/domain/purpose_hints.dart';
import 'package:paisapilot/domain/strategy.dart';
import 'package:paisapilot/domain/voice.dart';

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

final sharedDir = Directory('../shared');

Map<String, dynamic> readShared(String path) =>
    jsonDecode(File('${sharedDir.path}/$path').readAsStringSync()) as Map<String, dynamic>;

final canonicalWeek = readShared('golden/canonical_week.json');
final followupFortnight = readShared('golden/followup_fortnight.json');
final saveMonth = readShared('golden/save_month.json');
final classificationContract = readShared('golden/classification_contract.json');
final strategyContract = readShared('golden/strategy_contract.json');
final voiceContract = readShared('golden/voice_contract.json');
final hints = PurposeHints.fromJson(readShared('purpose_hints.json'));
final strategies = StrategyCatalog.fromJson(readShared('strategies.json'));
final voice = VoiceCatalog.fromJson(readShared('voice/voice.json'));

List<Map<String, dynamic>> maps(Object? list) =>
    (list! as List<dynamic>).cast<Map<String, dynamic>>();
