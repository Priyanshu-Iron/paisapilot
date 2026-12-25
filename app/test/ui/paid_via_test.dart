import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/payment_app.dart';
import 'package:paisapilot/ui/app.dart';

import '../shared.dart';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  late LedgerController controller;

  PaymentApp app(String package, String name) => PaymentApp.of(package, name)!;

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).hitTestable().last);
    await tester.pumpAndSettle();
  }

  Future<void> openSheet(WidgetTester tester, List<PaymentApp> apps) async {
    tester.view
      ..physicalSize = const Size(392, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    controller = LedgerController(
      store: MemoryLedgerStore(LedgerData(paymentApps: apps)),
      hints: hints,
      clock: () => DateTime.parse('2026-11-22T19:00:00+05:30'),
      newId: () => 'typed',
    );
    await controller.load();
    await tester.pumpWidget(PaisaPilotApp(controller: controller));
    await tester.pumpAndSettle();
    await tapText(tester, 'Add expense');
    await tester.enterText(find.byType(TextFormField).at(0), '40');
    await tester.enterText(find.byType(TextFormField).at(1), 'Tea Stall');
    await tester.pumpAndSettle();
  }

  testWidgets('a picked bank app can be chosen and is shown on the transaction', (tester) async {
    await openSheet(tester, [app('com.example.kotak', 'Kotak Bank')]);
    await tapText(tester, 'Unknown');
    await tapText(tester, 'Kotak Bank');
    await tapText(tester, 'Save expense');
    final entry = controller.data.entries.single;
    expect((entry.paymentPlatform, entry.paymentApp), (PaymentPlatform.otherUpi, 'Kotak Bank'));
    expect(entry.source, EntrySource.manual);

    await tapText(tester, 'Transactions');
    await tapText(tester, 'Tea Stall');
    expect(find.text('Paid via Kotak Bank'), findsOneWidget);
  });

  testWidgets('apps that share a name are offered once', (tester) async {
    await openSheet(tester, [
      app('com.example.kotak', 'Kotak Bank'),
      app('com.example.kotak.two', 'Kotak Bank'),
      app('com.example.fake', 'Paytm'),
    ]);
    expect(tester.takeException(), isNull);
    await tapText(tester, 'Unknown');
    expect(find.text('Kotak Bank').hitTestable(), findsOneWidget);
    expect(find.text('Paytm').hitTestable(), findsOneWidget);
  });

  testWidgets('without picked apps the built-in choices are unchanged', (tester) async {
    await openSheet(tester, const []);
    await tapText(tester, 'Unknown');
    for (final platform in PaymentPlatform.values) {
      expect(find.text(platform.label), findsWidgets, reason: platform.label);
    }
    await tapText(tester, 'Other UPI');
    await tapText(tester, 'Save expense');
    final entry = controller.data.entries.single;
    expect((entry.paymentPlatform, entry.paymentApp), (PaymentPlatform.otherUpi, null));
  });
}
