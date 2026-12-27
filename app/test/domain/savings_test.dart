import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/savings.dart';

import '../shared.dart';
import 'ledger_test.dart' show entry, now, resolve;

final december = Period.month(now).next;

void main() {
  for (final c in maps(canonicalWeek['savings'])) {
    test('${c['cost']} capped at ${c['cap']} over ${c['visits']} visits', () {
      expect(
        projectedSavings(
          costPaise: c['cost'] as int,
          capPaise: c['cap'] as int,
          visits: c['visits'] as int,
        ),
        c['projected'],
      );
    });
  }

  test('refuses impossible assumptions', () {
    for (final (cost, cap, visits) in [(-1, 0, 1), (1, -1, 1), (1, 0, -1), (1, 0, 101)]) {
      expect(
        () => projectedSavings(costPaise: cost, capPaise: cap, visits: visits),
        throwsArgumentError,
      );
    }
  });

  group('habits from the ledger', () {
    /// One visit on each November day, at 10:00 IST.
    List<Entry> visits(String merchant, Map<int, int> paiseByDay) => [
      for (final MapEntry(key: day, value: paise) in paiseByDay.entries)
        entry(
          '$merchant-$day',
          merchant: merchant,
          paise: paise,
          at: '2026-11-${day.toString().padLeft(2, '0')}T10:00:00+05:30',
        ),
    ];

    Entry refund(
      String id,
      String merchant,
      int paise, {
      String at = '2026-11-21T10:00:00+05:30',
    }) => entry(id, merchant: merchant, paise: paise, kind: EntryKind.refund, at: at);

    SavingsOutlook look(List<Entry> entries, {DateTime? at}) =>
        savingsOutlook(resolve(entries), now: at ?? now);

    test('a week of single purchases gives no cap, only what is missing', () {
      final outlook = look(maps(canonicalWeek['entries']).map(Entry.fromJson).toList());
      expect(outlook.ideas, isEmpty);
      expect(
        {for (final h in outlook.building) h.merchant: h.days},
        {'Neem Café': 1, 'Amaltas Kitchen': 1, 'Kadam Canteen': 1},
      );
    });

    test('three separate days are enough, and planned visits are the recorded ones', () {
      final plan = look(visits('Neem Café', {10: 24000, 15: 26000, 20: 25000})).ideas.single;
      expect(plan.merchant, 'Neem Café');
      expect(plan.basis, PlanBasis.recorded);
      expect(plan.observedVisits, 3);
      expect(plan.visits, 3, reason: 'no visits are invented');
      expect(plan.costPaise, 25000);
      expect(plan.capPaise, 20000);
      expect(plan.projectedPaise, 15000);
      expect(plan.month.label, december.label);
    });

    test('several payments on one day are one visit, not repeat evidence', () {
      final sameDay = [
        for (var i = 0; i < 4; i++)
          entry('c$i', merchant: 'Chai Stall', paise: 6000, at: '2026-11-20T1$i:00:00+05:30'),
      ];
      final outlook = look(sameDay);
      expect(outlook.ideas, isEmpty);
      expect(outlook.building.single.days, 1);
    });

    test('days are IST days, whatever the UTC date', () {
      // 23:30 and 00:30 IST are the same UTC day but two IST days.
      final outlook = look([
        entry('a', at: '2026-11-19T23:30:00+05:30'),
        entry('b', at: '2026-11-20T00:30:00+05:30'),
      ]);
      expect(outlook.building.single.days, 2);
    });

    test('the window is the last 30 IST days, including today and nothing later', () {
      final outlook = look([
        // A different amount, so it isn't also a possible duplicate of the next one.
        entry('too old', paise: 9000, at: '2026-10-23T23:59:59+05:30'),
        entry('first day', at: '2026-10-24T00:00:00+05:30'),
        entry('today', at: '2026-11-22T18:00:00+05:30'),
        entry('later today', at: '2026-11-22T19:00:01+05:30'),
        entry('tomorrow', at: '2026-11-23T09:00:00+05:30'),
      ]);
      expect(outlook.building.single.days, 2);
    });

    test('a fully refunded visit is not evidence', () {
      final outlook = look([
        ...visits('Neem Café', {10: 25000, 15: 25000, 20: 30000}),
        refund('r', 'Neem Café', 30000),
      ]);
      expect(outlook.ideas, isEmpty);
      expect(outlook.building.single.days, 2);
    });

    test('a partial refund lowers the cost before any saving is worked out', () {
      final plan = look([
        ...visits('Neem Café', {10: 25000, 15: 25000}),
        entry('original', paise: 25000, at: '2026-11-20T10:00:00+05:30', reference: '123456'),
        entry(
          'r',
          paise: 7500,
          at: '2026-11-21T10:00:00+05:30',
          kind: EntryKind.refund,
          reference: '123456',
        ),
      ]).ideas.single;
      expect(plan.costPaise, 22500);
      expect(plan.visits, 3);
    });

    test('a refund of an older one-off never reduces the cost of a regular visit', () {
      final plan = look([
        entry(
          'original',
          paise: 25000,
          at: '2026-11-05T10:00:00+05:30',
          reference: '123456',
        ).withDecision(oneOff: true),
        ...visits('Neem Café', {10: 25000, 15: 25000, 20: 25000}),
        entry(
          'r',
          paise: 7500,
          at: '2026-11-21T10:00:00+05:30',
          kind: EntryKind.refund,
          reference: '123456',
        ),
      ]).ideas.single;
      expect((plan.costPaise, plan.visits, plan.projectedPaise), (25000, 3, 15000));
    });

    test('failed, pending, held and duplicate records add no visits', () {
      final outlook = look([
        ...visits('Neem Café', {10: 25000, 15: 25000}),
        entry('held', paise: 25000, at: '2026-11-15T10:05:00+05:30'),
        entry('failed', paise: 25000, at: '2026-11-18T10:00:00+05:30', status: EntryStatus.failed),
        entry('wait', paise: 25000, at: '2026-11-19T10:00:00+05:30', status: EntryStatus.pending),
        entry('unsure', paise: 25000, at: '2026-11-20T10:00:00+05:30', status: EntryStatus.unknown),
      ]);
      expect(outlook.ideas, isEmpty);
      expect(outlook.building.single.days, 2);
    });

    test('unnamed payees are never joined into one habit', () {
      final chosen = [
        for (final e in visits(unknownPayee, {10: 9000, 15: 9000, 20: 9000}))
          e.withDecision(category: Category.food),
      ];
      expect(look(chosen).ideas, isEmpty);
      expect(look(chosen).building, isEmpty);
    });

    test('needs such as travel, groceries and health are left out', () {
      final outlook = look([
        ...visits('Gulmohar Metro', {10: 6000, 15: 6000, 20: 6000}),
        ...visits('Fresh Grocery', {10: 60000, 15: 60000, 20: 60000}),
        ...visits('City Clinic', {10: 60000, 15: 60000, 20: 60000}),
      ]);
      expect(outlook.ideas, isEmpty);
      expect(outlook.building, isEmpty);
    });

    test('durable purchases are one-offs, even on separate days', () {
      final outlook = look(visits('Kiran Electronics', {5: 4500000, 12: 80000, 20: 120000}));
      expect(outlook.ideas, isEmpty);
      expect(outlook.building, isEmpty);
      expect(outlook.oneOffs, 3);
    });

    test('the person can say a purchase was a one-off, or that it was not', () {
      final cafe = visits('Neem Café', {10: 25000, 15: 25000, 20: 25000});
      final marked = [cafe.first.withDecision(oneOff: true), ...cafe.skip(1)];
      expect(look(marked).ideas, isEmpty);
      expect(look(marked).oneOffs, 1);

      final parts = [
        for (final e in visits('Kiran Electronics', {5: 20000, 12: 20000, 20: 20000}))
          e.withDecision(oneOff: false),
      ];
      expect(look(parts).ideas.single.merchant, 'Kiran Electronics');
    });

    test('a purchase far above the usual cost is a one-off and never sets the cap', () {
      final usual = {5: 25000, 10: 25000, 15: 25000};
      final outlook = look(visits('Neem Café', {...usual, 20: 2000000}));
      expect(outlook.oneOffs, 1);
      expect(outlook.ideas.single.costPaise, 25000);
      expect(outlook.ideas.single.visits, 3);
      // Without it there are only two ordinary days left.
      expect(look(visits('Neem Café', {5: 25000, 10: 25000, 20: 2000000})).ideas, isEmpty);
    });

    test('a projection is never more than the cap would have saved on recorded visits', () {
      final random = Random(7);
      for (var round = 0; round < 300; round++) {
        final costs = {
          for (var day = 1; day <= 3 + random.nextInt(15); day++) day: 5000 + random.nextInt(9000),
        };
        for (final plan in look(visits('Neem Café', costs)).ideas) {
          final would = costs.values.fold(0, (sum, c) => sum + max(0, c - plan.capPaise));
          expect(plan.projectedPaise, lessThanOrEqualTo(would), reason: '$costs');
        }
      }
    });

    test('the most repeated habit leads, not the biggest purchase', () {
      final ideas = look([
        ...visits('Garden Restaurant', {8: 90000, 14: 90000, 21: 90000}),
        ...visits('Chai Stall', {8: 6000, 10: 6000, 14: 6000, 21: 6000}),
      ]).ideas;
      expect(ideas.map((p) => p.merchant), ['Chai Stall', 'Garden Restaurant']);
    });

    test('habits too small to change in ₹10 steps are skipped', () {
      expect(look(visits('Chai Stall', {8: 900, 10: 900, 14: 900})).ideas, isEmpty);
    });
  });

  group('a plan', () {
    final plan = SavingsPlan(
      merchant: 'Neem Café',
      costPaise: 25000,
      capPaise: 20000,
      visits: 4,
      month: december,
      observedVisits: 4,
      basis: PlanBasis.recorded,
    );

    test('keeps its assumptions and recalculates its projection', () {
      expect(plan.projectedPaise, 20000);
      expect(plan.copyWith(visits: 2).projectedPaise, 10000);
      final restored = SavingsPlan.fromJson(plan.toJson());
      expect(restored.toJson(), plan.toJson());
      expect(restored.basis, PlanBasis.recorded);
      expect(restored.month.label, 'December 2026');
    });

    test('stops being based on history once cost or visits are typed', () {
      expect(plan.copyWith(capPaise: 15000).basis, PlanBasis.recorded);
      expect(plan.copyWith(costPaise: 26000).basis, PlanBasis.entered);
      expect(plan.copyWith(visits: 5).basis, PlanBasis.entered);
    });

    test('from an older version has a visit count nobody confirmed', () {
      final old = SavingsPlan.fromJson(plan.toJson()..remove('basis'));
      expect(old.basis, PlanBasis.unconfirmed);
      expect(old.copyWith(capPaise: 15000).basis, PlanBasis.unconfirmed);
      expect(old.copyWith(costPaise: 26000).basis, PlanBasis.unconfirmed);
      expect(old.copyWith(visits: 4).basis, PlanBasis.entered);
      final unreadable = SavingsPlan.fromJson({...plan.toJson(), 'basis': 'guess'});
      expect(unreadable.basis, PlanBasis.unconfirmed);
    });

    test('is over when its month ends in India', () {
      expect(plan.hasEnded(DateTime.parse('2026-12-31T23:59:59+05:30')), isFalse);
      expect(plan.hasEnded(DateTime.parse('2027-01-01T00:00:00+05:30')), isTrue);
    });
  });

  test('months to a goal round up and need something to put aside', () {
    expect(monthsToGoal(targetPaise: 1200000, monthlyPaise: 20000), 60);
    expect(monthsToGoal(targetPaise: 20001, monthlyPaise: 20000), 2);
    expect(monthsToGoal(targetPaise: 5000, monthlyPaise: 20000), 1);
    expect(monthsToGoal(targetPaise: 5000, monthlyPaise: 0), isNull);
  });

  group('a plan beside its own month', () {
    final november = Period.month(now);
    SavingsPlan plan({PlanBasis basis = PlanBasis.recorded, int observed = 4, Period? month}) =>
        SavingsPlan(
          merchant: 'Neem Café',
          costPaise: 25000,
          capPaise: 20000,
          visits: 4,
          month: month ?? november,
          observedVisits: observed,
          basis: basis,
        );
    Entry visit(int day, int paise, {String shop = 'Neem Café', int month = 11, int hour = 10}) =>
        entry(
          '$shop-$month-$day-$hour',
          merchant: shop,
          paise: paise,
          at: '2026-$month-${'$day'.padLeft(2, '0')}T$hour:00:00+05:30',
        );
    PlanCheck? check(List<Entry> entries, {SavingsPlan? of, DateTime? at}) =>
        checkPlan(of ?? plan(), resolve(entries), now: at ?? now);

    test('averages separate days, and leaves out other shops, months and the future', () {
      final result = check([
        visit(3, 20000),
        visit(10, 12000),
        visit(10, 11000, hour: 18),
        visit(11, 90000, shop: 'Kiran Electronics'),
        visit(30, 25000, month: 10),
        visit(28, 25000),
      ])!;
      expect((result.visits, result.averagePaise, result.oneOffs), (2, 21500, 0));
    });

    test('counts what a visit cost after a refund, and not one that was fully refunded', () {
      Entry paid(int day, int paise, String reference) =>
          entry('p$day', paise: paise, reference: reference, at: '2026-11-${day}T10:00:00+05:30');
      Entry back(int day, int paise, String reference) => entry(
        'r$day',
        paise: paise,
        reference: reference,
        kind: EntryKind.refund,
        at: '2026-11-${day}T12:00:00+05:30',
      );
      final result = check([
        paid(10, 25000, '512345678901'),
        back(10, 5000, '512345678901'),
        paid(12, 7000, '512345678902'),
        back(12, 7000, '512345678902'),
      ])!;
      expect((result.visits, result.averagePaise), (1, 20000));
    });

    test('leaves out a one-off by the same rule as a suggestion does', () {
      final result = check([visit(3, 20000), visit(4, 75001), visit(5, 20000)])!;
      expect((result.visits, result.averagePaise, result.oneOffs), (2, 20000, 1));
      final kept = check([visit(3, 20000), visit(4, 75001).withDecision(oneOff: false)])!;
      expect((kept.visits, kept.oneOffs), (2, 0));
    });

    test('has nothing to say before its month or without recorded visits behind it', () {
      final visits = [visit(3, 20000)];
      expect(check(visits, of: plan(month: december)), isNull);
      expect(check(visits, of: plan(observed: 0, basis: PlanBasis.entered)), isNull);
      expect(check(visits, of: plan(basis: PlanBasis.unconfirmed)), isNull);
      final empty = check(const [])!;
      expect((empty.visits, empty.averagePaise), (0, 0));
    });

    test('a finished month stays as it was', () {
      final later = DateTime.parse('2027-01-05T10:00:00+05:30');
      final entries = [
        visit(3, 20000),
        entry('jan', paise: 40000, at: '2027-01-02T10:00:00+05:30'),
      ];
      expect(check(entries, at: later)!.averagePaise, 20000);
    });
  });
}
