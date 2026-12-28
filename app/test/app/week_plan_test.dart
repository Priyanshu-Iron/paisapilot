import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/goal.dart';
import 'package:paisapilot/domain/money.dart';
import 'package:paisapilot/domain/savings.dart';
import 'package:paisapilot/domain/week_plan.dart';

import '../domain/ledger_test.dart' show resolve;
import '../domain/opportunities_test.dart' show look, matched, month;
import '../shared.dart';

void main() {
  late MemoryLedgerStore store;
  late LedgerController c;

  Future<void> open(LedgerData data) async {
    store = MemoryLedgerStore(data);
    c = LedgerController(
      store: store,
      hints: hints,
      strategies: strategies,
      clock: () => month.now,
      newId: () => 'new',
    );
    await c.load();
  }

  WeekPlan plan() {
    final found = look(c.data.entries);
    return WeekPlan.of(found.ideas.first.habit, c.ledger, start: IstDay.of(month.now), aim: 2);
  }

  Future<LedgerData> stored() async => LedgerData.fromJson(
    jsonDecode(jsonEncode((await store.load()).toJson())) as Map<String, dynamic>,
  );

  test('starting, changing, answering and stopping are saved, and each can be undone', () async {
    await open(LedgerData(entries: matched()));
    await c.setWeekPlan(plan());
    expect((await stored()).weekPlan!.toJson(), c.data.weekPlan!.toJson());
    await c.undo();
    expect(c.data.weekPlan, isNull);

    await c.setWeekPlan(plan());
    await c.setWeekPlan(c.data.weekPlan!.aiming(1));
    expect((await stored()).weekPlan!.aim, 1);
    await c.undo();
    expect(c.data.weekPlan!.aim, 2);

    await c.setWeekPlan(c.data.weekPlan!.answered(WeekAnswer.normal));
    expect((await stored()).weekPlan!.answer, WeekAnswer.normal);
    await c.undo();
    expect(c.data.weekPlan!.answer, isNull);

    await c.setWeekPlan(null);
    expect((await stored()).weekPlan, isNull);
    await c.undo();
    expect(c.data.weekPlan!.aim, 2);
  });

  test('a payment that arrives between a plan and its undo stays', () async {
    await open(LedgerData(entries: matched()));
    await c.setWeekPlan(plan());
    final undo = c.undo;
    await c.addExpense(merchant: 'Nila', amountPaise: 100, at: month.now);
    await undo();
    expect(c.data.entries.last.merchant, 'Nila');
  });

  test('a place is left alone until it is wanted again', () async {
    await open(LedgerData(entries: matched()));
    await c.keepPlace('Zaika Express', on: true);
    expect((await stored()).keepPlaces, {'Zaika Express'});
    await c.undo();
    expect(c.data.keepPlaces, isEmpty);
    await c.keepPlace('Zaika Express', on: true);
    await c.keepPlace('ZAIKA EXPRESS', on: false);
    expect(c.data.keepPlaces, isEmpty);
  });

  test('travel and groceries can be turned on, and nothing else', () async {
    await open(LedgerData(entries: matched()));
    await c.lookIn(Category.travel, on: true);
    expect((await stored()).alsoIn, {Category.travel});
    await c.lookIn(Category.travel, on: false);
    expect((await stored()).alsoIn, isEmpty);
    await expectLater(c.lookIn(Category.health, on: true), throwsArgumentError);
  });

  group('a ledger from before weekly plans', () {
    final old = {
      'entries': [for (final e in matched()) e.toJson()..remove('refund_of')],
      'rules': {'neem café': 'food'},
      'plan': {
        'merchant': 'Neem Café',
        'cost_paise': 25000,
        'cap_paise': 20000,
        'visits': 4,
        'month': '2026-12',
        'observed_visits': 4,
        'basis': 'recorded',
      },
      'goal': {
        'name': 'Monsoon trip',
        'target_paise': 1200000,
        'aside': [
          {'at': '2026-11-20T10:00:00.000Z', 'paise': 150000},
        ],
      },
      'leave_alone': ['shopping'],
      'language': 'hindi',
      'setup': 'done',
    };

    test('opens with everything it had, and nothing invented', () async {
      final data = LedgerData.fromJson(old);
      expect(data.entries, hasLength(matched().length));
      expect(data.plan!.merchant, 'Neem Café');
      expect(data.goal!.asidePaise, 150000);
      expect(data.leaveAlone, {Category.shopping});
      expect(data.weekPlan, isNull);
      expect(data.keepPlaces, isEmpty);
      expect(data.alsoIn, isEmpty);
    });

    test('keeps its cap through other changes, until the person clears it', () async {
      await open(LedgerData.fromJson(old));
      await c.setWeekPlan(plan());
      await c.putAside(1000);
      expect((await stored()).plan!.toJson(), old['plan']);
      await c.endPlan();
      expect((await stored()).plan, isNull);
      await c.undo();
      expect((await stored()).plan!.toJson(), old['plan']);
    });

    test('a weekly plan that can’t be read costs nothing else', () {
      final data = LedgerData.fromJson({
        ...old,
        'week_plan': {'start': 'soon'},
        'keep_places': 7,
        'look_in': ['travel', 'moon', 'health'],
      });
      expect(data.weekPlan, isNull);
      expect(data.keepPlaces, isEmpty);
      expect(data.alsoIn, {Category.travel});
      expect(data.goal, isNotNull);
      expect(data.entries, isNotEmpty);
    });
  });

  test('erasing everything removes the plan and the choices', () async {
    await open(LedgerData(entries: matched()));
    await c.setWeekPlan(plan());
    await c.keepPlace('Zaika Express', on: true);
    await c.eraseAll();
    final left = await store.load();
    expect(
      (left.weekPlan, left.keepPlaces, left.entries),
      (null, const <String>{}, const <Entry>[]),
    );
  });

  group('money taken back out of the goal', () {
    setUp(
      () => open(const LedgerData(goal: SavingsGoal(name: 'Monsoon trip', targetPaise: 1200000))),
    );

    test('comes off what is put aside, and can be undone', () async {
      await c.putAside(150000);
      await c.takeOutAside(100000);
      expect(c.data.goal!.asidePaise, 50000);
      expect((await stored()).goal!.asidePaise, 50000);
      expect((await stored()).goal!.aside, hasLength(2));
      await c.undo();
      expect(c.data.goal!.asidePaise, 150000);
    });

    test('can’t be more than was put in', () async {
      await c.putAside(150000);
      for (final paise in [150001, 0, -1]) {
        await expectLater(c.takeOutAside(paise), throwsArgumentError);
      }
      await c.takeOutAside(150000);
      expect(c.data.goal!.asidePaise, 0);
      await expectLater(c.takeOutAside(1), throwsArgumentError);
    });

    test('a saved list that ever goes below zero isn’t trusted', () {
      Map<String, Object> goal(List<int> amounts) => {
        'name': 'Monsoon trip',
        'target_paise': 1200000,
        'aside': [
          for (final paise in amounts) {'at': '2026-11-20T10:00:00.000Z', 'paise': paise},
        ],
      };
      expect(SavingsGoal.tryParse(goal([100, -100, 50]))!.asidePaise, 50);
      expect(SavingsGoal.tryParse(goal([-100, 200])), isNull);
      expect(SavingsGoal.tryParse(goal([0])), isNull);
      expect(SavingsGoal.tryParse(goal([maxAmountPaise, maxAmountPaise])), isNull);
    });
  });

  test('an old cap is shown with its visits and its total, never as a saving', () {
    final cap = SavingsPlan.fromJson({
      'merchant': 'Zaika Express',
      'cost_paise': 45000,
      'cap_paise': 36000,
      'visits': 7,
      'month': '2026-11',
      'observed_visits': 7,
      'basis': 'recorded',
    });
    final check = checkPlan(cap, resolve(matched()), now: month.now)!;
    expect((check.visits, check.totalPaise), (13, 546000));
  });
}
