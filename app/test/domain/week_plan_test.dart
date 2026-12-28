import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/demo/demo.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/week_plan.dart';

import '../shared.dart';
import 'ledger_test.dart' show resolve;
import 'opportunities_test.dart' show expected, look, matched, month, pay, weekly;

final later = Demo.fromJson(saveMonth['later'] as Map<String, dynamic>);
final today = IstDay.of(month.now);

/// The plan the first idea leads to.
WeekPlan planFor(List<Entry> entries, {int index = 0, int? aim}) {
  final found = look(entries);
  final habit = found.ideas[index].habit;
  return WeekPlan.of(habit, resolve(entries), start: today, aim: aim ?? habit.usual - 1);
}

WeekCheck check(
  WeekPlan plan,
  List<Entry> entries, {
  DateTime? now,
  WeekAnswer? answer = WeekAnswer.normal,
}) => WeekCheck.of(plan.answered(answer), resolve(entries), now: now ?? later.now);

void main() {
  /// ₹400 three times a week at one place, before the plan's week.
  final usual = weekly([3, 3, 3, 3], 400);

  group('the example week', () {
    final plan = planFor(matched());
    final all = [...matched(), ...later.entries];
    final want = expected['review'] as Map<String, dynamic>;

    test('uses the smaller of the two drops', () {
      final result = check(plan, all);
      expect((result.week.times, result.week.paise), (want['times'], want['paise']));
      expect([for (final w in result.before) w.paise], (expected['place'] as Map)['weeks']);
      final less = result.outcome as Less;
      expect(less.paise, want['less_paise']);
      expect(less.placePaise, want['place_drop_paise']);
    });

    test('says nothing until the person has said it was a normal week', () {
      expect(check(plan, all, answer: null).outcome, isA<Unanswered>());
      for (final answer in [WeekAnswer.missing, WeekAnswer.unusual]) {
        expect((check(plan, all, answer: answer).outcome as NotCompared).why, WhyNot.answer);
      }
    });

    test('is only a count until it is over', () {
      final result = check(plan, all, now: DateTime.parse('2026-12-03T22:00:00+05:30'));
      expect(result.outcome, isA<Running>());
      expect((result.day, result.week.times, result.week.paise), (4, 1, 41000));
      final last = check(plan, all, now: DateTime.parse('2026-12-06T23:59:59+05:30'));
      expect(last.outcome, isA<Running>());
      expect(
        check(plan, all, now: DateTime.parse('2026-12-07T00:00:00+05:30')).outcome,
        isA<Less>(),
      );
    });

    test('isn’t compared while the refund has no order', () {
      final waiting = [...month.entries, ...later.entries];
      final result = check(plan, waiting).outcome as NotCompared;
      expect(result.why, WhyNot.waiting);
      expect(result.ids, [expected['refund']]);
    });
  });

  group('a result', () {
    final plan = planFor(usual);

    test('more often at a lower price that costs more is not less', () {
      final outcome = check(plan, [
        ...usual,
        for (var day = 28; day < 35; day++) pay(day, 300),
      ]).outcome;
      expect((outcome as More).paise, 90000);
    });

    test('inside the usual range says so', () {
      final varied = [
        ...weekly([3, 3, 3, 2], 400),
      ];
      final outcome = check(planFor(varied), [...varied, pay(28, 400), pay(30, 450)]).outcome;
      expect(outcome, isA<Within>());
    });

    test('spending that moved next door isn’t less', () {
      final outcome = check(plan, [
        ...usual,
        pay(28, 400),
        pay(29, 400, at: 'Bowl Story'),
        pay(30, 400, at: 'Dosa Dock'),
      ]).outcome;
      expect((outcome as OnlyMoved).placePaise, 80000);
    });

    test('part of it moving next door leaves the smaller drop', () {
      final outcome = check(plan, [...usual, pay(28, 400), pay(29, 300, at: 'Bowl Story')]).outcome;
      expect((outcome as Less).paise, 50000);
    });

    test('spending without a category can hide where it went', () {
      WeekOutcome after(int unsorted) => check(plan, [
        ...usual,
        pay(28, 400),
        pay(29, 400),
        pay(30, unsorted, at: 'Nila', category: null),
      ]).outcome;
      expect((after(399) as Less).paise, 40000);
      for (final rupees in [400, 410]) {
        expect((after(rupees) as NotCompared).why, WhyNot.unsorted, reason: '$rupees');
      }
    });

    test('a costly order that week counts, unless the person marked it', () {
      final entries = [...usual, pay(28, 400), pay(30, 1500, id: 'party')];
      expect((check(plan, entries).outcome as More).paise, 70000);
      final marked = [for (final e in entries) e.id == 'party' ? e.withDecision(oneOff: true) : e];
      expect((check(plan, marked).outcome as Less).paise, 80000);
    });

    test('anything still in Review stops it, whichever week it is in', () {
      for (final (name, waiting) in [
        ('a debit that week', pay(30, 400, kind: EntryKind.unknown, category: null, id: 'w')),
        (
          'a debit before',
          pay(9, 90, at: 'Asha', kind: EntryKind.unknown, category: null, id: 'w'),
        ),
        (
          'a refund with no name',
          pay(30, 400, at: unknownPayee, kind: EntryKind.refund, category: null, id: 'w'),
        ),
        ('an unclear status', pay(30, 400, status: EntryStatus.unknown, id: 'w')),
        ('one still pending', pay(30, 400, status: EntryStatus.pending, id: 'w')),
        (
          'a refund that came after',
          pay(36, 400, at: unknownPayee, kind: EntryKind.refund, category: null, id: 'w'),
        ),
      ]) {
        final outcome = check(plan, [
          ...usual,
          pay(28, 400),
          waiting,
        ], now: DateTime.parse('2026-12-09T09:00:00+05:30')).outcome;
        expect(outcome, isA<NotCompared>(), reason: name);
        expect((outcome as NotCompared).why, WhyNot.waiting, reason: name);
        expect(outcome.ids, ['w'], reason: name);
      }
    });

    test('a debit in Review from another time doesn’t matter', () {
      final outcome = check(plan, [
        pay(-9, 90, kind: EntryKind.unknown, category: null),
        ...usual,
        pay(28, 400),
      ]).outcome;
      expect(outcome, isA<Less>());
    });

    test('a week with nothing recorded is missing, not a success', () {
      expect((check(plan, usual).outcome as NotCompared).why, WhyNot.nothing);
    });

    test('changes when a refund comes in late', () {
      final before = [...usual, pay(28, 400, id: 'o'), pay(29, 400), pay(30, 400)];
      expect(check(plan, before).outcome, isA<Within>());
      final after = [
        ...before,
        pay(34, 400, time: '23:00', kind: EntryKind.refund, category: null).withRefundOf('o'),
      ];
      expect((check(plan, after).outcome as Less).paise, 40000);
    });

    test('needs three weeks to compare with', () {
      final two = plan.comparing({0, 1});
      expect(two.compared, {0, 1});
      final outcome = check(two, [...usual, pay(28, 400)]).outcome;
      expect((outcome as NotCompared).why, WhyNot.weeks);
      expect(check(plan.comparing({0, 1, 2}), [...usual, pay(28, 400)]).outcome, isA<Less>());
    });

    test('still knows the place after it was renamed, or under the name its app uses', () {
      final renamed = [
        for (final e in [...usual, pay(28, 400), pay(29, 400), pay(30, 400)])
          e.withDecision(merchant: 'Zaika'),
      ];
      expect(check(plan, renamed).outcome, isA<Within>());
      final named = [for (final e in usual) e.withDecision(merchant: 'Zaika')];
      final next = [...named, pay(28, 400), pay(29, 400), pay(30, 400)];
      expect(check(planFor(named), next).outcome, isA<Within>());
    });
  });

  test('a plan for several places counts new ones too, but not a place with its own habit', () {
    final before = [
      ...weekly([4, 4, 4, 4], 500),
      for (final (i, day) in [4, 5, 11, 12, 18, 19, 25, 26].indexed)
        pay(day, 300, at: i.isEven ? 'Bowl Story' : 'Dosa Dock'),
    ];
    final plan = planFor(before, index: 1);
    expect(plan.place, isNull);
    final result = check(plan, [
      ...before,
      pay(28, 500),
      pay(29, 500),
      pay(30, 500),
      pay(31, 250, at: 'Tandoor Lane'),
    ]);
    expect((result.week.times, result.week.paise), (1, 25000));
    expect((result.outcome as Less).paise, 35000);
  });

  group('the same again', () {
    final plan = planFor(usual);

    test('keeps the weeks from before the first plan', () {
      final again = plan.answered(WeekAnswer.normal).again(today.addDays(7))!;
      expect(again.start, today.addDays(7));
      expect(again.weeks.first, plan.weeks.first);
      expect(again.answer, isNull);
      expect(again.aim, plan.aim);
    });

    test('stops once those weeks are four weeks old', () {
      expect(plan.again(today.addDays(27)), isNotNull);
      expect(plan.again(today.addDays(28)), isNull);
    });
  });

  test('is saved and read back, and nonsense is refused', () {
    final plan = planFor(matched()).comparing({0, 2, 3}).answered(WeekAnswer.unusual);
    final json = plan.toJson();
    expect(WeekPlan.tryParse(json)!.toJson(), json);
    expect(json['start'], '2026-11-30');
    for (final broken in [
      null,
      'x',
      {...json, 'start': '2026-02-31'},
      {...json, 'start': 'soon'},
      {...json, 'aim': 0},
      {...json, 'aim': 3},
      {...json, 'category': 'snacks'},
      {...json, 'weeks_from': '2026-12-01'},
      {
        ...json,
        'compared': [9],
      },
      {...json}..remove('aim'),
    ]) {
      expect(WeekPlan.tryParse(broken), isNull, reason: '$broken');
    }
    expect(WeekPlan.tryParse({...json, 'answer': 'maybe'})!.answer, isNull);
  });
}
