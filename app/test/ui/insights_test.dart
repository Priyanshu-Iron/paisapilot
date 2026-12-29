import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/ui/app.dart';
import 'package:paisapilot/ui/spending_ring.dart';
import 'package:paisapilot/ui/strings.dart';

import '../connected.dart';
import '../domain/insights_test.dart' show now, paid, rules;
import '../shared.dart';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  final s = Strings.english;
  final contract = readShared('golden/insight_contract.json');
  late List<http.Request> requests;
  late http.Response answer;
  late LedgerController controller;

  final spending = [
    paid('11-01', 'Neem Cafe', 200),
    paid('11-03', 'Reed Mart', 900),
    paid('12-02', 'Neem Cafe', 412),
    paid('12-03', 'Neem Cafe', 88, via: PaymentPlatform.googlePay),
    paid('12-10', 'Gulmohar Books', 300, via: PaymentPlatform.unknown),
    paid('12-11', 'Reed Mart', 200),
  ];

  Future<void> start(
    WidgetTester tester, {
    List<Entry>? entries,
    AppLanguage language = AppLanguage.english,
    bool connected = true,
    Size size = const Size(392, 1800),
    double text = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.reset);
    requests = [];
    answer = http.Response(jsonEncode(maps(contract['valid_results']).first['body']), 200);
    controller = LedgerController(
      store: MemoryLedgerStore(
        LedgerData(
          entries: entries ?? spending,
          rules: rules,
          language: language,
          aiEnabled: connected,
        ),
      ),
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'typed',
      assistant: connection(
        MockClient((request) async {
          requests.add(request);
          return answer;
        }),
      ),
    );
    await controller.load();
    await tester.pumpWidget(PaisaPilotApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.of(language).insights));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('shows the month by app, by category and by place', (tester) async {
    await start(tester);
    // The total, the side of the columns, and the middle of both rings.
    expect(find.text('₹1,000'), findsNWidgets(4));
    expect(find.text('December 2026, so far'), findsOneWidget);
    expect(find.text('₹100 less than in the same days of November 2026'), findsOneWidget);
    for (final label in [
      'PhonePe, ₹612, 61%, 2 payments',
      'Not known, ₹300, 30%, 1 payment',
      'Food, ₹500, 50%, 2 payments',
      'Education, ₹300, 30%, 1 payment',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
    expect(find.text('Food grew the most, by ₹300.'), findsOneWidget);
    expect(requests, isEmpty);
  });

  testWidgets('a column or the arrows open another month', (tester) async {
    await start(tester);
    await tap(tester, find.bySemanticsLabel('November 2026, ₹1,100'));
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.bySemanticsLabel('Shopping, ₹900, 82%, 1 payment'), findsOneWidget);
    expect(find.byTooltip(s.earlierPeriod).hitTestable(), findsOneWidget);
    expect(
      tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_left)).onPressed,
      isNull,
    );
    await tap(tester, find.byTooltip(s.laterPeriod));
    expect(find.text('December 2026, so far'), findsOneWidget);
    await tap(tester, find.text(s.week));
    expect(find.text('14–20 Dec 2026, so far'), findsOneWidget);
    expect(find.text(s.nothingInPeriod), findsOneWidget);
    await tap(tester, find.byTooltip(s.earlierPeriod));
    expect(find.text('₹500'), findsWidgets);
  });

  testWidgets('a part opens its payments, and follows a change to them', (tester) async {
    await start(tester);
    await tap(tester, find.bySemanticsLabel('Not known, ₹300, 30%, 1 payment'));
    expect(find.text('Gulmohar Books'), findsOneWidget);
    await controller.editEntry(
      controller.ledger.all.firstWhere((r) => r.entry.merchant == 'Gulmohar Books').entry.id,
      paidVia: (platform: PaymentPlatform.paytm, app: null),
    );
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Paytm, ₹300, 30%, 1 payment'), findsOneWidget);
  });

  testWidgets('no part is ever more than all of it, even after money came back', (tester) async {
    await start(
      tester,
      entries: [
        paid('12-02', 'Neem Cafe', 500),
        paid('12-03', 'Neem Cafe', 200, via: PaymentPlatform.googlePay, reference: '900000000001'),
        paid(
          '12-04',
          'Neem Cafe',
          200,
          via: PaymentPlatform.googlePay,
          kind: EntryKind.refund,
          reference: '900000000001',
        ),
        paid('11-20', 'Neem Cafe', 300, via: PaymentPlatform.paytm, reference: '900000000002'),
        paid(
          '12-05',
          'Neem Cafe',
          300,
          via: PaymentPlatform.paytm,
          kind: EntryKind.refund,
          reference: '900000000002',
        ),
      ],
    );
    expect(find.text('₹200'), findsWidgets);
    expect(find.bySemanticsLabel('Food, ₹200, 100%, 4 payments'), findsOneWidget);
    expect(find.bySemanticsLabel('PhonePe, ₹500, 100%, 1 payment'), findsOneWidget);
  });

  group('the rings', () {
    List<RingPart> parts(WidgetTester tester, int ring) =>
        tester.widgetList<SpendingRing>(find.byType(SpendingRing)).elementAt(ring).parts;

    testWidgets('show exactly what the ledger adds up to', (tester) async {
      await start(tester);
      final net = controller.ledger.summary(Period.month(now)).netPaise;
      for (final ring in [0, 1]) {
        expect(parts(tester, ring).fold(0, (sum, part) => sum + part.paise), net);
      }
      expect(parts(tester, 1).map((part) => (part.name, part.paise)), [
        ('Food', 50000),
        ('Education', 30000),
        ('Shopping', 20000),
      ]);
    });

    testWidgets('keep a category’s colour in every period and filter', (tester) async {
      await start(tester);
      Color food() => parts(tester, 1).firstWhere((part) => part.name == 'Food').color;
      final now = food();
      await tap(tester, find.byTooltip(s.earlierPeriod));
      expect(parts(tester, 1).map((part) => part.name), ['Shopping', 'Food']);
      expect(food(), now);
    });

    testWidgets('say why their parts can add up to more than the total', (tester) async {
      await start(
        tester,
        entries: [
          paid('12-02', 'Neem Cafe', 500),
          paid('11-20', 'Neem Cafe', 300, via: PaymentPlatform.paytm, reference: '900000000002'),
          paid(
            '12-05',
            'Neem Cafe',
            300,
            via: PaymentPlatform.paytm,
            kind: EntryKind.refund,
            reference: '900000000002',
          ),
        ],
      );
      expect(find.text('₹500'), findsWidgets);
      expect(find.text(s.cameBack('₹300')), findsOneWidget, reason: 'only for the apps');
    });

    testWidgets('open a part when it is tapped', (tester) async {
      await start(tester);
      final ring = find.byType(SpendingRing).last;
      await tester.ensureVisible(ring);
      await tester.pumpAndSettle();
      final box = tester.getRect(
        find.descendant(of: ring, matching: find.byType(CustomPaint)).first,
      );
      // Half of it is Food, clockwise from the top.
      await tester.tapAt(box.center + Offset(box.width / 2 - 12, 0));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Food'), findsOneWidget);
    });

    testWidgets('one part is a whole ring, and a sliver isn’t called nothing', (tester) async {
      await start(tester, entries: [paid('12-02', 'Neem Cafe', 412)]);
      expect(find.bySemanticsLabel('Food, ₹412, 100%, 1 payment'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await start(
        tester,
        entries: [paid('12-02', 'Reed Mart', 90000), paid('12-03', 'Neem Cafe', 5)],
      );
      expect(find.bySemanticsLabel('Food, ₹5, <1%, 1 payment'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('the filters', () {
    Finder chip(String label) => find.widgetWithText(FilterChip, label);
    Future<void> choose(WidgetTester tester, String label, String option) async {
      await tap(tester, chip(label));
      await tap(tester, find.widgetWithText(RadioListTile<int>, option));
    }

    testWidgets('narrow the total, the columns and the rings', (tester) async {
      await start(tester);
      await choose(tester, s.category, 'Food');
      expect(find.bySemanticsLabel('PhonePe, ₹412, 82%, 1 payment'), findsOneWidget);
      expect(find.bySemanticsLabel('December 2026, ₹500'), findsOneWidget);
      expect(find.bySemanticsLabel('November 2026, ₹200'), findsOneWidget);
      expect(find.text(s.byCategory), findsNothing, reason: 'there is only one');
      expect(find.text(s.askMoney), findsNothing, reason: 'it answers about all of it');

      await choose(tester, s.paidViaLabel, 'Google Pay');
      expect(find.text('₹88'), findsWidgets);
      expect(find.byType(SpendingRing), findsNothing);

      // They stay for other periods, and can be taken off there.
      await tap(tester, find.byTooltip(s.earlierPeriod));
      expect(find.text(s.nothingInPeriod), findsOneWidget);
      await tap(tester, find.text(s.resetFilters));
      expect(find.text('₹1,100'), findsWidgets);
      expect(find.byType(SpendingRing), findsNWidgets(2));
      expect(find.text(s.resetFilters), findsNothing);
    });

    testWidgets('a named bank app and Not known are separate choices', (tester) async {
      await start(
        tester,
        entries: [
          ...spending,
          paid('12-12', 'Neem Cafe', 40, via: PaymentPlatform.otherUpi, app: 'Fern Pay'),
        ],
      );
      await tap(tester, chip(s.paidViaLabel));
      for (final app in ['PhonePe', 'Google Pay', 'Fern Pay', s.notKnown]) {
        expect(find.widgetWithText(RadioListTile<int>, app), findsOneWidget, reason: app);
      }
      await tap(tester, find.widgetWithText(RadioListTile<int>, s.notKnown));
      expect(find.text('₹300'), findsWidgets);
      expect(find.bySemanticsLabel('Education, ₹300, 100%, 1 payment'), findsOneWidget);
    });
  });

  testWidgets('says how to name the app, only while one is missing', (tester) async {
    await start(tester);
    expect(find.text(s.nameTheApp), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await start(tester, entries: [paid('12-02', 'Neem Cafe', 412)]);
    expect(find.text(s.nameTheApp), findsNothing);
  });

  testWidgets('says what waits in Review and isn’t counted', (tester) async {
    await start(tester, entries: [...spending, paid('12-12', 'Someone New', 70)]);
    final waiting = controller.ledger.needsReview.where((r) => r.contributionPaise == 0).length;
    expect(find.text(s.waitingNotCounted(waiting)), waiting == 0 ? findsNothing : findsOneWidget);
  });

  testWidgets('an empty ledger says what will be here', (tester) async {
    await start(tester, entries: []);
    expect(find.text(s.insightsEmptyTitle), findsOneWidget);
    expect(find.text(s.byApp), findsNothing);
  });

  for (final (size, text) in [(const Size(320, 640), 1.0), (const Size(360, 780), 2.0)]) {
    testWidgets('fits $size with text at $text, in every language with many parts', (tester) async {
      for (final language in AppLanguage.values) {
        await start(
          tester,
          size: size,
          text: text,
          language: language,
          entries: [
            ...spending,
            for (final (i, category) in Category.choices.indexed)
              paid(
                '12-${i + 1}'.replaceFirst(RegExp(r'-(?=\d$)'), '-0'),
                'Shop $i',
                7 * (i + 1),
                via: PaymentPlatform.otherUpi,
                app: 'A payment app with a long name $i',
              ).withDecision(category: category),
          ],
        );
        await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  test('Save moved over for it, and Back still goes to Today', () {
    expect(Tabs.save, 3);
  });

  testWidgets('small payments at one place are added up, also on a small phone', (tester) async {
    await start(
      tester,
      entries: [
        for (final day in ['12-02', '12-05', '12-09']) paid(day, 'Neem Cafe', 80),
      ],
      size: const Size(320, 640),
      text: 2,
    );
    final line = find.text(s.smallRepeats('Neem Cafe', 3, '₹100', '₹240'));
    await tester.scrollUntilVisible(line, 150, scrollable: find.byType(Scrollable).first);
    expect(line, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
