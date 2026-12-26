import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/assistant/gateway.dart';
import 'package:paisapilot/launch.dart';
import 'package:paisapilot/launch_device.dart';
import 'package:paisapilot/ui/strings.dart';

import 'fake_device.dart';

void main() {
  const s = Strings.english;

  testWidgets('the phone app starts offline, with the encrypted ledger and no gateway', (
    tester,
  ) async {
    final device = FakeDevice.install(tester);
    await tester.runAsync(launch);
    await device.passSetup(tester);
    await device.openSettings(tester);
    expect(find.text(s.assistantOff), findsOneWidget);
    expect(find.text(s.connect), findsNothing);
    expect(device.secrets.keys, ['ledger_key_v1']);
    expect(File('${device.folder.path}/ledger/ledger.db').existsSync(), isTrue);
  });

  test('a gateway address that isn’t allowed leaves the assistant out', () {
    expect(assistantFor(MemoryCodeStore(), address: ''), isNull);
    expect(assistantFor(MemoryCodeStore(), address: 'http://gateway.example'), isNull);
    expect(assistantFor(MemoryCodeStore(), address: 'https://a b'), isNull);
    expect(
      assistantFor(MemoryCodeStore(), address: 'https://gateway.example')!.host,
      'gateway.example',
    );
  });

  test('the voice samples have no way into the phone app', () {
    for (final file in ['lib/launch_device.dart', 'lib/ui/device_app.dart']) {
      final source = File(file).readAsStringSync();
      expect(source, isNot(contains('voice')), reason: file);
      expect(source, isNot(contains('/demo')), reason: file);
    }
  });
}
