import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/assistant/gateway.dart';
import 'package:paisapilot/data/device_code_store.dart';
import 'package:paisapilot/data/encrypted_ledger_store.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/launch.dart';
import 'package:paisapilot/ui/device_app.dart';
import 'package:paisapilot/main.dart' as app;
import 'package:paisapilot/ui/strings.dart';

import 'ai_doubles.dart';
import 'fake_device.dart';
import 'shared.dart';

void main() {
  const s = Strings.english;

  testWidgets('cold start re-evaluates a legacy merchant without changing saved decisions', (
    tester,
  ) async {
    final device = FakeDevice.install(tester);
    await tester.runAsync(() async {
      final vault = FakeKeyVault();
      final store = EncryptedLedgerStore(
        file: File('${device.folder.path}/ledger/ledger.db'),
        vault: vault,
      );
      final legacy = Entry(
        id: 'legacy',
        at: DateTime.now().toUtc(),
        source: EntrySource.alert,
        merchant: 'Sample Bike Service Centre',
        amountPaise: 2000,
        direction: PaymentDirection.outgoing,
        kind: EntryKind.unknown,
        status: EntryStatus.settled,
      );
      final corrected = Entry.fromJson(legacy.toJson()..['id'] = 'personal')
          .withDecision(kind: EntryKind.transfer);
      await store.save(LedgerData(entries: [legacy, corrected]));
      await store.close();
      device.secrets['ledger_key_v1'] = vault.key!;
    });
    await tester.runAsync(app.main);
    await FakeDevice.settle(tester);
    final controller = tester.widget<DeviceApp>(find.byType(DeviceApp)).controller;
    expect(controller.ledger['legacy']!.contributionPaise, 2000);
    expect(controller.ledger['legacy']!.category, Category.travel);
    expect(controller.ledger['personal']!.contributionPaise, 0);
    expect(controller.ledger.needsReview, isEmpty);
    expect(controller.data.entries.first.kind, EntryKind.unknown);
  });

  testWidgets(
    'the phone starts offline with encrypted storage and erases both slots from an enabled build',
    (tester) async {
      final device = FakeDevice.install(tester);
      const pass = DeviceCodeStore.gateway();
      const key = DeviceCodeStore.ownKey();
      final gateway = assistantFor(pass, address: 'https://gateway.example', offersTrial: true)!;
      final own = await tester.runAsync(() => ownKeyConnection(key));
      await pass.write(trialToken);
      await own!.save(fakeKey);
      await gateway.load();
      expect((gateway.isTrial, own.hasKey), (true, true));

      final cutOff = File('${device.folder.path}/recap.m4a')..writeAsBytesSync([1]);
      await tester.runAsync(app.main);
      expect(cutOff.existsSync(), isFalse, reason: 'a recording from before the app was closed');
      await device.passSetup(tester);
      await device.openSettings(tester);
      expect(find.text(s.assistantOff), findsOneWidget);
      expect(find.text(s.connect), findsNothing);
      expect(device.secrets.keys, contains('ledger_key_v1'));
      expect(File('${device.folder.path}/ledger/ledger.db').existsSync(), isTrue);
      final offline = tester.widget<DeviceApp>(find.byType(DeviceApp)).controller;
      expect(offline.offersAiChoice, isFalse);
      expect(device.secrets.length, 3);
      final erase = offline.eraseAll();
      await FakeDevice.settle(tester, until: () => !offline.erasing);
      await erase;
      await gateway.load();
      await own.load();
      expect((gateway.hasCode, own.hasKey), (false, false));
      expect((await pass.read(), await key.read()), (null, null));
    },
  );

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

  test('an iPhone gives a reason for each thing it asks for', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    final reasons = RegExp(r'<key>(NS\w+UsageDescription)</key>\s*<string>([^<]+)</string>');
    expect(
      {for (final m in reasons.allMatches(plist)) m[1]: m[2]!.contains('until you approve it')},
      {'NSMicrophoneUsageDescription': true, 'NSPhotoLibraryUsageDescription': true},
    );
  });
}
