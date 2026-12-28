import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/demo/demo.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/opportunities.dart';

import '../shared.dart';
import 'ledger_test.dart' show resolve;

final month = Demo.fromJson(saveMonth);
final expected = saveMonth['expected'] as Map<String, dynamic>;
final monday = IstDay.tryDate(2026, 11, 2)!;

var _ids = 0;

/// One payment on day [day] of the four weeks from 2 November, the first being 0.
Entry pay(
  int day,
  num rupees, {
  String at = 'Zaika Express',
  Category? category = Category.food,
  EntryKind kind = EntryKind.expense,
  String time = '20:00',
  bool? oneOff,
  String? id,
  EntryStatus status = EntryStatus.settled,
}) => Entry(
  id: id ?? 'p${(_ids++).toString().padLeft(5, '0')}',
  source: EntrySource.alert,
  at: monday
      .addDays(day)
      .start
      .add(Duration(hours: int.parse(time.substring(0, 2)), minutes: int.parse(time.substring(3)))),
  merchant: at,
  amountPaise: (rupees * 100).round(),
  kind: kind,
  status: status,
  userCategory: category,
  userOneOff: oneOff,
);

/// [counts] payments of [rupees] in each week, on separate days.
List<Entry> weekly(
  List<int> counts,
  num rupees, {
  String at = 'Zaika Express',
  Category category = Category.food,
}) => [
  for (final (week, count) in counts.indexed)
    for (var i = 0; i < count; i++) pay(week * 7 + i, rupees, at: at, category: category),
];

Opportunities look(
  List<Entry> entries, {
  Set<Category> leaveAlone = const {},
  Set<Category> alsoIn = const {},
  Set<String> keep = const {},
  DateTime? now,
}) => Opportunities.of(
  resolve(entries),
  now: now ?? month.now,
  leaveAlone: leaveAlone,
  alsoIn: alsoIn,
  keepPlaces: keep,
);

List<Entry> matched() => [
  for (final e in month.entries)
    e.id == expected['refund'] ? e.withRefundOf(expected['refunded_order'] as String) : e,
];

