import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/demo/demo.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/goal.dart';
import 'package:paisapilot/domain/savings.dart';
import 'package:paisapilot/ui/app.dart';

import '../domain/ledger_test.dart' show entry;
import '../connected.dart';
import '../sample_week.dart';
import '../shared.dart';

const question = '{"situation":"cafe_visits","obstacle":"habit","priority":"keep_enjoying"}';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  final now = DateTime.parse(canonicalWeek['now'] as String);
  late List<http.Request> requests;
  late Future<http.Response> Function() reply;
  late LedgerController controller;

  final answer = jsonEncode(maps(strategyContract['valid_results']).first['body']);

  /// Opens the app on Save with [data], or on the sample week if there is none.
  Future<void> start(
    WidgetTester tester, {
    LedgerData? data,
    bool connected = true,
    Size size = const Size(392, 904),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    requests = [];
    reply = () async => http.Response(answer, 200);
    final client = MockClient((r) {
      requests.add(r);
      return reply();
    });
    final assistant = connected ? connection(client) : null;
    final demo = Demo.fromJson(canonicalWeek);
    controller = data == null
        ? demo.controller(assistant: assistant)
        : LedgerController(
            store: MemoryLedgerStore(data),
            hints: hints,
            strategies: strategies,
            clock: () => now,
            newId: () => 'typed',
            assistant: assistant,
          );
    await controller.load();
    await tester.pumpWidget(PaisaPilotApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    if (target.hitTestable().evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        200,
        scrollable: find.byType(Scrollable).last,
        maxScrolls: 30,
      );
      await tester.ensureVisible(target.last);
      await tester.pumpAndSettle();
    }
    await tester.tap(target.hitTestable().last);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) => tap(tester, find.text(text));

  Finder onPage(Object text) => find.textContaining(text as Pattern, skipOffstage: false);

  /// Scrolls down until [text] is built, since long lists only build what is near the screen.
  Future<void> expectBelow(WidgetTester tester, String text) async {
    await tester.scrollUntilVisible(
      find.textContaining(text),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.textContaining(text), findsOneWidget);
  }

  final phone = LedgerData(
    entries: [entry('phone', merchant: 'Kiran Electronics', paise: 4500000)],
  );
  final oneCafe = LedgerData(entries: [entry('cafe', paise: 25000)]);

  group('evidence', () {
    testWidgets('one café visit gives no cap and no amount, only what is missing', (tester) async {
      await start(tester, data: oneCafe);
      expect(find.text('Not enough history yet'), findsOneWidget);
      expect(onPage('3 separate days'), findsOneWidget);
      expect(onPage('Neem Café: 1 day so far'), findsOneWidget);
      expect(find.textContaining('₹'), findsNothing);
      expect(find.text('Set this plan'), findsNothing);
      await tapText(tester, 'Today');
      expect(find.textContaining('potential savings'), findsNothing);
    });

    testWidgets('a single expensive purchase never becomes four visits', (tester) async {
      await start(tester, data: phone);
      expect(find.text('Not enough history yet'), findsOneWidget);
      expect(onPage('1 one-off purchase was left out'), findsOneWidget);
      expect(find.textContaining('₹'), findsNothing);
      expect(find.textContaining('visits to'), findsNothing);
    });

    testWidgets('a what-if starts empty and is labelled as the person’s own numbers', (
      tester,
    ) async {
      await start(tester, data: oneCafe);
      await tapText(tester, 'Try your own numbers');
      for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
        expect(field.controller!.text, isEmpty);
      }
      await tapText(tester, 'See the estimate');
      expect(find.text('Enter a whole number from 1 to 60'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(0), 'Evening snacks');
      await tester.enterText(find.byType(TextFormField).at(1), '80.50');
      await tester.enterText(find.byType(TextFormField).at(2), '60');
      await tester.enterText(find.byType(TextFormField).at(3), '6');
      await tapText(tester, 'See the estimate');
      expect(find.text('What if, in December 2026'), findsOneWidget);
      expect(find.text('₹123'), findsOneWidget);
      expect(onPage('numbers you entered, not your history'), findsOneWidget);
      await tapText(tester, 'Set this plan');
      expect(controller.data.plan!.basis, PlanBasis.entered);
      expect(controller.data.plan!.projectedPaise, 12300);
      expect(requests, isEmpty);
    });

    testWidgets('a plan guessed by an older version shows no amount until it is confirmed', (
      tester,
    ) async {
      final old = SavingsPlan.fromJson(const {
        'merchant': 'Kiran Electronics',
        'cost_paise': 4500000,
        'cap_paise': 3600000,
        'visits': 4,
        'month': '2026-12',
        'observed_visits': 1,
      });
      await start(tester, data: phone.copyWith(plan: () => old));
      expect(find.text('Check this plan'), findsOneWidget);
      expect(find.textContaining('₹36,000 '), findsNothing);
      expect(find.text('₹36,000'), findsOneWidget, reason: 'only the cap they saw before');
      expect(onPage('guessed'), findsOneWidget);
      expect(find.text('Update plan'), findsNothing);
      await tap(tester, find.byTooltip('Raise current cost'));
      expect(find.text('Check this plan'), findsOneWidget, reason: 'visits are still a guess');
      await tapText(tester, 'End this plan');
      expect(controller.data.plan, isNull);
      expect(find.text('Not enough history yet'), findsOneWidget);
    });

    testWidgets('confirming the visits on an old plan brings its estimate back', (tester) async {
      final old = SavingsPlan.fromJson(const {
        'merchant': 'Neem Café',
        'cost_paise': 25000,
        'cap_paise': 20000,
        'visits': 4,
        'month': '2026-12',
        'observed_visits': 1,
      });
      await start(tester, data: oneCafe.copyWith(plan: () => old));
      await tap(tester, find.byTooltip('More planned visits'));
      expect(find.text('What if, in December 2026'), findsOneWidget);
      expect(find.text('₹50'), findsOneWidget, reason: 'one visit, counted from nothing');
      await tapText(tester, 'Update plan');
      expect(controller.data.plan!.basis, PlanBasis.entered);
    });

    testWidgets('a plan for a past month is over and makes no more promises', (tester) async {
      final past = SavingsPlan(
        merchant: 'Neem Café',
        costPaise: 25000,
        capPaise: 20000,
        visits: 4,
        month: Period.month(DateTime.parse('2026-10-05T00:00:00+05:30')),
      );
      await start(tester, data: oneCafe.copyWith(plan: () => past));
      expect(onPage('Your October 2026 plan for Neem Café has ended'), findsOneWidget);
      expect(find.textContaining('avings in October'), findsNothing);
      expect(find.text('Not enough history yet'), findsOneWidget);
      await tapText(tester, 'Clear it');
      expect(controller.data.plan, isNull);
    });

    group('a plan in its own month', () {
      LedgerData visited(List<int> paise, {Period? month}) => LedgerData(
        entries: [
          for (final (i, p) in paise.indexed)
            entry('v$i', paise: p, at: '2026-11-1${i}T10:00:00+05:30'),
        ],
        plan: SavingsPlan(
          merchant: 'Neem Café',
          costPaise: 25000,
          capPaise: 20000,
          visits: 4,
          month: month ?? Period.month(now),
          observedVisits: 4,
          basis: PlanBasis.recorded,
        ),
      );

      for (final (name, paise, said) in [
        (
          'less than before is still said when it is over the cap',
          [21000, 22000],
          'The average was ₹215 a visit. That’s ₹35 less than the ₹250 you started from, though '
              '₹15 over your ₹200 cap.',
        ),
        (
          'within the cap',
          [19000, 19000],
          'The average was ₹190 a visit. That’s ₹60 less than the ₹250 you started from, and '
              'within your ₹200 cap.',
        ),
        (
          'more than before',
          [27000, 27000],
          'The average was ₹270 a visit. That’s ₹20 more than the ₹250 you started from, and '
              '₹70 over your ₹200 cap.',
        ),
        (
          'no change',
          [25000, 25000],
          'The average was ₹250 a visit. That’s the same as the ₹250 you started from, and ₹50 '
              'over your ₹200 cap.',
        ),
      ]) {
        testWidgets(name, (tester) async {
          await start(tester, data: visited(paise));
          expect(find.text('Neem Café in November 2026 so far'), findsOneWidget);
          expect(find.text('2 visits recorded, 4 planned.'), findsOneWidget);
          expect(find.text(said), findsOneWidget);
          expect(onPage('It can’t show why they changed'), findsOneWidget);
        });
      }

      testWidgets('no visits yet gives no average', (tester) async {
        await start(tester, data: visited(const []));
        expect(find.text('No visits recorded.'), findsOneWidget);
        expect(onPage('The average was'), findsNothing);
      });

      testWidgets('nothing is compared before it starts', (tester) async {
        await start(tester, data: visited([21000], month: Period.month(now).next));
        expect(onPage('recorded visits. It can’t show'), findsNothing);
        expect(onPage('The average was'), findsNothing);
      });

      testWidgets('once it has ended it still doesn’t claim a saving', (tester) async {
        final data = visited(const [], month: Period.month(now).previous);
        await start(
          tester,
          data: data.copyWith(
            entries: [entry('oct', paise: 21500, at: '2026-10-10T10:00:00+05:30')],
          ),
        );
        expect(onPage('We don’t measure what it saved'), findsOneWidget);
        expect(find.text('Neem Café in October 2026'), findsOneWidget);
        expect(onPage('₹35 less than the ₹250 you started from'), findsOneWidget);
      });
    });

    testWidgets('an estimate covers only what is left of a goal, and none once it is reached', (
      tester,
    ) async {
      await start(tester);
      await controller.setGoal(const SavingsGoal(name: 'Goa trip', targetPaise: 1200000));
      await controller.putAside(900000);
      await tester.pumpAndSettle();
      expect(find.text('₹9,000 of ₹12,000 put aside'), findsOneWidget);
      expect(onPage('₹200 a month would cover the remaining ₹3,000 in 15 months'), findsOneWidget);
      await controller.putAside(300000);
      await tester.pumpAndSettle();
      expect(find.text('Target reached: ₹12,000 of ₹12,000 put aside'), findsOneWidget);
      expect(onPage('a month would'), findsNothing);
    });

    testWidgets('a goal is compared, never marked as progress', (tester) async {
      await start(tester);
      await controller.setGoal(const SavingsGoal(name: 'Goa trip', targetPaise: 1200000));
      await tester.pumpAndSettle();
      expect(onPage('₹200 a month would reach ₹12,000 in 60 months'), findsOneWidget);
      expect(onPage('only if you put it aside'), findsOneWidget);
    });

    testWidgets('an automatic price exclusion is visible and can be overridden', (tester) async {
      final visits = [
        for (final day in [16, 17, 18, 20])
          entry('v$day', at: '2026-11-${day}T10:00:00+05:30', paise: day == 20 ? 30001 : 10000),
      ];
      await start(tester, data: LedgerData(entries: visits));
      SavingsOutlook current() => savingsOutlook(controller.ledger, now: now);
      expect(current().outlierIds, {'v20'});
      expect(current().ideas.single.projectedPaise, 6000);
      await tapText(tester, 'Transactions');
      await tap(tester, find.text('Neem Café').first);
      expect(find.textContaining('Automatically left out'), findsOneWidget);
      expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isTrue);
      await tapText(tester, 'One-off purchase');
      expect(controller.ledger['v20']!.entry.userOneOff, isFalse);
      expect(find.textContaining('Automatically left out'), findsNothing);
      expect(current().oneOffs, 0);
      final plan = current().ideas.single;
      expect((plan.costPaise, plan.capPaise, plan.projectedPaise), (15000, 12000, 12000));
      expect(controller.ledger.summary(Period.month(now)).netPaise, 60001);
      await tapText(tester, 'Undo');
      expect(current().outlierIds, {'v20'});
    });

    testWidgets('marking a visit as a one-off takes the idea away, and undo brings it back', (
      tester,
    ) async {
      final visits = [
        for (final day in [10, 15, 20]) entry('v$day', at: '2026-11-${day}T10:00:00+05:30'),
      ];
      await start(tester, data: LedgerData(entries: visits));
      expect(find.text('Potential savings in December 2026'), findsOneWidget);
      await tapText(tester, 'Transactions');
      await tap(tester, find.text('Neem Café').first);
      await tapText(tester, 'One-off purchase');
      expect(controller.ledger.all.where((r) => r.oneOff), hasLength(1));
      expect(controller.ledger.summary(Period.month(now)).netPaise, 30000);
      await tapText(tester, 'Undo');
      expect(controller.ledger.all.where((r) => r.oneOff), isEmpty);
    });
  });

  group('strategies', () {
    Future<void> choose(WidgetTester tester) async {
      await tapText(tester, 'Ways to spend less');
      await tapText(tester, 'Café visits');
      await tapText(tester, 'It’s a habit');
      await tapText(tester, 'Keep enjoying it');
    }

    testWidgets('nothing is picked in advance, whatever the ledger says', (tester) async {
      await start(tester);
      await controller.setAiEnabled(true);
      await tapText(tester, 'Ways to spend less');
      final chips = tester.widgetList<ChoiceChip>(find.byType(ChoiceChip, skipOffstage: false));
      expect(chips, isNotEmpty);
      expect(chips.where((c) => c.selected), isEmpty);
      expect(find.text('Ask Sarvam 105B', skipOffstage: false), findsNothing);
      expect(find.textContaining('Neem', skipOffstage: false).hitTestable(), findsNothing);
    });

    testWidgets('without a gateway the built-in guide still gives a plan', (tester) async {
      await start(tester, connected: false);
      await choose(tester);
      expect(find.text('Built-in guide', skipOffstage: false), findsOneWidget);
      expect(onPage('Pick fixed days for it'), findsOneWidget);
      expect(find.text('Ask Sarvam 105B', skipOffstage: false), findsNothing);
      await expectBelow(tester, 'isn’t connected in this version');
    });

    testWidgets('while the assistant is off nothing can be sent', (tester) async {
      await start(tester);
      await choose(tester);
      expect(onPage('Pick fixed days for it'), findsOneWidget);
      expect(find.text('Ask Sarvam 105B', skipOffstage: false), findsNothing);
      await expectBelow(tester, 'Turn on the Sarvam assistant in Settings');
      expect(requests, isEmpty);
    });

    testWidgets('the exact message is shown first, and declining sends nothing', (tester) async {
      await start(tester);
      await controller.setAiEnabled(true);
      await choose(tester);
      expect(requests, isEmpty);
      await tapText(tester, 'Ask Sarvam 105B');
      expect(find.text(question), findsOneWidget);
      await tapText(tester, 'Don’t send');
      expect(requests, isEmpty);
    });

    testWidgets('one approval sends exactly that message once', (tester) async {
      await start(tester);
      await controller.setAiEnabled(true);
      final before = jsonEncode(controller.data.toJson());
      await choose(tester);
      await tapText(tester, 'Ask Sarvam 105B');
      await tapText(tester, 'Send once');
      expect(requests.single.url.path, '/v1/strategy');
      expect(requests.single.body, question);
      expect(find.text('Sarvam’s plan', skipOffstage: false), findsOneWidget);
      expect(onPage('Share it'), findsOneWidget);
      expect(jsonEncode(controller.data.toJson()), before, reason: 'an answer changes nothing');
    });

    testWidgets('a failure keeps the guide on screen', (tester) async {
      await start(tester);
      await controller.setAiEnabled(true);
      reply = () async => throw http.ClientException('offline');
      await choose(tester);
      await tapText(tester, 'Ask Sarvam 105B');
      await tapText(tester, 'Send once');
      expect(onPage('You appear to be offline'), findsOneWidget);
      expect(onPage('Pick fixed days for it'), findsOneWidget);
      expect(requests, hasLength(1));
    });

    testWidgets('changing a choice drops an answer that is still on its way', (tester) async {
      await start(tester);
      await controller.setAiEnabled(true);
      final late = Completer<http.Response>();
      reply = () => late.future;
      await choose(tester);
      await tap(tester, find.text('Ask Sarvam 105B'));
      await tester.tap(find.text('Send once'));
      // The spinner never settles, so step past the closing sheet instead.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(requests, hasLength(1));
      await tester.scrollUntilVisible(
        find.text('Food delivery'),
        -200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Food delivery'));
      late.complete(http.Response(answer, 200));
      await tester.pumpAndSettle();
      expect(find.text('Sarvam’s plan', skipOffstage: false), findsNothing);
    });

    testWidgets('turning the assistant off and on while previewing blocks the send', (
      tester,
    ) async {
      await start(tester);
      await controller.setAiEnabled(true);
      await choose(tester);
      await tapText(tester, 'Ask Sarvam 105B');
      await controller.setAiEnabled(false);
      await controller.setAiEnabled(true);
      await tester.pumpAndSettle();
      await tapText(tester, 'Send once');
      expect(requests, isEmpty);
    });
  });

  for (final (name, size, scale) in [
    ('a small phone at double text size', const Size(320, 640), 2.0),
    ('a tablet', const Size(900, 1200), 1.0),
  ]) {
    testWidgets('the new screens fit $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester, data: oneCafe, size: size);
      await controller.setAiEnabled(true);
      await tapText(tester, 'Try your own numbers');
      await tapText(tester, 'Cancel');
      await tapText(tester, 'Ways to spend less');
      await tapText(tester, 'Café visits');
      await tapText(tester, 'It’s a habit');
      await tapText(tester, 'Keep enjoying it');
      await tapText(tester, 'Ask Sarvam 105B');
      await tapText(tester, 'Send once');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the strategy screen meets tap target, label and contrast guidelines', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await start(tester, data: oneCafe);
    await tapText(tester, 'Ways to spend less');
    await tapText(tester, 'Café visits');
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });
}
