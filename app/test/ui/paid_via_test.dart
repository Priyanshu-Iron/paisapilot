import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/discovery/upi_discovery.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/payment_app.dart';
import 'package:paisapilot/ui/app.dart';

import '../fake_android.dart';
import '../fake_upi_apps.dart';
import '../shared.dart';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  late LedgerController controller;
  late FakeUpiApps upi;

  PaymentApp app(String package, String name) => PaymentApp.of(package, name)!;

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).hitTestable().last);
    await tester.pumpAndSettle();
  }

  /// [installed] is what Android says can open a UPI link. Leave it out for an iPhone.
  Future<void> openSheet(WidgetTester tester, List<PaymentApp> apps, {Object? installed}) async {
    tester.view
      ..physicalSize = const Size(392, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    upi = FakeUpiApps(installed);
    final discovery = UpiDiscovery(supported: installed != null);
    addTearDown(discovery.dispose);
    controller = LedgerController(
      store: MemoryLedgerStore(LedgerData(paymentApps: apps)),
      hints: hints,
      strategies: strategies,
      clock: () => DateTime.parse('2026-11-22T19:00:00+05:30'),
      newId: () => 'typed',
    );
    await controller.load();
    await tester.pumpWidget(PaisaPilotApp(controller: controller, discovery: discovery));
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
    expect(upi.calls, isEmpty, reason: 'an iPhone is never asked what is installed');
  });

  testWidgets('a UPI app found on the phone can be chosen without being picked first', (
    tester,
  ) async {
    await openSheet(tester, const [], installed: const [kotak, hdfc]);
    expect(upi.calls, ['installed']);
    await tapText(tester, 'Unknown');
    await tapText(tester, 'HDFC Bank');
    await tapText(tester, 'Save expense');
    final entry = controller.data.entries.single;
    expect((entry.paymentPlatform, entry.paymentApp), (PaymentPlatform.otherUpi, 'HDFC Bank'));
    expect(entry.source, EntrySource.manual);
    expect(controller.data.paymentApps, isEmpty);
  });

  testWidgets('a picked app that is also found is offered once', (tester) async {
    await openSheet(
      tester,
      [app('com.example.kotak', 'Kotak Bank')],
      installed: const [kotak, hdfc],
    );
    await tapText(tester, 'Unknown');
    expect(find.text('Kotak Bank').hitTestable(), findsOneWidget);
    expect(find.text('HDFC Bank').hitTestable(), findsOneWidget);
  });

  testWidgets('a built-in app keeps our name, whatever Android calls it', (tester) async {
    await openSheet(
      tester,
      const [],
      installed: const [
        {'package': 'com.google.android.apps.nbu.paisa.user', 'label': 'GPay'},
      ],
    );
    await tapText(tester, 'Unknown');
    expect(find.text('GPay'), findsNothing);
    expect(find.text('Google Pay').hitTestable(), findsOneWidget);
    expect(find.text('PhonePe').hitTestable(), findsNothing);
    expect(find.text('Paytm').hitTestable(), findsNothing);
    expect(find.text('BHIM').hitTestable(), findsNothing);
  });

  testWidgets('Android excludes saved apps that are not installed', (tester) async {
    await openSheet(tester, [app('com.example.kotak', 'Kotak Bank')], installed: const [hdfc]);
    await tapText(tester, 'Unknown');
    expect(find.text('Kotak Bank').hitTestable(), findsNothing);
    expect(find.text('HDFC Bank').hitTestable(), findsOneWidget);
    expect(find.text('Other UPI').hitTestable(), findsOneWidget);
  });

  testWidgets('an app that disappears while the form is open stays chosen', (tester) async {
    await openSheet(tester, const [], installed: const [kotak]);
    await tapText(tester, 'Unknown');
    await tapText(tester, 'Kotak Bank');
    upi.reply = const <Object?>[];
    final android = FakeAndroid();
    await android.sendLifecycle(AppLifecycleState.inactive);
    await android.sendLifecycle(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(upi.calls, hasLength(2));
    expect(tester.takeException(), isNull);
    await tapText(tester, 'Save expense');
    expect(controller.data.entries.single.paidVia, 'Kotak Bank');
  });

  testWidgets('a failed look leaves the built-in choices', (tester) async {
    await openSheet(tester, const [], installed: 'not a list');
    await tapText(tester, 'Unknown');
    await tapText(tester, 'Cash');
    await tapText(tester, 'Save expense');
    expect(controller.data.entries.single.paymentPlatform, PaymentPlatform.cash);
  });
}
