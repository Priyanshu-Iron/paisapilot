import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/goal.dart';
import 'package:paisapilot/domain/money.dart';
import 'package:paisapilot/domain/savings.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/domain/week_plan.dart';
import 'package:paisapilot/ui/app.dart';
import 'package:paisapilot/ui/payments_screen.dart';
import 'package:paisapilot/ui/save_screen.dart';

import '../connected.dart';
import '../domain/opportunities_test.dart' show expected, matched, month, pay, weekly;
import '../domain/week_plan_test.dart' show later, planFor;
import '../shared.dart';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  late LedgerController c;
  late DateTime clock;
  late List<http.Request> requests;

  Future<void> start(
    WidgetTester tester,
    LedgerData data, {
    DateTime? now,
    Size size = const Size(392, 904),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    clock = now ?? month.now;
    requests = [];
    var ids = 0;
    c = LedgerController(
      store: MemoryLedgerStore(data.copyWith(setup: SetupStage.done)),
      hints: hints,
      strategies: strategies,
      clock: () => clock,
      newId: () => 'typed${ids++}',
      assistant: connection(
        MockClient((r) async {
          requests.add(r);
          return http.Response('', 500);
        }),
      ),
    );
    await c.load();
    await tester.pumpWidget(PaisaPilotApp(controller: c));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
  }

  Future<void> see(WidgetTester tester, Finder target) async {
    if (target.hitTestable().evaluate().isNotEmpty) return;
    final list = find.byType(Scrollable).hitTestable().last;
    await tester.drag(list, const Offset(0, 5000));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(target.first, 150, scrollable: list, maxScrolls: 60);
    await tester.ensureVisible(target.last);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Object target) async {
    final finder = target is Finder ? target : find.text(target as String);
    await see(tester, finder);
    await tester.tap(finder.hitTestable().first);
    await tester.pumpAndSettle();
  }

  Future<void> reads(WidgetTester tester, Pattern text) async {
    final finder = find.textContaining(text);
    await see(tester, finder);
    expect(finder, findsWidgets);
  }

  /// Everything on the screen, from top to bottom.
  Future<String> all(WidgetTester tester) async {
    final list = find.byType(Scrollable).hitTestable().last;
    final seen = <String>{};
    await tester.drag(list, const Offset(0, 5000));
    await tester.pumpAndSettle();
    for (var i = 0; i < 14; i++) {
      for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
        seen.add(text.text.toPlainText());
      }
      await tester.drag(list, const Offset(0, -350));
      await tester.pumpAndSettle();
    }
    return seen.join('\n');
  }

  testWidgets('from an idea to its review, offline, with every figure from the ledger', (
    tester,
  ) async {
    await start(tester, LedgerData(entries: matched()));
    expect(find.text('Zaika Express'), findsOneWidget);
    await reads(tester, '13 times in 4 weeks · ₹5,460 after refunds');
    await reads(tester, 'Usually 3 times a week. 9 of 13 were Friday to Sunday.');
    await reads(tester, 'One fewer a week: about ₹380–₹390 less');

    await tap(tester, 'See the 13 payments');
    expect(find.byType(PaymentsScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tap(tester, 'Try this for a week');
    expect(find.text('30 Nov – 6 Dec'), findsOneWidget);
    await reads(tester, 'Your usual is 3 times a week.');
    for (final (dates, spent) in [
      ('2–8 Nov', '₹1,230 · 3 times'),
      ('9–15 Nov', '₹1,280 · 3 times'),
      ('16–22 Nov', '₹1,670 · 4 times'),
      ('23–29 Nov', '₹1,280 · 3 times'),
    ]) {
      await reads(tester, dates);
      await reads(tester, spent);
    }
    await reads(tester, 'Nothing has been saved yet');
    await tap(tester, 'Start this week');
    expect(c.data.weekPlan!.aim, 2);
    await reads(tester, 'day 1 of 7');

    clock = DateTime.parse('2026-12-03T22:00:00+05:30');
    await c.addFound(const []);
    for (final e in later.entries.where((e) => !e.at.isAfter(clock))) {
      await c.addExpense(
        merchant: e.merchant,
        amountPaise: e.amountPaise,
        at: e.at,
        category: e.userCategory,
      );
    }
    await tester.pumpAndSettle();
    await reads(tester, 'Zaika Express · day 4 of 7');
    await reads(tester, '1 time so far, ₹410. You chose 2 this week.');
    expect(await all(tester), isNot(contains('left')), reason: 'a limit invites using it up');

    for (final e in later.entries.where((e) => e.at.isAfter(clock))) {
      await c.addExpense(
        merchant: e.merchant,
        amountPaise: e.amountPaise,
        at: e.at,
        category: e.userCategory,
      );
    }
    clock = later.now;
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await reads(tester, 'Was this a normal week, with everything recorded?');
    expect(find.textContaining('less than usual'), findsNothing);
    await tap(tester, 'Yes');
    await reads(tester, '₹360 less than usual');
    await reads(tester, 'This can’t show why it changed');
    await reads(tester, 'still wherever you keep it');
    expect(c.data.goal, isNull);
    expect(requests, isEmpty);

    await tap(tester, 'Same again');
    expect(c.data.weekPlan!.start, IstDay.of(later.now));
    expect(c.data.weekPlan!.weeks.first, IstDay.tryDate(2026, 11, 2));
    await reads(tester, 'day 1 of 7');
    await tap(tester, 'Undo');
    await reads(tester, '₹360 less than usual');
    await tap(tester, 'Done with this');
    expect(c.data.weekPlan, isNull);
  });

  testWidgets('two ideas are two, and what was left out is accounted for', (tester) async {
    await start(tester, LedgerData(entries: matched()));
    expect(await all(tester).then((t) => 'Try this for a week'.allMatches(t).length), 1);
    await reads(tester, 'Pixel Arcade');
    await reads(tester, 'One fewer a week: about ₹150 less');
    await tap(tester, 'Not suggested');
    await reads(tester, 'Bills and essentials');
    await reads(tester, '₹1,740');
    await reads(tester, 'Small habits');
    await reads(tester, 'Bought too seldom to say');
    await reads(tester, '₹5,200');
    await reads(tester, 'Transfers aren’t spending');
    await tap(tester, find.textContaining('Bought too seldom to say'));
    await reads(tester, 'Rider Gear House');
  });

  testWidgets('a refund that could change it comes first, with no amount', (tester) async {
    await start(tester, LedgerData(entries: month.entries));
    expect(find.text('Check first'), findsOneWidget);
    expect(find.textContaining('₹5,880'), findsNothing);
    expect(find.textContaining('₹380'), findsNothing);
    await tap(tester, 'Check it');
    await tap(tester, '11 Nov · Zaika Express · ₹420');
    expect(find.text('Check first'), findsNothing);
    await reads(tester, '₹5,460');
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Check first'), findsOneWidget);
  });

  testWidgets('a week can be left out, but not below three', (tester) async {
    await start(tester, LedgerData(entries: matched()));
    await tap(tester, 'Try this for a week');
    await tap(tester, '23–29 Nov');
    await reads(tester, 'about ₹380–₹410 less');
    final boxes = tester.widgetList<CheckboxListTile>(
      find.byType(CheckboxListTile, skipOffstage: false),
    );
    expect(boxes.where((b) => b.value! && b.onChanged != null), isEmpty);
    await tap(tester, find.byTooltip('Fewer times'));
    await tap(tester, 'Start this week');
    expect(c.data.weekPlan!.compared, {0, 1, 2});
    expect(c.data.weekPlan!.aim, 1);
  });

  testWidgets('a plan can be changed and stopped, and stopping can be undone', (tester) async {
    await start(tester, LedgerData(entries: matched()));
    await tap(tester, 'Try this for a week');
    await tap(tester, 'Start this week');
    await tap(tester, 'Change');
    await tap(tester, find.byTooltip('Fewer times'));
    await tap(tester, 'Save change');
    expect(c.data.weekPlan!.aim, 1);
    await tap(tester, 'Stop');
    expect(c.data.weekPlan, isNull);
    await reads(tester, 'Worth a look');
    await tap(tester, 'Undo');
    expect(c.data.weekPlan!.aim, 1);
  });

  group('a week that is over', () {
    final usual = weekly([3, 3, 3, 3], 400);
    WeekPlan plan(List<Entry> entries, [WeekAnswer? answer = WeekAnswer.normal]) =>
        planFor(entries).answered(answer);

    for (final (name, week, answer, says) in [
      ('within the usual', [400, 400, 400], WeekAnswer.normal, 'Within your usual range'),
      ('more', [600, 600, 600], WeekAnswer.normal, '₹600 more than your highest'),
      ('missing payments', [400], WeekAnswer.missing, 'something’s missing'),
      ('not normal', [400], WeekAnswer.unusual, 'wasn’t a normal week'),
      ('nothing recorded', <int>[], WeekAnswer.normal, 'Nothing at all was recorded'),
    ]) {
      testWidgets('$name says so and claims nothing', (tester) async {
        await start(
          tester,
          LedgerData(
            entries: [...usual, for (final (i, rs) in week.indexed) pay(28 + i, rs)],
            weekPlan: plan(usual, answer),
          ),
          now: later.now,
        );
        await reads(tester, says);
        expect(await all(tester), isNot(contains('less than usual')));
        await tap(tester, 'Change my answer');
        await reads(tester, 'Was this a normal week');
      });
    }

    testWidgets('something in Review comes first, one tap away', (tester) async {
      await start(
        tester,
        LedgerData(
          entries: [
            ...usual,
            pay(28, 400),
            pay(30, 400, at: 'Asha', kind: EntryKind.unknown, category: null, id: 'debit'),
          ],
          weekPlan: plan(usual),
        ),
        now: later.now,
      );
      await reads(tester, '1 payment still needs an answer');
      expect(find.textContaining('less than usual'), findsNothing);
      await tap(tester, 'Check it');
      expect(find.text('Asha'), findsOneWidget);
    });

    testWidgets('money that went next door isn’t called less', (tester) async {
      await start(
        tester,
        LedgerData(
          entries: [
            ...usual,
            pay(28, 400),
            pay(29, 900, at: 'Bowl Story'),
          ],
          weekPlan: plan(usual),
        ),
        now: later.now,
      );
      await reads(tester, 'Less at Zaika Express, but Food overall wasn’t below your usual');
      expect(find.textContaining('less than usual'), findsNothing);
    });

    testWidgets('money moved to the goal is typed in, never filled in', (tester) async {
      await start(
        tester,
        LedgerData(
          entries: [...usual, pay(28, 400)],
          weekPlan: plan(usual),
          goal: const SavingsGoal(name: 'Monsoon trip', targetPaise: 1200000),
        ),
        now: later.now,
      );
      await reads(tester, '₹800 less than usual');
      await tap(tester, 'I moved some to Monsoon trip');
      final amount = find.widgetWithText(TextFormField, 'Rupees you’ve put aside');
      expect(tester.widget<TextFormField>(amount).controller!.text, isEmpty);
      expect(c.data.goal!.asidePaise, 0);
      await tester.enterText(amount, '500');
      await tap(tester, 'Add to goal');
      expect(c.data.goal!.asidePaise, 50000);
    });
  });

  group('too little to go on', () {
    testWidgets('an empty ledger says what is needed and shows no amount', (tester) async {
      await start(tester, const LedgerData());
      await reads(tester, 'needs 3 with payments in them');
      expect(find.textContaining('₹'), findsNothing);
      expect(find.text('Try this for a week'), findsNothing);
    });

    testWidgets('three weeks with nothing repeated is a fine answer', (tester) async {
      await start(tester, LedgerData(entries: weekly([1, 1, 1, 1], 500)));
      await reads(tester, 'Nothing repeats enough');
      expect(find.text('Try this for a week'), findsNothing);
    });

    testWidgets('a lot without a category is one prompt', (tester) async {
      await start(
        tester,
        LedgerData(
          entries: [
            ...matched(),
            for (final (i, at) in ['P', 'Q', 'R', 'S'].indexed)
              pay(i * 7, 1200 - i, at: 'Shop $at', category: null),
          ],
        ),
      );
      await reads(tester, '₹4,794 at 4 places has no category');
      await tap(tester, find.textContaining('has no category'));
      expect(find.text('Shop P'), findsOneWidget);
      expect(find.text('Shop S'), findsNothing);
    });
  });

  testWidgets('a place can be left alone, and brought back', (tester) async {
    await start(tester, LedgerData(entries: matched()));
    await tap(tester, 'Leave this alone');
    expect(c.data.keepPlaces, {'Zaika Express'});
    expect(find.text('Zaika Express'), findsNothing);
    await tap(tester, 'Undo');
    expect(find.text('Zaika Express'), findsOneWidget);
    await tap(tester, 'Leave this alone');
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    await tap(tester, 'Not suggested');
    await tap(tester, find.byTooltip('Include Zaika Express again'));
    expect(c.data.keepPlaces, isEmpty);
  });

  testWidgets('Food left alone in Ask your money is left alone here', (tester) async {
    await start(tester, LedgerData(entries: matched(), leaveAlone: {Category.food}));
    expect(find.text('Zaika Express'), findsNothing);
    await reads(tester, 'Pixel Arcade');
  });

  testWidgets('travel is looked at only once it is turned on', (tester) async {
    await start(
      tester,
      LedgerData(
        entries: weekly([3, 3, 3, 3], 250, at: 'Fern Cabs', category: Category.travel),
      ),
    );
    expect(find.text('Fern Cabs'), findsNothing);
    await tap(tester, 'Not suggested');
    await tap(tester, 'Look at Travel too');
    await reads(tester, 'Fern Cabs');
    expect(c.data.alsoIn, {Category.travel});
  });

  testWidgets('an old monthly cap is explained once and cleared by the person', (tester) async {
    await start(
      tester,
      LedgerData(
        entries: matched(),
        plan: SavingsPlan(
          merchant: 'Zaika Express',
          costPaise: 45000,
          capPaise: 36000,
          visits: 7,
          month: Period.month(month.now),
          observedVisits: 7,
          basis: PlanBasis.recorded,
        ),
      ),
    );
    await reads(tester, 'Your November 2026 cap for Zaika Express');
    await reads(tester, '13 visits recorded, ₹5,460 in total');
    expect(find.textContaining('within your'), findsNothing);
    await tap(tester, 'Clear it');
    expect(c.data.plan, isNull);
    await tap(tester, 'Undo');
    expect(c.data.plan, isNotNull);
  });

  testWidgets('money can be taken back out of the goal, but not more than is there', (
    tester,
  ) async {
    await start(
      tester,
      LedgerData(
        goal: SavingsGoal(
          name: 'Monsoon trip',
          targetPaise: 1200000,
          aside: [SetAside(at: month.now, paise: 150000)],
        ),
      ),
    );
    await tap(tester, 'Monsoon trip');
    await tester.enterText(find.widgetWithText(TextFormField, 'Rupees you’ve put aside'), '2000');
    await tap(tester, 'I took some out');
    expect(find.text('That’s more than you’ve put aside. You have ₹1,500.'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Rupees you’ve put aside'), '1000');
    await tap(tester, 'I took some out');
    expect(c.data.goal!.asidePaise, 50000);
    expect(find.text('₹500 of ₹12,000 put aside'), findsOneWidget);
    await tap(tester, 'Undo');
    expect(c.data.goal!.asidePaise, 150000);
  });

  group('Undo takes back the change it names', () {
    final several = [
      for (var w = 0; w < 4; w++) ...[
        pay(w * 7 + 1, 300, at: 'P$w'),
        pay(w * 7 + 3, 300, at: 'Q$w'),
        pay(w * 7 + 5, 300, at: 'P$w'),
      ],
    ];

    testWidgets('after leaving a category alone', (tester) async {
      await start(tester, LedgerData(entries: several));
      await c.addExpense(merchant: 'Typed earlier', amountPaise: 5000, at: clock);
      await tester.pumpAndSettle();
      await tap(tester, 'Leave Food alone');
      expect(c.data.leaveAlone, {Category.food});
      await tap(tester, 'Undo');
      expect(c.data.leaveAlone, isEmpty);
      expect(c.data.entries.last.merchant, 'Typed earlier');
    });

    testWidgets('after looking at groceries too', (tester) async {
      await start(tester, LedgerData(entries: several, weekPlan: planFor(several)));
      await tap(tester, 'Stop');
      await tap(tester, 'Not suggested');
      await tap(tester, 'Look at Groceries too');
      expect(c.data.alsoIn, {Category.groceries});
      await tap(tester, 'Undo');
      expect(c.data.alsoIn, isEmpty);
      expect(c.data.weekPlan, isNull);
    });
  });

  testWidgets('a payment that stays pending can be settled from the review', (tester) async {
    final base = weekly([3, 3, 3, 3], 400);
    await start(
      tester,
      LedgerData(
        entries: [
          ...base,
          pay(28, 400),
          pay(30, 50, at: 'Bus', status: EntryStatus.pending, id: 'pending'),
        ],
        weekPlan: planFor(base).answered(WeekAnswer.normal),
      ),
      now: DateTime.parse('2026-12-20T10:00:00+05:30'),
    );
    await tap(tester, 'Check it');
    await tap(tester, 'Bus');
    await tap(tester, 'It failed');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await reads(tester, '₹800 less than usual');
  });

  group('a new day', () {
    void resume(WidgetTester tester) {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
    }

    testWidgets('a week starts on the day it is started, once its dates were seen', (tester) async {
      await start(
        tester,
        LedgerData(entries: weekly([3, 3, 3, 3], 400)),
        now: DateTime.parse('2026-11-30T23:50:00+05:30'),
      );
      await tap(tester, 'Try this for a week');
      clock = DateTime.parse('2026-12-01T08:00:00+05:30');
      await tap(tester, 'Start this week');
      expect(c.data.weekPlan, isNull);
      expect(
        find.text('It’s a new day, so the dates moved. Check them, then start.'),
        findsOneWidget,
      );
      expect(find.text('1–7 Dec'), findsOneWidget);
      await tap(tester, 'Start this week');
      expect(c.data.weekPlan!.start, IstDay.tryDate(2026, 12, 1));
    });

    testWidgets('coming back a week later leads to the review', (tester) async {
      final base = weekly([3, 3, 3, 3], 400);
      await start(tester, LedgerData(entries: base, weekPlan: planFor(base)));
      await reads(tester, 'day 1 of 7');
      clock = DateTime.parse('2026-12-07T09:00:00+05:30');
      resume(tester);
      await tester.pumpAndSettle();
      await reads(tester, 'Was this a normal week');
    });
  });

  testWidgets('a large amount can be taken out of a goal', (tester) async {
    await start(
      tester,
      LedgerData(
        goal: SavingsGoal(
          name: 'Flat',
          targetPaise: 900000000,
          aside: [SetAside(at: month.now, paise: 600000000)],
        ),
      ),
    );
    await tap(tester, 'Flat');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Rupees you’ve put aside'),
      '5000000',
    );
    await tap(tester, 'I took some out');
    expect(c.data.goal!.asidePaise, 100000000);
  });

  testWidgets('the page before a week shows the weeks the card was made from', (tester) async {
    await start(
      tester,
      LedgerData(
        entries: [
          for (var w = 0; w < 4; w++) ...[
            pay(w * 7 + 1, 300, at: 'P$w'),
            pay(w * 7 + 3, 300, at: 'Q$w'),
            pay(w * 7 + 5, 300, at: 'P$w'),
            pay(w * 7 + 2, 500, at: unknownPayee),
          ],
        ],
      ),
    );
    await tap(tester, 'Try this for a week');
    expect(find.text('₹900 · 3 times', skipOffstage: false), findsNWidgets(4));
  });

  testWidgets('never calls an estimate or a result money saved', (tester) async {
    await start(tester, LedgerData(entries: matched()));
    final screens = [await all(tester)];
    await tap(tester, 'Try this for a week');
    screens.add(await all(tester));
    await tap(tester, 'Start this week');
    screens.add(await all(tester));
    for (final screen in screens) {
      for (final word in [
        'you saved',
        'You’ve saved',
        'Potential savings',
        'a year',
        'a month',
        'remaining',
      ]) {
        expect(screen, isNot(contains(word)));
      }
    }
  });

  for (final (name, size, scale) in [
    ('a small phone at double text size', const Size(320, 640), 2.0),
    ('a tablet', const Size(900, 1200), 1.0),
  ]) {
    testWidgets('fits $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester, LedgerData(entries: matched()), size: size);
      await tap(tester, 'Not suggested');
      await all(tester);
      await tap(tester, 'Try this for a week');
      await all(tester);
      await tap(tester, 'Start this week');
      await all(tester);
      clock = later.now;
      await c.addExpense(
        merchant: 'Zaika Express',
        amountPaise: 41000,
        at: DateTime.parse('2026-12-02T20:40:00+05:30'),
        category: Category.food,
      );
      await tester.pumpAndSettle();
      await tap(tester, 'Yes');
      await all(tester);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('every step meets tap target, label and contrast guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    // Every step is checked before any failure is reported, so that one can't hide the next.
    final problems = <String>[];
    var step = 0;
    Future<void> meets() async {
      step++;
      for (final guideline in [
        androidTapTargetGuideline,
        labeledTapTargetGuideline,
        textContrastGuideline,
      ]) {
        final found = await guideline.evaluate(tester);
        if (!found.passed) problems.add('Step $step: ${guideline.description}\n${found.reason}');
      }
    }

    await start(tester, LedgerData(entries: month.entries), size: const Size(392, 2600));
    await meets();
    await c.matchRefund(expected['refund'] as String, expected['refunded_order'] as String);
    await tester.pumpAndSettle();
    await tap(tester, 'Not suggested');
    await meets();
    await tap(tester, 'Try this for a week');
    await meets();
    await tap(tester, 'Start this week');
    await meets();
    await tap(tester, 'Change');
    await meets();
    await tap(tester, 'Cancel');
    clock = later.now;
    await c.addExpense(
      merchant: 'Zaika Express',
      amountPaise: 41000,
      at: DateTime.parse('2026-12-02T20:40:00+05:30'),
      category: Category.food,
    );
    await tester.pumpAndSettle();
    await meets();
    await tap(tester, 'Yes');
    await meets();
    expect(step, 7);
    expect(problems, isEmpty, reason: problems.join('\n'));
    handle.dispose();
  });

  testWidgets('a heading is only the name, not the whole card', (tester) async {
    final handle = tester.ensureSemantics();
    await start(tester, LedgerData(entries: matched()), size: const Size(392, 2600));
    final headings = <String>[];
    final read = <String>[];
    void visit(SemanticsNode node) {
      if (node.flagsCollection.isHeader) headings.add(node.label);
      if (node.label.isNotEmpty) read.add(node.label);
      node.debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder).forEach(visit);
    }

    visit(
      tester.binding.rootPipelineOwner.semanticsOwner?.rootSemanticsNode ??
          tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
    );
    // Each card's name comes before its own amounts, and those before the next card.
    int place(String text) => read.indexWhere((label) => label.contains(text));
    final order = [
      for (final text in ['Zaika Express', '₹5,460', '₹380–₹390', 'Pixel Arcade', '₹1,500'])
        place(text),
    ];
    expect(order, everyElement(isNonNegative));
    expect(order, orderedEquals([...order]..sort()));
    expect(order.toSet(), hasLength(order.length));
    expect(headings, containsAll(['Worth a look', 'Zaika Express', 'Pixel Arcade']));
    handle.dispose();
  });

  test('amounts on a card are ranges only when they differ', () {
    expect(lessText((low: 38000, middle: 39000)), 'about ₹380–₹390 less');
    expect(lessText((low: 15000, middle: 15000)), 'about ₹150 less');
    expect(lessText((low: 0, middle: 45000)), 'up to about ₹450 less');
    expect(lessText((low: 0, middle: 0)), 'less than ₹10');
    expect(formatPaise(15000), '₹150');
  });
}