void main() {
  group('the example month', () {
    test('gives the figures in the proposal once the refund has its order', () {
      final found = look(matched());
      final want = expected['place'] as Map<String, dynamic>;
      final [zaika, arcade] = found.ideas;
      final habit = zaika.habit;
      expect(zaika.checkFirst, isNull);
      expect(habit.place, want['name']);
      expect(
        (habit.times, habit.paise, habit.usual),
        (want['times'], want['paise'], want['usual']),
      );
      expect([for (final w in habit.weeks) w.paise], want['weeks']);
      expect(habit.replay(2), want['replay']);
      expect(habit.range(2), (low: want['low'], middle: want['middle']));
      expect(habit.weekendTimes, want['friday_to_sunday']);

      final second = expected['second'] as Map<String, dynamic>;
      expect(arcade.habit.place, second['name']);
      expect((arcade.habit.times, arcade.habit.paise), (second['times'], second['paise']));
      expect(arcade.habit.range(1), (low: second['low'], middle: second['middle']));

      expect(found.essentials.paise, expected['essentials_paise']);
      expect(found.oneOffs.ids, isEmpty);
      expect(found.rare.paise, expected['rare_paise'], reason: 'a helmet and four single meals');
      expect(found.small.map((h) => h.place), ['Kadam Chai']);
      expect(found.usableWeeks, 4);
      expect((found.from.shortDate, found.to.shortDate), ('2 Nov', '29 Nov'));
    });

    test('until then it asks about the refund first', () {
      final found = look(month.entries);
      final want = expected['unmatched'] as Map<String, dynamic>;
      expect(found.ideas.first.checkFirst, expected['refund']);
      expect(found.ideas.first.habit.times, want['times']);
      expect(found.ideas.first.habit.paise, want['paise']);
      expect(found.ideas.last.checkFirst, isNull, reason: 'the arcade has nothing to do with it');
    });

    test('every rupee spent in the four weeks is in exactly one place', () {
      for (final entries in [month.entries, matched()]) {
        final found = look(entries);
        final ledger = resolve(entries);
        final net = ledger.all
            .where((r) => !r.entry.at.isBefore(found.from.start))
            .fold(0, (sum, r) => sum + r.contributionPaise);
        final parts = [
          for (final i in found.ideas) i.habit.part,
          for (final h in [...found.more, ...found.small]) h.part,
          found.essentials,
          found.oneOffs,
          found.leftAlone,
          found.unsorted,
          found.rare,
        ];
        expect(parts.fold(0, (sum, p) => sum + p.paise), net);
        final ids = [for (final p in parts) ...p.ids];
        expect(ids.toSet(), hasLength(ids.length));
      }
    });
  });

  group('a habit', () {
    test('is ranked by what one fewer would have come to, not by how often it happens', () {
      final found = look([
        ...weekly([4, 4, 4, 4], 60, at: 'Kadam Chai'),
        ...weekly([2, 2, 2, 2], 450),
      ]);
      expect([for (final i in found.ideas) i.habit.place], ['Zaika Express', 'Kadam Chai']);
    });

    test('of ₹20 a time is small, however often', () {
      final found = look(weekly([5, 5, 5, 5], 20, at: 'Kadam Chai'));
      expect(found.ideas, isEmpty);
      expect(found.small.single.times, 20);
    });

    test('spread over several places is found as one', () {
      final places = ['A Bites', 'B Bites', 'C Bites', 'D Bites', 'E Bites', 'F Bites'];
      final found = look([
        for (final (i, day) in [0, 2, 4, 7, 9, 11, 14, 16, 18, 21, 23, 25].indexed)
          pay(day, 380, at: places[i % 6]),
      ]);
      final habit = found.ideas.single.habit;
      expect(habit.place, isNull);
      expect((habit.category, habit.places.length, habit.times), (Category.food, 6, 12));
      expect(habit.range(2), (low: 38000, middle: 38000));
    });

    test('at a place of its own isn’t counted again with the others', () {
      final found = look([
        ...weekly([3, 3, 3, 3], 400),
        for (final (i, day) in [3, 4, 10, 11, 17, 18, 24, 25].indexed)
          pay(day, 300, at: i.isEven ? 'Bowl Story' : 'Dosa Dock'),
      ]);
      expect([for (final i in found.ideas) i.habit.place], ['Zaika Express', null]);
      expect(found.ideas.last.habit.places, {'bowl story', 'dosa dock'});
    });

    test('of one a week is never suggested, or one fewer would mean never', () {
      for (final counts in [
        [1, 1, 1, 1],
        [1, 1, 5, 5],
      ]) {
        expect(look(weekly(counts, 450)).ideas, isEmpty, reason: '$counts');
      }
    });

    test('needs four times, in three different weeks', () {
      expect(look(weekly([0, 1, 1, 1], 450)).ideas, isEmpty);
      expect(
        look([
          ...weekly([4, 4, 0, 0], 450),
          pay(16, 90, at: 'X', category: Category.other),
        ]).ideas,
        isEmpty,
      );
    });

    test('counts one day at one place once', () {
      final found = look([
        for (final day in [0, 1, 7, 8, 14, 15, 21, 22]) ...[
          pay(day, 200, time: '13:00'),
          pay(day, 250, time: '20:00'),
        ],
      ]);
      expect((found.ideas.single.habit.times, found.ideas.single.habit.paise), (8, 360000));
      expect(found.ideas.single.habit.range(1).low, 45000);
    });

    test('drops the cheapest times, and says “up to” when a week would have had none', () {
      final habit = look(weekly([2, 4, 4, 5], 450)).ideas.single.habit;
      expect(habit.usual, 4);
      expect(habit.replay(3), [0, 45000, 45000, 90000]);
      expect(habit.range(3), (low: 0, middle: 45000));
    });

    test('is rounded down to ₹10', () {
      expect(look(weekly([3, 3, 3, 3], 129)).ideas.single.habit.range(2), (
        low: 12000,
        middle: 12000,
      ));
    });
  });

  group('never suggested', () {
    test('bills, health, study, other, travel and groceries', () {
      for (final category in Category.choices.where((c) => !suggested.contains(c))) {
        final found = look(weekly([3, 3, 3, 3], 500, category: category));
        expect(found.ideas, isEmpty, reason: category.label);
        expect(found.essentials.paise, 600000);
      }
    });

    test('travel and groceries come in only when they are turned on', () {
      for (final category in optional) {
        final entries = weekly([3, 3, 3, 3], 500, category: category);
        expect(look(entries, alsoIn: {category}).ideas, hasLength(1));
        expect(look(entries, alsoIn: {category}, leaveAlone: {category}).ideas, isEmpty);
      }
      expect(
        look(weekly([3, 3, 3, 3], 500, category: Category.health), alsoIn: {Category.health}).ideas,
        isEmpty,
      );
    });

    test('a single purchase, one-offs, transfers and money in', () {
      expect(
        look([
          pay(9, 4200, at: 'Rider Gear House', category: Category.shopping),
          ...weekly([1, 0, 1, 1], 90, at: 'X'),
        ]).ideas,
        isEmpty,
      );
      expect(
        look([
          for (final e in weekly([3, 3, 3, 3], 500)) e.withDecision(oneOff: true),
        ]).oneOffs.ids,
        hasLength(12),
      );
      expect(
        look([
          for (final e in weekly([3, 3, 3, 3], 500)) e.withDecision(kind: EntryKind.transfer),
        ]).ideas,
        isEmpty,
      );
    });

    test('a price far above the usual one there, unless the person says it is usual', () {
      final entries = [
        ...weekly([3, 3, 3, 3], 400),
        pay(5, 1500, id: 'party'),
      ];
      expect(look(entries).oneOffs.ids, ['party']);
      expect(look(entries).ideas.single.habit.times, 12);
      final kept = look([
        for (final e in entries) e.id == 'party' ? e.withDecision(oneOff: false) : e,
      ]);
      expect(kept.ideas.single.habit.times, 13);
    });

    test('what the person left alone, by category or by place', () {
      final entries = weekly([3, 3, 3, 3], 400);
      expect(look(entries, leaveAlone: {Category.food}).leftAlone.paise, 480000);
      final kept = look(entries, keep: {'ZAIKA  Express'});
      expect(kept.ideas, isEmpty);
      expect(kept.leftAlone.ids, hasLength(12));
    });

    test('a payee nobody has named', () {
      final found = look(weekly([3, 3, 3, 3], 400, at: unknownPayee));
      expect(found.ideas, isEmpty);
      expect(found.rare.paise, 480000);
    });
  });

  group('weeks', () {
    test('are the 28 days before today, and today isn’t in them', () {
      final found = look([
        ...weekly([3, 3, 3, 3], 400),
        pay(28, 400),
        pay(-1, 400),
      ]);
      expect(found.ideas.single.habit.times, 12);
    });

    test('start at midnight in India, whatever the weekday', () {
      final found = look([
        pay(2, 400, time: '00:00'),
        pay(1, 390, time: '23:59'),
        ...weekly([0, 3, 3, 3], 400),
      ], now: DateTime.parse('2026-12-02T00:00:00+05:30'));
      expect(found.from.shortDate, '4 Nov');
      expect(found.ideas.single.habit.times, 10);
    });

    test('with nothing recorded at all are missing, not ₹0', () {
      final three = look(weekly([0, 3, 3, 3], 400));
      expect(three.usableWeeks, 3);
      expect(three.ideas.single.habit.range(2), (low: 40000, middle: 40000));
      // Something else recorded that week shows that this place really wasn't paid.
      final four = look([
        ...weekly([0, 3, 3, 3], 400),
        pay(1, 60, at: 'Gulmohar Metro', category: Category.travel),
      ]);
      expect(four.ideas.single.habit.range(2), (low: 0, middle: 40000));
    });

    test('need to be three before anything is suggested', () {
      final found = look(weekly([0, 0, 5, 5], 400));
      expect(found.usableWeeks, 2);
      expect(found.ideas, isEmpty);
    });

    test('work across a new year', () {
      final start = DateTime.parse('2027-01-11T09:00:00+05:30');
      final found = look([
        for (final e in weekly([3, 3, 3, 3], 400))
          e.checked(at: e.at.add(const Duration(days: 42))),
      ], now: start);
      expect(found.ideas.single.habit.times, 12);
    });
  });

  group('not certain yet', () {
    List<Entry> usual() => weekly([3, 3, 3, 3], 400);

    test('a refund with no name could be for any of them', () {
      final found = look([
        ...usual(),
        ...weekly([2, 2, 2, 2], 150, at: 'Pixel Arcade', category: Category.entertainment),
        pay(20, 300, at: unknownPayee, kind: EntryKind.refund, category: null, id: 'back'),
      ]);
      expect(
        {for (final i in found.ideas) i.habit.place: i.checkFirst},
        {'Zaika Express': 'back', 'Pixel Arcade': null},
        reason: '₹300 can’t be for a ₹150 game',
      );
    });

    test('a possible duplicate there', () {
      final found = look([...usual(), pay(0, 400, time: '20:04', id: 'twice')]);
      expect(found.ideas.single.checkFirst, 'twice');
    });

    test('money in that could be a refund', () {
      final found = look([
        ...usual(),
        pay(20, 400, kind: EntryKind.income, category: null, id: 'credit'),
      ]);
      expect(found.ideas.single.checkFirst, 'credit');
    });

    test('a debit in Review leaves the card, and is mentioned', () {
      final found = look([
        ...usual(),
        pay(20, 90, at: 'Asha', kind: EntryKind.unknown, category: null, id: 'debit'),
      ]);
      expect(found.ideas.single.checkFirst, isNull);
      expect(found.waiting, ['debit']);
    });

    test('a quarter without a category is worth sorting first', () {
      final found = look([
        ...usual(),
        for (final (i, at) in ['P', 'Q', 'R', 'S'].indexed)
          pay(i * 7, 500 - i * 10, at: at, category: null),
      ]);
      expect(found.unsorted.paise, 194000);
      expect(found.unsortedPlaces, 4);
      expect(found.sortFirst, isTrue);
      expect(found.sortNext, hasLength(3), reason: 'the three largest places');
      expect(look([...usual(), pay(3, 500, at: 'P', category: null)]).sortFirst, isFalse);
    });
  });

  test('a fourth habit isn’t lost, only not shown', () {
    final found = look([
      for (final (i, at) in ['A', 'B', 'C', 'D'].indexed) ...weekly([3, 3, 3, 3], 400 - i, at: at),
    ]);
    expect([for (final i in found.ideas) i.habit.place], ['A', 'B', 'C']);
    expect(found.more.single.place, 'D');
  });

  test('a full refund takes a time away, and part of one lowers its cost', () {
    final entries = [
      ...weekly([3, 3, 3, 3], 400),
      pay(6, 390, id: 'o'),
      pay(7, 390, time: '09:00', kind: EntryKind.refund, category: null, id: 'r').withRefundOf('o'),
      pay(13, 380, id: 'o2'),
      pay(
        14,
        100,
        time: '09:00',
        kind: EntryKind.refund,
        category: null,
        id: 'r2',
      ).withRefundOf('o2'),
    ];
    final habit = look(entries).ideas.single.habit;
    expect(habit.times, 13);
    expect(habit.paise, 480000 + 28000);
    expect(habit.replay(2)[1], 28000 + 40000);
  });

  test('on random ledgers the range never leaves what the replay gives', () {
    final random = Random(7);
    for (var i = 0; i < 2000; i++) {
      final found = look([
        for (var day = 0; day < 28; day++)
          if (random.nextInt(3) > 0)
            pay(day, 10 + random.nextInt(900), at: 'Shop ${random.nextInt(3)}'),
      ]);
      expect(found.ideas.length, lessThanOrEqualTo(3));
      for (final (:habit, checkFirst: _) in found.ideas) {
        final aim = habit.usual - 1;
        expect(aim, greaterThanOrEqualTo(1));
        final (:low, :middle) = habit.range(aim);
        final replay = habit.replay(aim)..sort();
        expect(low, lessThanOrEqualTo(replay.first));
        expect(middle, inInclusiveRange(low, replay[(replay.length - 1) ~/ 2]));
        expect(middle, greaterThan(0));
        for (final (i, week) in habit.weeks.indexed) {
          if (week.usable) expect(habit.weeks[i].paise, greaterThanOrEqualTo(0));
        }
      }
    }
  });

  test('five thousand payments are quick to look through', () {
    final ledger = resolve([
      for (var i = 0; i < 5000; i++)
        pay(
          i % 28,
          50 + i % 700,
          at: 'Shop ${i % 40}',
          time:
              '${(i ~/ 28 % 14 + 8).toString().padLeft(2, '0')}:${(i % 60).toString().padLeft(2, '0')}',
        ),
    ]);
    final watch = Stopwatch()..start();
    Opportunities.of(ledger, now: month.now);
    expect(watch.elapsedMilliseconds, lessThan(500));
  });
}
