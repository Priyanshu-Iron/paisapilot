// Goes through a week on Save in the whole app, on an emulator or simulator that has nothing else
// on it. Start it from .github/workflows/ios.yml. The payments are made up, nothing is stored, and
// anything that tried to reach a gateway would fail the test.
//
// Never run it on a phone someone uses: `flutter test -d` can uninstall the real PaisaPilot, and
// its ledger goes with it.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/assistant/gateway.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/demo/demo.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/launch.dart';
import 'package:paisapilot/ui/app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;

  testWidgets('a refund, an idea, a week and its review, with nothing sent', (tester) async {
    final json = jsonDecode(
      await rootBundle.loadString('assets/shared/save_month.json'),
    ) as Map<String, dynamic>;
    final month = Demo.fromJson(json);
    final later = Demo.fromJson(json['later'] as Map<String, dynamic>);
    var clock = month.now;
    var ids = 0;
    var requests = 0;
    final store = MemoryLedgerStore(LedgerData(entries: month.entries, setup: SetupStage.done));
    final controller = LedgerController(
      store: store,
      hints: await bundledHints(),
      strategies: await bundledStrategies(),
      clock: () => clock,
      newId: () => 'typed${ids++}',
      assistant: AssistantConnection(
        address: Uri.parse('https://sample-gateway.invalid'),
        newClient: () => MockClient((_) {
          requests++;
          throw StateError('Nothing may be sent.');
        }),
        store: MemoryCodeStore(),
      ),
    );
    await controller.load();
    await tester.pumpWidget(PaisaPilotApp(controller: controller));
    await tester.pumpAndSettle();

    Future<void> see(Finder target) async {
      if (target.evaluate().isEmpty) {
        final list = find.byType(Scrollable).hitTestable().last;
        await tester.drag(list, const Offset(0, 5000));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(target.first, 200, scrollable: list);
      }
      await tester.ensureVisible(target.first);
      await tester.pumpAndSettle();
    }

    Future<void> tap(String text) async {
      await see(find.text(text));
      await tester.tap(find.text(text).first);
      await tester.pumpAndSettle();
    }

    await tap('Save');
    expect(find.text('Check first'), findsOneWidget);
    await tap('Check it');
    await tap('11 Nov · Zaika Express · ₹420');
    await see(find.text('13 times in 4 weeks · ₹5,460 after refunds'));
    expect(find.text('One fewer a week: about ₹380–₹390 less'), findsOneWidget);

    // Time for the workflow to take a picture.
    debugPrint('SHOW THE IDEA');
    await Future<void>.delayed(const Duration(seconds: 8));

    await tap('Try this for a week');
    await tap('Start this week');
    await see(find.text('Zaika Express · day 1 of 7'));
    for (final e in later.entries) {
      await controller.addExpense(
        merchant: e.merchant,
        amountPaise: e.amountPaise,
        at: e.at,
        category: e.userCategory,
      );
    }
    clock = later.now;
    await tap('Today');
    await tap('Save');
    await tap('Yes');
    await see(find.text('₹360 less than usual'));
    expect((await store.load()).weekPlan!.answer, isNotNull);
    expect(requests, 0);

    debugPrint('SHOW THE REVIEW');
    await Future<void>.delayed(const Duration(seconds: 8));
    debugPrint('CHECKED save');
  });
}
