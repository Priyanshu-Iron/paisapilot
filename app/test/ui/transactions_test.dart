import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/money.dart';
import 'package:paisapilot/ui/app.dart';
import 'package:paisapilot/ui/strings.dart';
import 'package:paisapilot/ui/widgets.dart';

import '../domain/insights_test.dart' show now, paid, rules;
import '../shared.dart';

/// The filters above the list of transactions.
void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  const s = Strings.english;
  late LedgerController controller;

  final spending = [
    paid('11-20', 'Reed Mart', 900),
    paid('12-02', 'Neem Cafe', 412),
    paid('12-03', 'Neem Cafe', 88, via: PaymentPlatform.googlePay),
    paid('12-10', 'Gulmohar Books', 300, via: PaymentPlatform.unknown),
    paid('12-11', 'Reed Mart', 200, reference: '900000000001'),
    paid(
      '12-15',
      'Reed Mart',
      50,
      via: PaymentPlatform.unknown,
      kind: EntryKind.refund,
      reference: '900000000001',
    ),
    paid('12-15', 'Asha Reed', 70, kind: EntryKind.unknown),
  ];

  Future<void> start(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.english,
    Size size = const Size(392, 1800),
    double text = 1,
    List<Entry>? entries,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.reset);
    controller = LedgerController(
      store: MemoryLedgerStore(
        LedgerData(entries: entries ?? spending, rules: rules, language: language),
      ),
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'typed',
    );
    await controller.load();
    await tester.pumpWidget(PaisaPilotApp(key: UniqueKey(), controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.of(language).transactions));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Finder chip(String label) => find.widgetWithText(FilterChip, label);
  Future<void> choose(WidgetTester tester, String label, String option) async {
    await tap(tester, chip(label));
    await tap(tester, find.widgetWithText(RadioListTile<int>, option));
  }

  List<ResolvedEntry> shown(WidgetTester tester) =>
      tester.widgetList<EntryRow>(find.byType(EntryRow)).map((row) => row.item).toList();
  int sum(WidgetTester tester) => shown(tester).fold(0, (sum, r) => sum + r.contributionPaise);

  testWidgets('date, category, app, status and search all work together', (tester) async {
    await start(tester);
    expect(shown(tester), hasLength(7));
    expect(find.text(s.resetFilters), findsNothing);

    await choose(tester, s.whenPaid, 'December 2026');
    expect(shown(tester), hasLength(6));
    expect(sum(tester), controller.ledger.summary(Period.month(now)).netPaise);
    expect(find.text('6 payments'), findsOneWidget);
    expect(find.textContaining('950'), findsNothing, reason: 'a sum would mislead');

    await choose(tester, s.category, 'Food');
    expect((shown(tester).length, sum(tester)), (2, 50000));
    await choose(tester, s.paidViaLabel, 'Google Pay');
    expect((shown(tester).length, sum(tester)), (1, 8800));
    expect(find.text('1 payment'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'books');
    await tester.pumpAndSettle();
    expect(find.text(s.noMatches), findsOneWidget);
    await tap(tester, find.text(s.clearSearch));
    expect(shown(tester), hasLength(7));
    expect(chip(s.category), findsOneWidget);
    expect(find.text(s.resetFilters), findsNothing);
  });

  testWidgets('All takes a range of dates away again', (tester) async {
    await start(tester);
    await choose(tester, s.whenPaid, 'December 2026');
    expect(shown(tester), hasLength(6));
    await tap(tester, chip('December 2026'));
    final chosen = tester.widget<RadioGroup<int>>(find.byType(RadioGroup<int>)).groupValue;
    expect(chosen, 1, reason: 'the list shows what is chosen');
    await tap(tester, find.widgetWithText(RadioListTile<int>, s.all));
    expect(shown(tester), hasLength(7));
    expect(chip(s.whenPaid), findsOneWidget);
  });

  testWidgets('Reset clears the filters above the list', (tester) async {
    await start(tester);
    await tap(tester, find.widgetWithText(ChoiceChip, s.refunds));
    expect((shown(tester).length, sum(tester)), (1, -5000));
    expect(find.text('1 payment'), findsOneWidget);
    await choose(tester, s.category, 'Shopping');
    expect(shown(tester), hasLength(1));
    await tap(tester, find.text(s.resetFilters));
    expect(shown(tester), hasLength(7));
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, s.all)).selected, isTrue);
  });

  testWidgets('a refund is listed under the app that paid, and not known stays apart', (
    tester,
  ) async {
    await start(tester);
    await choose(tester, s.paidViaLabel, s.notKnown);
    expect(shown(tester).map((r) => r.entry.merchant), ['Gulmohar Books']);
    await choose(tester, s.notKnown, 'PhonePe');
    expect(shown(tester).map((r) => r.state), contains(EntryState.refunded));
    // Only what is in the ledger can be picked.
    await tap(tester, chip('PhonePe'));
    expect(find.text('Paytm'), findsNothing);
    expect(find.widgetWithText(RadioListTile<int>, s.all), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(chip('PhonePe'), findsOneWidget, reason: 'closing the list changes nothing');
  });

  testWidgets('any dates can be chosen', (tester) async {
    await start(tester);
    await tap(tester, chip(s.whenPaid));
    await tap(tester, find.widgetWithText(RadioListTile<int>, s.chooseDates));
    expect(find.byType(DateRangePickerDialog), findsOneWidget);
    await tester.tap(find.text('10').hitTestable().last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('11').hitTestable().last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save').hitTestable());
    await tester.pumpAndSettle();
    expect(shown(tester).map((r) => r.entry.merchant), ['Reed Mart', 'Gulmohar Books']);
    expect(sum(tester), 50000);
    expect(chip('10 Dec – 11 Dec'), findsOneWidget);
  });

  testWidgets('a screen reader hears what each filter is and has', (tester) async {
    await start(tester);
    expect(find.bySemanticsLabel('Category: All'), findsOneWidget);
    await choose(tester, s.category, 'Food');
    expect(find.bySemanticsLabel('Category: Food'), findsOneWidget);
  });

  testWidgets('an empty ledger has nothing to filter', (tester) async {
    await start(tester, entries: []);
    expect(find.byType(FilterChip), findsNothing);
    expect(find.text(s.emptyTitle), findsOneWidget);
  });

  for (final language in AppLanguage.values) {
    testWidgets('fits a small phone with large text in ${language.name}', (tester) async {
      final own = Strings.of(language);
      await start(
        tester,
        language: language,
        size: const Size(320, 640),
        text: 2,
        entries: [
          ...spending,
          paid(
            '12-12',
            'Neem Cafe',
            5,
            via: PaymentPlatform.otherUpi,
            app: 'A payment app with a very long name',
          ),
        ],
      );
      await tap(tester, chip(own.paidViaLabel));
      expect(tester.takeException(), isNull);
      await tap(tester, find.textContaining('A payment app').last);
      expect(sum(tester), 500);
      expect(find.textContaining(formatPaise(500)), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}
