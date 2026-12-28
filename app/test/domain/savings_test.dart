import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/savings.dart';

import 'ledger_test.dart' show entry, now, resolve;

final december = Period.month(now).next;

void main() {
  group('a purchase far above the usual', () {
    /// One purchase on each November day, at 10:00 IST.
    List<Entry> bought(String merchant, Map<int, int> paiseByDay) => [
      for (final MapEntry(key: day, value: paise) in paiseByDay.entries)
        entry(
          '$merchant-$day',
          merchant: merchant,
          paise: paise,
          at: '2026-11-${day.toString().padLeft(2, '0')}T10:00:00+05:30',
        ),
    ];
    Set<String> costly(List<Entry> entries, {DateTime? at}) =>
        costlyOneOffs(resolve(entries), now: at ?? now);
    final usual = {5: 25000, 10: 25000, 15: 25000};

    test('is a one-off, unless the person says it isn’t', () {
      final all = bought('Neem Café', {...usual, 20: 75001});
      expect(costly(all), {'Neem Café-20'});
      expect(costly(bought('Neem Café', {...usual, 20: 75000})), isEmpty);
      expect(costly([...all.take(3), all.last.withDecision(oneOff: false)]), isEmpty);
    });

    test('is judged after refunds', () {
      final all = [
        ...bought('Neem Café', usual),
        entry('big', paise: 90000, at: '2026-11-19T10:00:00+05:30', reference: '123456'),
        entry(
          'back',
          paise: 20000,
          at: '2026-11-20T10:00:00+05:30',
          kind: EntryKind.refund,
          reference: '123456',
        ),
      ];
      expect(costly(all.sublist(0, 4)), {'big'});
      expect(costly(all), isEmpty);
    });

    test('is only looked for in the last 30 days of spending people can adjust', () {
      final all = bought('Neem Café', {...usual, 20: 90000});
      expect(costly(all, at: DateTime.parse('2026-12-19T23:00:00+05:30')), isEmpty);
      expect(costly(all, at: DateTime.parse('2026-11-19T23:00:00+05:30')), isEmpty);
      expect(costly(bought('Gulmohar Metro', {...usual, 20: 90000})), isEmpty);
      expect(costly(bought(unknownPayee, {...usual, 20: 90000})), isEmpty);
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

    test('is still read and written as it was', () {
      final restored = SavingsPlan.fromJson(plan.toJson());
      expect(restored.toJson(), plan.toJson());
      expect(restored.basis, PlanBasis.recorded);
      expect(restored.month.label, 'December 2026');
    });

    test('from an older version has a visit count nobody confirmed', () {
      final old = SavingsPlan.fromJson(plan.toJson()..remove('basis'));
      expect(old.basis, PlanBasis.unconfirmed);
      final unreadable = SavingsPlan.fromJson({...plan.toJson(), 'basis': 'guess'});
      expect(unreadable.basis, PlanBasis.unconfirmed);
    });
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

    test('counts separate days, and leaves out other shops, months and the future', () {
      final result = check([
        visit(3, 20000),
        visit(10, 12000),
        visit(10, 11000, hour: 18),
        visit(11, 90000, shop: 'Kiran Electronics'),
        visit(30, 25000, month: 10),
        visit(28, 25000),
      ])!;
      expect((result.visits, result.totalPaise), (2, 43000));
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
      expect((result.visits, result.totalPaise), (1, 20000));
    });

    test('leaves out a one-off', () {
      final result = check([visit(3, 20000), visit(4, 75001), visit(5, 20000)])!;
      expect((result.visits, result.totalPaise), (2, 40000));
      final kept = check([visit(3, 20000), visit(4, 75001).withDecision(oneOff: false)])!;
      expect((kept.visits, kept.totalPaise), (2, 95001));
    });

    test('has nothing to say before its month or without recorded visits behind it', () {
      final visits = [visit(3, 20000)];
      expect(check(visits, of: plan(month: december)), isNull);
      expect(check(visits, of: plan(observed: 0, basis: PlanBasis.entered)), isNull);
      expect(check(visits, of: plan(basis: PlanBasis.unconfirmed)), isNull);
      final empty = check(const [])!;
      expect((empty.visits, empty.totalPaise), (0, 0));
    });

    test('a finished month stays as it was', () {
      final later = DateTime.parse('2027-01-05T10:00:00+05:30');
      final entries = [
        visit(3, 20000),
        entry('jan', paise: 40000, at: '2027-01-02T10:00:00+05:30'),
      ];
      expect(check(entries, at: later)!.totalPaise, 20000);
    });
  });
}
