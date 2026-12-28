// Asks your money in the whole app, on an emulator or simulator that has nothing else on it.
// Start it from .github/workflows/ios.yml. The payments are made up, nothing is stored, and a
// stand-in answers for Sarvam inside the app, so no request is made.
//
// Never run it on a phone someone uses: `flutter test -d` can uninstall the real PaisaPilot, and
// its ledger goes with it.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/assistant/gateway.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/demo/demo.dart';
import 'package:paisapilot/demo/pretend_sarvam.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/purpose_hints.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/domain/strategy.dart';
import 'package:paisapilot/launch.dart';
import 'package:paisapilot/ui/app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;

  late Demo week, later;
  late PurposeHints hints;
  late StrategyCatalog strategies;
  late PretendSarvam sarvam;

  setUpAll(() async {
    Future<Map<String, dynamic>> bundled(String name) async =>
        jsonDecode(await rootBundle.loadString('assets/shared/$name.json')) as Map<String, dynamic>;
    week = Demo.fromJson(await bundled('canonical_week'));
    later = Demo.fromJson(await bundled('followup_fortnight'));
    hints = await bundledHints();
    strategies = await bundledStrategies();
    sarvam = PretendSarvam(hints: hints, strategies: await bundled('strategies'));
  });

  testWidgets('answers here, asks once, and follows a correction', (tester) async {
    final assistant = AssistantConnection(
      address: PretendSarvam.address,
      newClient: sarvam.client,
      store: MemoryCodeStore(),
      offersTrial: true,
    );
    // The stand-in takes a moment, as Sarvam would.
    final started = assistant.startTrial();
    await tester.pump(const Duration(seconds: 3));
    expect(await started, isNull);
    final store = MemoryLedgerStore(
      LedgerData(
        entries: [...week.entries, ...later.entries],
        setup: SetupStage.done,
        aiEnabled: true,
      ),
    );
    final controller = LedgerController(
      store: store,
      hints: hints,
      strategies: strategies,
      clock: () => later.now,
      newId: () => 'unused',
      assistant: assistant,
    );
    await controller.load();
    await tester.pumpWidget(PaisaPilotApp(controller: controller));
    await tester.pumpAndSettle();

    Future<void> tap(Finder target) async {
      if (target.evaluate().isEmpty) {
        await tester.scrollUntilVisible(target, 200, scrollable: find.byType(Scrollable).first);
      }
      await tester.ensureVisible(target.first);
      await tester.pumpAndSettle();
      await tester.tap(target.first);
      await tester.pumpAndSettle();
    }

    await tap(find.byIcon(Icons.insights_outlined));
    await tap(find.text('Ask your money'));
    expect(find.text('Worked out on this device'), findsOneWidget);
    expect(find.text('Start with Food'), findsOneWidget);

    // Not sent, then sent once.
    await tap(find.text('Ask Sarvam 105B'));
    expect(find.textContaining('{"question":"start"'), findsOneWidget);
    expect(find.textContaining(RegExp(r'\{"question".*(Neem|₹|2026)')), findsNothing);
    await tap(find.text('Don’t send'));
    expect(find.text('Picked by Sarvam 105B'), findsNothing);
    await tap(find.text('Ask Sarvam 105B'));
    await tap(find.text('Send once'));
    final answer = find.text('Picked by Sarvam 105B');
    final waited = Stopwatch()..start();
    while (answer.evaluate().isEmpty && waited.elapsed < const Duration(seconds: 15)) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(answer, findsOneWidget);
    expect(find.text('Look at Food'), findsOneWidget);

    // Time for the workflow to take a picture.
    debugPrint('SHOW THE ANSWER');
    await Future<void>.delayed(const Duration(seconds: 8));

    await tap(find.text('Leave Food alone'));
    await tester.drag(find.byType(ListView).first, const Offset(0, 5000));
    await tester.pumpAndSettle();
    expect(find.text('Start with Travel'), findsOneWidget);
    expect(answer, findsNothing, reason: 'it was about Food');
    expect((await store.load()).leaveAlone, {Category.food});
    debugPrint('CHECKED ask your money');
  });
}
