import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/insights.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/payment_filter.dart';

import '../shared.dart';
import 'insights_test.dart' show now, paid, rules;

void main() {
  final ledger = Ledger.resolve(
    [
      paid('11-28', 'Neem Cafe', 100),
      paid('12-02', 'Neem Cafe', 412),
      paid('12-03', 'Neem Cafe', 88, via: PaymentPlatform.googlePay),
      paid('12-10', 'Gulmohar Books', 300, via: PaymentPlatform.unknown),
      paid('12-11', 'Reed Mart', 200, reference: '900000000001'),
      // The refund doesn't say which app. It belongs with the purchase.
      paid(
        '12-12',
        'Reed Mart',
        50,
        via: PaymentPlatform.unknown,
        kind: EntryKind.refund,
        reference: '900000000001',
      ),
      paid(
        '12-13',
        'Asha Reed',
        70,
        via: PaymentPlatform.otherUpi,
        app: 'Fern Pay',
        kind: EntryKind.unknown,
      ),
      paid('12-14', 'Asha Reed', 900, kind: EntryKind.income),
    ],
    rules: rules,
    hints: hints,
  );
  int total(PaymentFilter filter) => ledger.all
      .where((r) => filter.matches(ledger, r))
      .fold(0, (sum, r) => sum + r.contributionPaise);
  IstDay day(int month, int day) => IstDay.tryDate(2026, month, day)!;

  test('an empty filter keeps everything', () {
    expect(const PaymentFilter().isEmpty, isTrue);
    expect(ledger.all.every((r) => const PaymentFilter().matches(ledger, r)), isTrue);
  });

  test('each part narrows the list, and they work together', () {
    expect(total(const PaymentFilter(category: Category.food)), 60000);
    expect(total(const PaymentFilter(paidVia: 'PhonePe')), 66200);
    expect(total(const PaymentFilter(category: Category.food, paidVia: 'PhonePe')), 51200);
    final december = PaymentFilter(days: (day(12, 1), day(12, 31)));
    expect(total(december), 95000);
    expect(total(december.copyWith(category: () => Category.food)), 50000);
    expect(
      total(december.copyWith(category: () => Category.food, paidVia: () => 'Google Pay')),
      8800,
    );
    expect(december.copyWith(days: () => null).isEmpty, isTrue);
  });

  test('both ends of the dates count', () {
    expect(total(PaymentFilter(days: (day(12, 2), day(12, 3)))), 50000);
    expect(total(PaymentFilter(days: (day(12, 3), day(12, 3)))), 8800);
  });

  test('a refund goes with what it was for, in the category and in the app', () {
    expect(total(const PaymentFilter(category: Category.shopping)), 15000);
    // Only the books. The refund's own app isn't known, but the purchase's is.
    expect(total(PaymentFilter(paidVia: PaymentPlatform.unknown.label)), 30000);
  });

  test('what isn’t confirmed has no category yet, so none of them shows it', () {
    for (final category in Category.values) {
      expect(
        ledger.all
            .where((r) => PaymentFilter(category: category).matches(ledger, r))
            .any((r) => r.review == ReviewReason.unclearType),
        isFalse,
      );
    }
  });

  test('the parts of a filtered month add up to it, and to the whole month', () {
    final all = Insights.of(ledger, Span.month, now: now);
    expect(all.totalPaise, ledger.summary(all.period).netPaise);
    var byCategory = 0;
    for (final category in {for (final r in ledger.all) ?r.category}) {
      final seen = Insights.of(ledger, Span.month, now: now, category: category);
      byCategory += seen.totalPaise;
      expect(seen.byCategory.map((slice) => slice.category), [category]);
      expect(seen.byApp.fold(0, (sum, slice) => sum + slice.paise), seen.totalPaise);
      expect(seen.trend.last.paise, seen.totalPaise);
    }
    expect(byCategory, all.totalPaise);
    var byApp = 0;
    for (final app in {for (final slice in all.byApp) slice.name}) {
      final seen = Insights.of(ledger, Span.month, now: now, paidVia: app);
      byApp += seen.totalPaise;
      expect(seen.byApp.single.name, app);
    }
    expect(byApp, all.totalPaise);
    final both = Insights.of(
      ledger,
      Span.month,
      now: now,
      category: Category.food,
      paidVia: 'Google Pay',
    );
    expect((both.totalPaise, both.trend.last.paise), (8800, 8800));
    expect(both.hasEarlier, isTrue, reason: 'the arrows still go as far back');
  });

  test('without a filter the columns are the ledger’s own totals', () {
    final seen = Insights.of(ledger, Span.month, now: now);
    for (final column in seen.trend) {
      expect(column.paise, ledger.summary(column.period).netPaise);
    }
  });
}
