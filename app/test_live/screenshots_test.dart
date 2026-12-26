// Draws the phone screens for choosing how to use Sarvam, with a made-up gateway and made-up
// secrets. Makes no request.
//
//   flutter test test_live/screenshots_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/ui/device_app.dart';
import 'package:paisapilot/ui/strings.dart';

import '../test/ai_doubles.dart';
import '../test/connected.dart';
import '../test/flutter_test_config.dart';
import '../test/shared.dart';

void main() => testExecutable(() {
  const s = Strings.english;

  testWidgets('AI choice screens', (tester) async {
    tester.view
      ..physicalSize = const Size(784, 1808)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(
      () async => (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load(),
    );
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

    Future<void> tap(String text) async {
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

    Future<void> shoot(String name) => tester.runAsync(() async {
      final view = tester.binding.renderViews.first;
      final layer = view.debugLayer! as OffsetLayer;
      final image = await layer.toImage(Offset.zero & const Size(784, 1808));
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('../docs/design/app/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });

    await tap(s.getStarted);
    await tap(s.useManual);
    await shoot('ai-choice');
    await tap(s.keyTitle);
    await tester.enterText(find.byType(TextField), fakeKey);
    await tester.pumpAndSettle();
    await shoot('ai-own-key');
    await tap(s.cancel);
    await tap(s.trialTitle);
    await tap(s.trialGet);
    await tap(s.aiContinue);
    await tap(s.skipGoal);
    internet.left = 1;
    await controller.assistant!.check();
    await tap(s.save);
    await tap('Ways to spend less');
    for (final pick in ['Café visits', 'It’s a habit', 'Keep enjoying it']) {
      await tap(pick);
    }
    await tap('Ask Sarvam 105B');
    await tap('Send once');
    await tester.scrollUntilVisible(
      find.text(s.offlineMode),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await shoot('ai-trial-over');
    expect(internet.toSarvam, isEmpty);
  });
});
