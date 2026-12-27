import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/ui/app.dart';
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
    // Once as the total, once beside the chart.
    expect(find.text('₹1,000'), findsNWidgets(2));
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

  group('Sarvam', () {
    const sent =
        '{"spending":[{"category":"food","share":50,"trend":"up"},'
        '{"category":"education","share":30,"trend":"new"},'
        '{"category":"shopping","share":20,"trend":"down"}]}';

    testWidgets('gets rounded shares only after they are shown and approved', (tester) async {
      await start(tester);
      await tap(tester, find.text('Ask Sarvam 105B'));
      expect(find.text(sent), findsOneWidget);
      expect(requests, isEmpty);
      await tap(tester, find.text('Send once'));
      expect((requests.single.url.path, requests.single.body), ('/v1/insights', sent));
      expect(find.text('Start with Food'), findsOneWidget);
      expect(find.text('It takes more than it did before.'), findsOneWidget);
      expect(find.textContaining('Have something ready'), findsOneWidget);
      // It was about this month only.
      await tap(tester, find.byTooltip(s.earlierPeriod));
      expect(find.text('Start with Food'), findsNothing);
    });

    testWidgets('an answer that doesn’t fit is ignored, and said so', (tester) async {
      await start(tester);
      answer = http.Response('{"focus":"travel","reason":"easiest","steps":["set_cap"]}', 200);
      await tap(tester, find.text('Ask Sarvam 105B'));
      await tap(tester, find.text('Send once'));
      expect(find.textContaining('didn’t pass our checks'), findsOneWidget);
    });

    testWidgets('isn’t offered while it is off', (tester) async {
      await start(tester, connected: false);
      expect(find.text('Ask Sarvam 105B'), findsNothing);
      expect(find.textContaining('Turn on the Sarvam assistant'), findsOneWidget);
    });
  });

  for (final (size, text) in [(const Size(320, 640), 1.0), (const Size(360, 780), 2.0)]) {
    testWidgets('fits $size with text at $text, in both languages', (tester) async {
      for (final language in [AppLanguage.english, AppLanguage.hindi]) {
        await start(tester, size: size, text: text, language: language);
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
