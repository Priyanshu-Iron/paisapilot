import 'package:http/http.dart' as http;
import 'package:paisapilot/assistant/gateway.dart';

const accessCode = '2222-3333-4444-5555-6666-7777-8888';

/// Stands in for Keystore or Keychain, and can fail like they do.
class FakeCodeStore implements CodeStore {
  FakeCodeStore([this.code]);
  String? code;
  var failRead = false;
  var failWrite = false;
  var failDelete = false;

  @override
  Future<String?> read() async => failRead ? throw Exception('locked') : code;
  @override
  Future<void> write(String value) async => failWrite ? throw Exception('full') : code = value;
  @override
  Future<void> delete() async => failDelete ? throw Exception('locked') : code = null;
}

/// A connection whose code is already saved. It counts as connected once it has loaded, which
/// opening a ledger does.
AssistantConnection connection(http.Client client, {FakeCodeStore? store}) => AssistantConnection(
  address: Uri.parse('https://gateway.example'),
  newClient: () => client,
  store: store ?? FakeCodeStore(accessCode),
);

Future<AssistantConnection> connected(http.Client client) async {
  final made = connection(client);
  await made.load();
  return made;
}
