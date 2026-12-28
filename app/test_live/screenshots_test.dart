// Draws the pictures in docs/design/app: the screens for choosing how to use
// Sarvam, with a made-up gateway and made-up secrets, and the web demo's sample week. Makes no
// request.
//
//   flutter test test_live/screenshots_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/device_capture.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/demo/words.dart';
import 'package:paisapilot/discovery/upi_discovery.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/launch.dart' show loadHindiFont;
import 'package:paisapilot/launch_demo.dart' show demoApp, phone;
import 'package:paisapilot/ui/device_app.dart';
import 'package:paisapilot/ui/strings.dart';

import '../test/ai_doubles.dart';
import '../test/connected.dart';
import '../test/flutter_test_config.dart';
import '../test/shared.dart';

void main() => testExecutable(() {
  const s = Strings.english;

  Future<void> prepare(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(784, 1808)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      await loadHindiFont();
    });
  }

  Future<void> tap(WidgetTester tester, String text) async {
    if (find.text(text).evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        find.text(text),
        120,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(find.text(text).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> shoot(WidgetTester tester, String name) => tester.runAsync(() async {
    final view = tester.binding.renderViews.first;
    final layer = view.debugLayer! as OffsetLayer;
    final image = await layer.toImage(Offset.zero & const Size(784, 1808));
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('../docs/design/app/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });

  testWidgets('sample week', (tester) async {
    await prepare(tester);
    phone.reset();
    for (final channel in [DeviceCapture.channel, UpiDiscovery.channel]) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, phone.answer);
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
      );
    }
    await tester.pumpWidget((await tester.runAsync(demoApp))!);
    await tester.pumpAndSettle();
    final words = DemoWords.of(s);
    await tap(tester, words.skip);
    await tap(tester, words.playAlert);
    await tap(tester, words.allowAndRead);
    // Until the message about it is gone.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    await shoot(tester, 'today');
    await tap(tester, s.insights);
    await shoot(tester, 'insights');
    await tap(tester, s.askMoney);
    await shoot(tester, 'ask-money');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tap(tester, s.save);
    await shoot(tester, 'save');
    await tap(tester, s.transactions);
    await tap(tester, 'Sri Print Point');
    await shoot(tester, 'review');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.today_outlined));
    await tester.pumpAndSettle();
    var now = s;
    for (final language in [AppLanguage.hindi, AppLanguage.tamil, AppLanguage.bengali]) {
      await tester.tap(find.byTooltip(now.settings));
      await tester.pumpAndSettle();
      await tap(tester, language.label);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      now = Strings.of(language);
      await shoot(tester, 'today-${language.name}');
    }
  });

  testWidgets('AI choice screens', (tester) async {
    await prepare(tester);
    final internet = FakeInternet();
    final controller = LedgerController(
      store: MemoryLedgerStore(),
      hints: hints,
      strategies: strategies,
      clock: () => DateTime.parse('2026-12-26T12:00:00+05:30'),
      newId: () => 'typed',
      assistant: internet.gateway(FakeCodeStore()),
      ownKey: internet.ownKey(FakeCodeStore()),
    );
    await tester.pumpWidget(DeviceApp(controller: controller));
    await tester.pumpAndSettle();
    await shoot(tester, 'welcome');

    await tap(tester, s.getStarted);
    await tap(tester, s.useManual);
    await shoot(tester, 'ai-choice');
    await tap(tester, s.keyTitle);
    await tester.enterText(find.byType(TextField), fakeKey);
    await tester.pumpAndSettle();
    await shoot(tester, 'ai-own-key');
    await tap(tester, s.cancel);
    await tap(tester, s.trialTitle);
    await tap(tester, s.trialGet);
    await tap(tester, s.aiContinue);
    await tap(tester, s.skipGoal);
    internet.left = 1;
    await controller.assistant!.check();
    await tap(tester, s.save);
    await tap(tester, 'Ways to spend less');
    for (final pick in ['Café visits', 'It’s a habit', 'Keep enjoying it']) {
      await tap(tester, pick);
    }
    await tap(tester, 'Ask Sarvam 105B');
    await tap(tester, 'Send once');
    await tester.scrollUntilVisible(
      find.text(s.offlineMode),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await shoot(tester, 'ai-trial-over');
    expect(internet.toSarvam, isEmpty);
  });
});
