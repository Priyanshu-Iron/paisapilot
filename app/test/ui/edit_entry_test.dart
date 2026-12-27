import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/discovery/upi_discovery.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/ui/app.dart';
import 'package:paisapilot/ui/strings.dart';

import '../fake_upi_apps.dart';
import '../shared.dart';

/// Changing a transaction from its own page.
void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  const s = Strings.english;
  final now = DateTime.parse('2026-12-26T21:00:00+05:30');
  late LedgerController controller;

  Entry paid(
    String id, {
    EntrySource source = EntrySource.screenshot,
    String merchant = 'Mira Fern',
    int paise = 14000,
    bool needsCheck = false,
  }) => Entry(
    id: id,
    source: source,
    at: DateTime.parse('2026-12-25T12:00:00+05:30'),
    timeKnown: false,
    merchant: merchant,
    amountPaise: paise,
    kind: EntryKind.expense,
    status: EntryStatus.settled,
    batch: 's1',
    needsCheck: needsCheck,
  );

  Future<void> open(
    WidgetTester tester,
    List<Entry> entries, {
    String tap = 'Mira Fern',
    AppLanguage language = AppLanguage.english,
    Object? installed,
    Size size = const Size(392, 1500),
    double text = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    FakeUpiApps(installed);
    final discovery = UpiDiscovery(supported: installed != null);
    addTearDown(discovery.dispose);
    controller = LedgerController(
      store: MemoryLedgerStore(LedgerData(entries: entries, language: language)),
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'new',
    );
    await controller.load();
    await tester.pumpWidget(
      PaisaPilotApp(key: UniqueKey(), controller: controller, discovery: discovery),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.of(language).transactions).last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(tap).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(tap).first);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).hitTestable().last);
    await tester.pumpAndSettle();
  }

  testWidgets('a name and Paid via can be changed, and what was recorded stays visible', (
    tester,
  ) async {
    await open(tester, [paid('a')]);
    expect(find.textContaining('Paid via'), findsNothing);
    await tapText(tester, s.edit);
    await tester.enterText(find.widgetWithText(TextFormField, 'Mira Fern'), 'Chai Stall');
    await tapText(tester, 'Unknown');
    await tapText(tester, 'Paytm');
    await tapText(tester, 'Save changes');
    expect(find.text('Chai Stall'), findsOneWidget);
    expect(find.text('Paid via Paytm'), findsOneWidget);
    expect(find.text('${s.recordedAs} Mira Fern'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
    await tapText(tester, 'Undo');
    expect(find.text('Mira Fern'), findsOneWidget);
    expect(find.textContaining(s.recordedAs), findsNothing);
  });

  testWidgets('a screenshot payment can also get another amount', (tester) async {
    await open(tester, [paid('a')]);
    await tapText(tester, s.edit);
    await tester.enterText(find.widgetWithText(TextFormField, '140'), '95.50');
    await tapText(tester, 'Save changes');
    expect(controller.ledger['a']!.contributionPaise, 9550);
    expect(find.text('₹95.50'), findsOneWidget);
  });

  testWidgets('an alert keeps the amount its app gave', (tester) async {
    await open(tester, [paid('a', source: EntrySource.alert)]);
    await tapText(tester, s.edit);
    expect(find.text('Amount in rupees'), findsNothing);
    expect(
      find.text('The amount and day come from the payment alert, so they stay.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextFormField).first, '');
    await tapText(tester, 'Save changes');
    expect(find.text('Enter a name'), findsOneWidget);
    expect(controller.data.entries.single.merchant, 'Mira Fern');
  });

  testWidgets('offers bank apps found on the phone, and the built-in ones even if they’re gone', (
    tester,
  ) async {
    await open(tester, [paid('a')], installed: const [kotak]);
    await tapText(tester, s.edit);
    await tapText(tester, 'Unknown');
    expect(find.text('PhonePe').hitTestable(), findsOneWidget);
    await tapText(tester, 'Kotak Bank');
    await tapText(tester, 'Save changes');
    expect(find.text('Paid via Kotak Bank'), findsOneWidget);
  });

  testWidgets('one tick gives Paid via to everything added with it', (tester) async {
    await open(tester, [paid('a', paise: 100), paid('b', merchant: 'Neem Books'), paid('c')]);
    await tapText(tester, s.edit);
    expect(find.textContaining('other payments added with this'), findsNothing);
    await tapText(tester, 'Unknown');
    await tapText(tester, 'BHIM');
    await tapText(tester, 'Also use it for the 2 other payments added with this one');
    await tapText(tester, 'Save changes');
    expect(controller.data.entries.map((e) => e.paidVia), ['BHIM', 'BHIM', 'BHIM']);
  });

  testWidgets('an unclear reading keeps its own question', (tester) async {
    await open(tester, [paid('a', needsCheck: true)]);
    expect(find.text(s.shakyFix), findsOneWidget);
    expect(find.text(s.edit), findsNothing);
  });

  testWidgets('has Hindi, and fits a small phone with large text', (tester) async {
    await open(tester, [paid('a')], language: AppLanguage.hindi);
    expect(find.text(Strings.hindi.edit), findsOneWidget);
    await open(tester, [paid('a')], size: const Size(320, 640), text: 2, tap: 'Mira Fern');
    await tapText(tester, s.edit);
    expect(tester.takeException(), isNull);
    expect(controller.ledger['a']!.state, EntryState.counted);
  });
}
