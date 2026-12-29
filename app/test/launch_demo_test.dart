import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/capture/device_capture.dart';
import 'package:paisapilot/demo/pretend_sarvam.dart';
import 'package:paisapilot/demo/words.dart';
import 'package:paisapilot/discovery/upi_discovery.dart';
import 'package:paisapilot/launch_demo.dart';
import 'package:paisapilot/ui/device_app.dart';
import 'package:paisapilot/ui/strings.dart';

/// The published demo from its own entry point: no gateway, so Sarvam is pretend.
void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  const s = Strings.english;
  final words = DemoWords.of(s);

  Future<void> open(WidgetTester tester, {Size size = const Size(392, 904)}) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // In a browser the binding does this. Here the test binding is already in place.
    phone.reset();
    for (final channel in [DeviceCapture.channel, UpiDiscovery.channel]) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, phone.answer);
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
      );
    }
    await tester.pumpWidget((await tester.runAsync(demoApp))!);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    for (final step in [200.0, -200.0]) {
      for (var i = 0; i < 30 && target.hitTestable().evaluate().isEmpty; i++) {
        final lists = find.byType(ListView).hitTestable();
        final list = lists.evaluate().isEmpty ? find.byType(Scrollable).last : lists.last;
        await tester.dragFrom(
          tester.getRect(list).topCenter + const Offset(0, 60),
          Offset(0, -step),
        );
        await tester.pumpAndSettle();
      }
    }
    await tester.tap(target.hitTestable().last);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) => tap(tester, find.text(text));

  Future<void> menu(WidgetTester tester, String item) async {
    await tap(tester, find.byTooltip(words.options));
    await tapText(tester, item);
  }

  /// Goes through setup the short way and opens the sample week.
  Future<void> skip(WidgetTester tester) => tapText(tester, words.skip);

  testWidgets('starts like a new phone: language first, labelled as pretend, nothing recorded', (
    tester,
  ) async {
    await open(tester);
    expect(find.byType(DeviceApp), findsOneWidget);
    expect(find.text(words.welcome), findsOneWidget);
    expect(find.text(s.chooseLanguage), findsOneWidget);
    expect(find.text(words.webDemo), findsOneWidget);

    await tapText(tester, 'हिन्दी');
    expect(find.text(Strings.hindi.getStarted), findsOneWidget);
    expect(find.text(DemoWords.of(Strings.hindi).webDemo), findsOneWidget);
    await tapText(tester, 'English');
    expect(find.text(s.getStarted), findsOneWidget);
  });

  testWidgets('the whole first run: alerts, a trial, a goal, then an alert is read', (
    tester,
  ) async {
    await open(tester);
    await tapText(tester, s.getStarted);
    expect(find.text(words.phone), findsOneWidget);
    await tapText(tester, s.setUpAlerts);
    await tap(tester, find.widgetWithText(SwitchListTile, 'Google Pay'));
    await tapText(tester, s.agree);
    expect(phone.access, isFalse, reason: 'choosing an app gives no access');
    await tapText(tester, s.openAccess);
    expect(find.text(words.accessPretend), findsOneWidget);
    await tap(tester, find.byType(Switch));
    await tapText(tester, words.deny);
    expect(phone.access, isFalse);
    await tap(tester, find.byType(Switch));
    await tapText(tester, words.allow);
    await tapText(tester, words.backToApp);
    await tester.scrollUntilVisible(
      find.text(s.alertsOn('Google Pay')),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tapText(tester, s.continueWithAlerts);

    expect(find.text(words.sarvam), findsOneWidget);
    await tapText(tester, s.trialTitle);
    await tapText(tester, s.trialGet);
    expect(find.text(s.trialLeft(10)), findsOneWidget);
    await tapText(tester, s.aiContinue);
    await tester.enterText(find.byType(TextFormField).first, 'A bicycle');
    await tester.enterText(find.byType(TextFormField).last, '12000');
    await tapText(tester, s.saveGoal);

    expect(find.text(s.emptyTitle), findsOneWidget);
    await tapText(tester, words.playAlert);
    expect(find.text(words.alertFrom('Google Pay')), findsOneWidget);
    await tapText(tester, words.readAlert);
    expect(find.text(words.alertRead('₹120', 'Sri Print Point')), findsOneWidget);
    expect(find.text('₹120'), findsWidgets);
    expect(find.text('A bicycle'), findsOneWidget);

    await menu(tester, words.loadWeek);
    expect(find.text('₹1,908'), findsOneWidget, reason: 'added to what was there');
    expect(find.text('A bicycle'), findsOneWidget);
  });

  testWidgets('manual and offline, then an expense, then start again', (tester) async {
    await open(tester);
    await tapText(tester, s.getStarted);
    await tapText(tester, s.useManual);
    await tapText(tester, s.aiContinue);
    await tapText(tester, s.skipGoal);
    await tapText(tester, s.addExpense);
    await tester.enterText(find.byType(TextFormField).at(0), '40');
    await tester.enterText(find.byType(TextFormField).at(1), 'Tea Stall');
    await tapText(tester, 'Save expense');
    expect(find.text('₹40'), findsWidgets);

    await menu(tester, words.startAgain);
    await tapText(tester, words.keepGoing);
    expect(find.text('₹40'), findsWidgets);
    await menu(tester, words.startAgain);
    await tapText(tester, words.startAgain);
    expect(find.text(s.chooseLanguage), findsOneWidget);
    await skip(tester);
    expect(find.text('Tea Stall'), findsNothing);
    expect(find.text('₹1,788'), findsOneWidget);
  });

  testWidgets('own key: there is nowhere to type one, and answers are called examples', (
    tester,
  ) async {
    await open(tester);
    await tapText(tester, s.getStarted);
    await tapText(tester, s.useManual);
    await tapText(tester, s.keyTitle);
    expect(find.text(words.key), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tapText(tester, words.useKey);
    expect(find.text(s.keySaved), findsOneWidget);
    await skip(tester);

    await tapText(tester, s.save);
    await tapText(tester, 'Ways to spend less');
    for (final pick in ['Café visits', 'It’s a habit', 'Keep enjoying it']) {
      await tapText(tester, pick);
    }
    await tapText(tester, 'Ask Sarvam 105B');
    expect(find.text(words.sending), findsOneWidget);
    await tapText(tester, 'Send once');
    expect(find.text(words.examplePlan), findsOneWidget);
    expect(find.text(words.answer), findsOneWidget);
    expect(find.text('Sarvam’s plan'), findsNothing);
  });

  testWidgets('a category example has to be saved by the person', (tester) async {
    await open(tester);
    await tapText(tester, s.getStarted);
    await tapText(tester, s.useManual);
    await tapText(tester, s.trialTitle);
    await tapText(tester, s.trialGet);
    await skip(tester);
    await tapText(tester, words.playAlert);
    expect(find.text(words.alertsOff('PhonePe')), findsOneWidget, reason: 'manual entry');
    await tapText(tester, words.notNow);
    expect(phone.access, isFalse);
    await tapText(tester, words.playAlert);
    expect(find.textContaining('SRI PRINT POINT'), findsOneWidget, reason: 'not skipped');
    await tapText(tester, words.allowAndRead);
    await tapText(tester, s.transactions);
    await tapText(tester, 'Sri Print Point');
    expect(find.textContaining('PhonePe'), findsWidgets);
    await tapText(tester, 'Ask Sarvam');
    await tester.scrollUntilVisible(
      find.text('print'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tapText(tester, 'print');
    await tapText(tester, 'Preview message (1)');
    await tapText(tester, 'Send once');
    expect(find.text('Example suggestion: Education'), findsOneWidget);
    expect(find.text(words.answer), findsOneWidget);
    await tapText(tester, 'Save category');
    await tapText(tester, s.today);
    expect(find.text('Education'), findsOneWidget);
  });

  testWidgets('every sample alert can be played, and the password is ignored', (tester) async {
    await open(tester);
    await skip(tester);
    await tapText(tester, words.playAlert);
    await tapText(tester, words.allowAndRead);
    for (var i = 0; i < 3; i++) {
      await tapText(tester, words.playAlert);
      await tapText(tester, words.readAlert);
    }
    expect(find.text(words.alertIgnored), findsOneWidget);
    expect(find.text('₹1,908'), findsOneWidget);
    expect(find.text(words.playAlert), findsNothing);
    await tapText(tester, words.loadMonth);
    expect(
      tester.widget<TextButton>(find.widgetWithText(TextButton, words.playAlert)).onPressed,
      isNull,
      reason: 'nothing is left to play or skip to',
    );
  });

  testWidgets('a month of payments leads from a refund to a week’s review', (tester) async {
    await open(tester);
    await tap(tester, find.byTooltip(words.options));
    expect(find.text(words.loadMonth), findsNothing, reason: 'setup comes first');
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();
    await skip(tester);
    await menu(tester, words.loadMonth);
    expect(find.text(words.monthLoaded), findsOneWidget);
    await tapText(tester, s.save);
    expect(find.text('Check first'), findsOneWidget);
    await tapText(tester, 'Check it');
    await tapText(tester, '11 Nov · Zaika Express · ₹420');
    expect(find.text('13 times in 4 weeks · ₹5,460 after refunds'), findsOneWidget);
    expect(find.text(words.skipWeek), findsNothing, reason: 'nothing has been started');
    await tap(tester, find.text('Try this for a week').first);
    await tapText(tester, 'Start this week');
    await tapText(tester, words.skipWeek);
    expect(find.text(words.weekSkipped), findsOneWidget);
    await tapText(tester, s.save);
    await tapText(tester, 'Yes');
    expect(find.text('₹360 less than usual'), findsOneWidget);

    await menu(tester, words.startAgain);
    await tapText(tester, words.startAgain);
    await skip(tester);
    expect(find.text('₹1,788'), findsOneWidget, reason: 'back in the sample week');
  });

  testWidgets('the month speaks Hindi, also right after an English visit', (tester) async {
    const h = Strings.hindi;
    final hindi = DemoWords.of(h);
    await open(tester);
    await skip(tester);
    await menu(tester, words.loadMonth);
    await menu(tester, words.startAgain);
    await tapText(tester, words.startAgain);
    expect(find.text(words.monthLoaded), findsNothing);
    await tapText(tester, 'हिन्दी');
    await tapText(tester, hindi.skip);
    await tap(tester, find.byTooltip(hindi.options));
    await tapText(tester, hindi.loadMonth);
    expect(find.text(hindi.monthLoaded), findsOneWidget);
    expect(find.text(words.monthLoaded), findsNothing);
  });

  testWidgets('the month keeps what the person typed, and erasing goes back', (tester) async {
    await open(tester);
    await skip(tester);
    await tapText(tester, s.addExpense);
    await tester.enterText(find.byType(TextFormField).at(0), '77');
    await tester.enterText(find.byType(TextFormField).at(1), 'My Own Shop');
    await tapText(tester, s.saveExpense);
    await menu(tester, words.loadMonth);
    await tapText(tester, s.transactions);
    await tester.enterText(find.byType(TextField), 'My Own');
    await tester.pumpAndSettle();
    expect(find.text('My Own Shop'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Neem');
    await tester.pumpAndSettle();
    expect(find.text('Neem Café'), findsNothing, reason: 'the sample week made way');

    await tapText(tester, s.today);
    await tap(tester, find.byTooltip(s.settings));
    await tapText(tester, s.erase);
    await tapText(tester, s.erase);
    await skip(tester);
    expect(find.text('₹1,788'), findsOneWidget);
  });

  testWidgets('money sent to a person stays out of spending until its type is chosen', (
    tester,
  ) async {
    await open(tester);
    await skip(tester);
    await tapText(tester, words.playAlert);
    await tapText(tester, words.allowAndRead);
    await tapText(tester, words.playAlert);
    await tapText(tester, words.readAlert);
    expect(find.text('₹1,908'), findsOneWidget);
    await tapText(tester, s.transactions);
    await tapText(tester, 'Asha');
    expect(find.text(s.chooseType), findsOneWidget);
    await tapText(tester, s.sentMoney);
    await tapText(tester, 'Asha');
    expect(find.text(s.transferMoney), findsOneWidget);
    await tapText(tester, s.changeType);
    await tapText(tester, s.bought);
    await tap(tester, find.byTooltip('Back'));
    await tapText(tester, s.today);
    expect(find.text('₹2,308'), findsOneWidget);
  });

  testWidgets('the pretend phone keeps opposite payments apart, as Android does', (tester) async {
    await open(tester);
    await skip(tester);
    const source = 'com.phonepe.app';
    await phone.allow(source);
    final at = DateTime.utc(2026, 11, 22, 12);
    await phone.post('You received ₹73 from Mira Fern. UTR: 720000000001', source: source, at: at);
    await phone.post(
      'You sent ₹73 back to Mira Fern. UPI Ref No. 720000000002',
      source: source,
      at: at,
    );
    await tester.pumpAndSettle();
    expect(find.text('₹1,788'), findsOneWidget);
    await tapText(tester, s.transactions);
    expect(find.text('Mira Fern'), findsNWidgets(2));
  });

  test('the demo names the app version it was built from', () {
    final version = RegExp(
      r'^version: ([\d.]+)',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())![1]!;
    for (final strings in [Strings.english, Strings.hindi]) {
      expect(DemoWords.of(strings).aboutPhone, contains('v$version'));
    }
  });

  testWidgets('settings change the language and erase back to the first page', (tester) async {
    await open(tester);
    await skip(tester);
    await tap(tester, find.byTooltip(s.settings));
    await tapText(tester, 'हिन्दी');
    expect(find.text(Strings.hindi.settings), findsOneWidget);
    await tapText(tester, 'English');
    await tapText(tester, s.erase);
    await tapText(tester, s.erase);
    expect(find.text(s.startedOver(alerts: true)), findsOneWidget);
    expect(find.text(words.skip), findsOneWidget);
  });

  testWidgets('the built-in guide and voice samples work without Sarvam', (tester) async {
    await open(tester);
    await skip(tester);
    await tapText(tester, 'Try a spoken expense');
    await tap(tester, find.byType(ChoiceChip).first);
    await tapText(tester, 'Use the written version');
    expect(find.text('Typed in advance. Not from Sarvam.'), findsOneWidget);
    await tap(tester, find.byTooltip('Back'));
    await tapText(tester, s.save);
    await tapText(tester, 'Ways to spend less');
    for (final pick in ['Online shopping', 'Offers are tempting', 'Least effort']) {
      await tapText(tester, pick);
    }
    await tester.scrollUntilVisible(
      find.text('1. Set a cap before you start'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Ask Sarvam 105B'), findsNothing);
  });

  for (final (name, size, scale) in [
    ('a small phone at double text size', const Size(320, 640), 2.0),
    ('a wide window', const Size(1280, 800), 1.0),
  ]) {
    testWidgets('setup and the demo’s own pages fit $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, size: size);
      await menu(tester, words.about);
      await tapText(tester, words.close);
      await tapText(tester, s.getStarted);
      await tapText(tester, s.setUpAlerts);
      await tap(tester, find.widgetWithText(SwitchListTile, 'Paytm'));
      await tapText(tester, s.agree);
      await tapText(tester, s.openAccess);
      await tapText(tester, words.backToApp);
      await skip(tester);
      await tapText(tester, words.playAlert);
      await tapText(tester, words.allowAndRead);
      await menu(tester, words.loadMonth);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the demo’s own controls are labelled, large enough and readable', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    Future<void> meetsGuidelines() async {
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    }

    await meetsGuidelines();
    // The app's own pages must not hide the bar from a screen reader.
    for (final label in [words.webDemo, words.skip, s.getStarted]) {
      expect(find.semantics.byLabel(label), findsOne, reason: label);
    }
    await skip(tester);
    await tapText(tester, words.playAlert);
    await meetsGuidelines();
    semantics.dispose();
  });

  test('nothing the demo adds can open a connection or ask the browser for anything', () {
    expect(PretendSarvam.address.host, endsWith('.invalid'));
    final code = [
      for (final file in Directory('lib/demo').listSync().whereType<File>())
        file.readAsStringSync(),
    ].join();
    for (final way in ['Client(', 'fetch(', 'XMLHttpRequest', 'Notification.', 'localStorage']) {
      expect(code.replaceAll('_PretendClient(', ''), isNot(contains(way)));
    }
  });

  testWidgets('missed payments are found from saved examples only', (tester) async {
    await open(tester);
    await skip(tester);
    await menu(tester, words.missed);
    expect(
      find.text('These are saved examples. Nothing on this page is sent to Sarvam.'),
      findsOneWidget,
    );
    expect(find.text('Read it live'), findsNothing);
    await tester.tap(find.text('Saved example').first);
    await tester.pumpAndSettle();
    expect(find.text('Saved example, not live'), findsOneWidget);
    await tapText(tester, 'Add 1');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text(words.webDemo), findsOneWidget);
  });
}
