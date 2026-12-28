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

    test('fits four times in a row', () {
      var next = plan;
      for (final days in [7, 14, 21]) {
        next = next.again(today.addDays(days))!;
        expect(WeekPlan.tryParse(next.toJson())!.toJson(), next.toJson());
      }
    });

    test('stops once those weeks are four weeks old', () {
      expect(plan.again(today.addDays(27)), isNotNull);
      expect(plan.again(today.addDays(28)), isNull);
    });
  });

  group('one shop with several kinds of spending', () {
    final shopping = weekly([3, 3, 3, 3], 300, at: 'Amazon', category: Category.shopping);
    final both = [
      ...shopping,
      for (var w = 0; w < 4; w++) pay(w * 7 + 5, 500, at: 'Amazon', category: Category.groceries),
    ];
    List<Entry> orders(int count) => [
      for (var d = 28; d < 28 + count; d++) pay(d, 300, at: 'Amazon', category: Category.shopping),
    ];

    test('groceries bought elsewhere don’t make the shopping less', () {
      final result = check(planFor(both), [
        ...both,
        ...orders(3),
        pay(33, 500, at: 'BigBasket', category: Category.groceries),
      ]);
      expect(result.outcome, isA<Within>());
      expect([for (final w in result.before) (w.times, w.paise)], List.filled(4, (3, 90000)));
    });

    test('a bill paid there doesn’t make it more', () {
      final result = check(planFor(shopping), [
        ...shopping,
        ...orders(2),
        pay(33, 2000, at: 'Amazon', category: Category.utilities),
      ]);
      expect((result.outcome as Less).paise, 30000);
      expect(result.week.times, 2);
    });

    test('a payment there without a category still counts', () {
      final result = check(planFor(shopping), [
        ...shopping,
        ...orders(1),
        pay(30, 900, at: 'Amazon', category: null),
      ]);
      expect((result.week.times, result.week.paise), (2, 120000));
      expect(result.outcome, isA<More>());
    });
  });

  group('names', () {
    Entry named(Entry e, String name) => e.withDecision(merchant: name);

    test('two shops recorded under one name stay two', () {
      final base = [
        for (final e in weekly([3, 3, 3, 3], 300, at: 'Paytm Merchant')) named(e, 'Zaika'),
      ];
      final result = check(
        planFor([...base, named(pay(1, 100, at: 'Paytm Merchant', time: '09:00'), 'Chai Corner')]),
        [
          ...base,
          named(pay(28, 300, at: 'Paytm Merchant'), 'Zaika'),
          named(pay(29, 1500, at: 'Paytm Merchant', category: Category.health), 'City Pharmacy'),
          named(pay(30, 100, at: 'Paytm Merchant'), 'Chai Corner'),
        ],
      );
      expect((result.week.times, result.week.paise), (1, 30000));
    });

    test('several places leave out one with its own habit, by its recorded name too', () {
      final base = [
        for (final e in weekly([4, 4, 4, 4], 500, at: 'ZAIKA EXP')) named(e, 'Zaika'),
        for (var w = 0; w < 4; w++) ...[
          pay(w * 7 + 1, 200, at: 'P$w', time: '09:00'),
          pay(w * 7 + 3, 200, at: 'Q$w', time: '09:00'),
          pay(w * 7 + 5, 200, at: 'P$w', time: '09:00'),
        ],
      ];
      final index = look(base).ideas.indexWhere((i) => i.habit.place == null);
      final result = check(planFor(base, index: index), [
        ...base,
        for (var d = 28; d < 32; d++) pay(d, 500, at: 'ZAIKA EXP'),
        pay(29, 200, at: 'P1', time: '09:00'),
      ]);
      expect((result.week.times, result.week.paise), (1, 20000));
    });

    test('several places count the same payments as their card', () {
      final base = [
        for (var w = 0; w < 4; w++) ...[
          pay(w * 7 + 1, 200, at: 'P$w'),
          pay(w * 7 + 3, 200, at: 'Q$w'),
          pay(w * 7 + 2, 300, at: unknownPayee),
          pay(w * 7 + 4, 300, at: unknownPayee),
        ],
      ];
      final card = look(base).ideas.first.habit;
      expect(
        [for (final w in check(planFor(base), base).before) (w.times, w.paise)],
        [for (final w in card.weeks) (w.times.length, w.paise)],
      );
    });
  });

  group('a refund in Review that fits no single order', () {
    final base = weekly([3, 3, 3, 3], 400);
    Entry back(int day, int rupees, String shop) =>
        pay(day, rupees, at: shop, kind: EntryKind.refund, category: null, id: 'back');

    for (final (name, rupees, shop) in [
      ('one refund for two orders', 800, 'Zaika Express'),
      ('the bank’s name for the shop', 400, 'ZAIKA FOODS PVT'),
    ]) {
      test('$name comes first on the card, and stops the comparison', () {
        expect(look([...base, back(26, rupees, shop)]).ideas.first.checkFirst, 'back');
        final result = check(planFor(base), [
          ...base,
          pay(28, 400),
          pay(29, 400),
          back(36, rupees, shop),
        ], now: today.addDays(9).noon);
        final outcome = result.outcome as NotCompared;
        expect(outcome.why, WhyNot.waiting);
        expect(outcome.ids, ['back']);
      });
    }

    test('one too large for anything is at least said not to be counted', () {
      final found = look([...base, back(26, 9000, 'Reed Mart')]);
      expect(found.ideas.first.checkFirst, isNull);
      expect(found.waiting, ['back']);
    });

    test('money in from a person isn’t taken for one', () {
      final money = pay(26, 400, at: 'Asha', kind: EntryKind.income, category: null, id: 'in');
      expect(look([...base, money]).ideas.first.checkFirst, isNull);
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
