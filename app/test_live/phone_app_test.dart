// Runs the real phone app, from its entry point, against a gateway that is running on this
// computer. Costs one real Sarvam 105B strategy call. `flutter test` leaves this folder out.
//
//   PAISAPILOT_CODE=<access code> flutter test test_live/phone_app_test.dart \
//     --dart-define=PAISAPILOT_GATEWAY=http://127.0.0.1:8000
//
// Secure storage and the private folder are stand-ins, because a computer has neither. The
// screens, encrypted ledger, connection and network requests are the app's own.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/launch_device.dart';
import 'package:paisapilot/ui/strings.dart';

import '../test/fake_device.dart';

void main() {
  const s = Strings.english;
  final code = Platform.environment['PAISAPILOT_CODE'] ?? '';
  const choices = '{"situation":"cafe_visits","obstacle":"habit","priority":"keep_enjoying"}';

  testWidgets('connect, preview, send once, read the plan, disconnect', (tester) async {
    expect(code, isNotEmpty, reason: 'set PAISAPILOT_CODE');
    // Flutter's tests block the network unless told otherwise.
    HttpOverrides.global = null;
    final device = FakeDevice.install(tester);
    bool shown(String text) => find.textContaining(text).evaluate().isNotEmpty;

    await tester.runAsync(launch);
    await device.passSetup(tester);
    await device.openSettings(tester);
    expect(find.text(s.assistantNotSetUp('127.0.0.1')), findsOneWidget);

    await FakeDevice.tap(tester, find.text(s.connect));
    await tester.enterText(find.byType(TextField), code);
    await FakeDevice.tap(
      tester,
      find.text(s.checkAndConnect),
      until: () => shown(s.assistantSwitchedOff),
    );
    expect(device.secrets['assistant_code_v1'] == code, isTrue, reason: 'kept in secure storage');
    await FakeDevice.tap(tester, find.text(s.assistant), until: () => shown(s.assistantWorking));

    await FakeDevice.tap(tester, find.byTooltip('Back'));
    await FakeDevice.tap(tester, find.text(s.save));
    await FakeDevice.tap(tester, find.text('Ways to spend less'));
    for (final pick in ['Café visits', 'It’s a habit', 'Keep enjoying it']) {
      await FakeDevice.tap(tester, find.text(pick));
    }
    await FakeDevice.tap(tester, find.text('Ask Sarvam 105B'));
    expect(find.text(choices), findsOneWidget, reason: 'the exact message is shown first');
    final clock = Stopwatch()..start();
    await FakeDevice.tap(
      tester,
      find.text('Send once'),
      until: () => shown('Sarvam’s plan') || shown('built-in guide below still works'),
    );
    expect(find.text('Sarvam’s plan'), findsOneWidget);
    final steps = [
      for (final text in tester.widgetList<Text>(find.byType(Text)))
        if (RegExp(r'^\d\. ').hasMatch(text.data ?? '')) text.data!,
    ];
    // ignore: avoid_print
    print('Sarvam 105B answered in ${clock.elapsed.inSeconds} s: ${jsonEncode(steps)}');

    await FakeDevice.tap(tester, find.byTooltip('Back'));
    await FakeDevice.tap(tester, find.text(s.today).last);
    await device.openSettings(tester);
    await FakeDevice.tap(tester, find.text(s.disconnect));
    await FakeDevice.tap(
      tester,
      find.text(s.disconnect).last,
      until: () => shown(s.assistantNotSetUp('127.0.0.1')),
    );
    expect(device.secrets.keys, ['ledger_key_v1'], reason: 'the code is gone');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
