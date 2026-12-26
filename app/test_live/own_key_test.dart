// Runs the real phone app, from its entry point, with a real Sarvam key and no gateway. Costs one
// real Sarvam 105B category call, for the made-up word "print". live_choice_check.py in
// gateway/scripts starts it and keeps the key out of the output.
//
// Secure storage and the private folder are stand-ins, because a computer has neither.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/launch.dart';
import 'package:paisapilot/launch_device.dart';
import 'package:paisapilot/ui/strings.dart';

import '../test/fake_device.dart';

void main() {
  const s = Strings.english;
  final key = Platform.environment['SARVAM_API_KEY'] ?? '';

  testWidgets('own key from setup, preview, send once, erase the key', (tester) async {
    expect(key.isNotEmpty, isTrue, reason: 'set SARVAM_API_KEY');
    expect(buildOffersOwnKey, isTrue, reason: 'pass --dart-define=PAISAPILOT_BYOK=true');
    // Flutter's tests block the network unless told otherwise.
    HttpOverrides.global = null;
    final device = FakeDevice.install(tester);
    bool shown(String text) => find.textContaining(text).evaluate().isNotEmpty;

    await tester.runAsync(launch);
    await device.passSetup(
      tester,
      onAiPage: () async {
        expect(find.text(s.trialTitle), findsNothing, reason: 'this build has no gateway');
        await FakeDevice.tap(tester, find.text(s.keyTitle));
        await tester.enterText(find.byType(TextField), key);
        await FakeDevice.tap(tester, find.text(s.keySave), until: () => shown(s.keySaved));
      },
    );
    // Compared this way so a failure can't print it.
    expect(device.secrets['sarvam_key_v1'] == key, isTrue, reason: 'kept in secure storage');

    await FakeDevice.tap(tester, find.text('Add expense').first);
    await tester.enterText(find.byType(TextFormField).at(0), '120');
    await tester.enterText(find.byType(TextFormField).at(1), 'Sri Print Point');
    await FakeDevice.tap(tester, find.text('Save expense'));
    await FakeDevice.tap(tester, find.text(s.transactions));
    await FakeDevice.tap(tester, find.text('Sri Print Point').last);
    await FakeDevice.tap(tester, find.text('Ask Sarvam'));
    await FakeDevice.tap(tester, find.widgetWithText(FilterChip, 'print'));
    await FakeDevice.tap(tester, find.text('Preview message (1)'));
    expect(find.text('{"hints":["print"]}'), findsOneWidget, reason: 'the exact message');
    expect(shown('straight from this phone, not through PaisaPilot'), isTrue);
    final clock = Stopwatch()..start();
    await FakeDevice.tap(
      tester,
      find.text('Send once'),
      until: () => shown('Sarvam suggests') || shown('Sarvam isn’t sure') || shown('No suggestion'),
    );
    expect(find.text('No suggestion'), findsNothing);
    final answer = tester
        .widgetList<Text>(find.textContaining(RegExp('^Sarvam (suggests|isn’t)')))
        .first
        .data;
    // ignore: avoid_print
    print('LIVE own key: "$answer" in ${clock.elapsedMilliseconds} ms');

    await FakeDevice.tap(tester, find.byTooltip('Back'));
    await FakeDevice.tap(tester, find.text(s.today).last);
    await device.openSettings(tester);
    expect(find.text(s.keyWorking), findsOneWidget);
    await FakeDevice.tap(tester, find.text(s.keyErase));
    await FakeDevice.tap(tester, find.text(s.keyErase).last, until: () => shown(s.keyDetail));
    expect(device.secrets.keys, ['ledger_key_v1'], reason: 'the key is gone');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
