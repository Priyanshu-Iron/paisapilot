// Runs the real phone app, from its entry point, against a gateway on this computer that gives out
// free trials. Costs one real Sarvam 105B strategy call. live_choice_check.py in gateway/scripts
// starts both.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/launch.dart';
import 'package:paisapilot/launch_device.dart';
import 'package:paisapilot/ui/strings.dart';

import '../test/fake_device.dart';

void main() {
  const s = Strings.english;
  const choices = '{"situation":"cafe_visits","obstacle":"habit","priority":"keep_enjoying"}';

  testWidgets('trial from setup, preview, send once, nine left, offline', (tester) async {
    expect(buildOffersTrial, isTrue, reason: 'pass --dart-define=PAISAPILOT_TRIAL=true');
    // Flutter's tests block the network unless told otherwise.
    HttpOverrides.global = null;
    final device = FakeDevice.install(tester);
    bool shown(String text) => find.textContaining(text).evaluate().isNotEmpty;

    await tester.runAsync(launch);
    await device.passSetup(
      tester,
      onAiPage: () async {
        await FakeDevice.tap(tester, find.text(s.trialTitle));
        await FakeDevice.tap(tester, find.text(s.trialGet), until: () => shown(s.trialLeft(10)));
      },
    );
    expect(device.secrets['assistant_code_v1']?.startsWith('trial-'), isTrue);

    await FakeDevice.tap(tester, find.text(s.save));
    await FakeDevice.tap(tester, find.text('Ways to spend less'));
    for (final pick in ['Café visits', 'It’s a habit', 'Keep enjoying it']) {
      await FakeDevice.tap(tester, find.text(pick));
    }
    await FakeDevice.tap(tester, find.text('Ask Sarvam 105B'));
    expect(find.text(choices), findsOneWidget, reason: 'the exact message is shown first');
    expect(shown('You have 10 left.'), isTrue);
    final clock = Stopwatch()..start();
    await FakeDevice.tap(
      tester,
      find.text('Send once'),
      until: () => shown('Sarvam’s plan') || shown('built-in guide below still works'),
    );
    expect(find.text('Sarvam’s plan'), findsOneWidget);
    // ignore: avoid_print
    print('LIVE trial: a plan in ${clock.elapsed.inSeconds} s');

    await FakeDevice.tap(tester, find.byTooltip('Back'));
    await FakeDevice.tap(tester, find.text(s.today).last);
    await device.openSettings(tester);
    expect(find.text(s.trialLeft(9)), findsOneWidget);
    await FakeDevice.tap(tester, find.text(s.offlineMode));
    await FakeDevice.tap(tester, find.byTooltip('Back'));
    await FakeDevice.tap(tester, find.text(s.save));
    await FakeDevice.tap(tester, find.text('Ways to spend less'));
    for (final pick in ['Café visits', 'It’s a habit', 'Keep enjoying it']) {
      await FakeDevice.tap(tester, find.text(pick));
    }
    expect(find.text('Ask Sarvam 105B'), findsNothing);
    expect(find.text('Built-in guide'), findsOneWidget);

    await FakeDevice.tap(tester, find.byTooltip('Back'));
    await FakeDevice.tap(tester, find.text(s.today).last);
    await device.openSettings(tester);
    await FakeDevice.tap(tester, find.text(s.erase));
    await FakeDevice.tap(tester, find.text(s.erase).last, until: () => shown(s.getStarted));
    expect(device.secrets.containsKey('assistant_code_v1'), isFalse, reason: 'the pass is gone');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
