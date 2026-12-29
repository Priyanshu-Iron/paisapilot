import 'calendar.dart';
import 'entry.dart';
import 'ledger.dart';
import 'payment_filter.dart';

enum Span { week, month }

/// How a category changed from the period before. The codes are in `shared/strategies.json`.
enum Trend {
  up('up'),
  down('down'),
  same('same'),

  /// There is nothing to compare it with.
  fresh('new');

  const Trend(this.code);
  final String code;
}

/// A part of the spending and the payments in it, newest first.
typedef Slice = ({String name, int paise, List<ResolvedEntry> items});
typedef CategorySlice = ({
  Category category,
  int paise,
  Trend trend,

  /// In the period before, or as many days of it. Null if it can't be compared.
  int? beforePaise,
  List<ResolvedEntry> items,
});

/// Where the money went in one week or month, worked out from the ledger on this device.
class Insights {
  Insights._({
    required this.period,
    required this.soFar,
    required this.hasEarlier,
    required this.totalPaise,
    required this.beforePaise,
    required this.byApp,
    required this.byCategory,
    required this.places,
    required this.trend,
    required this.riser,
    required this.smallRepeat,
  });

  /// [back] is how many periods before the one with [now] in it. With [category] or [paidVia],
  /// only that part of the spending, in every period.
  factory Insights.of(
    Ledger ledger,
    Span span, {
    required DateTime now,
    int back = 0,
    Category? category,
    String? paidVia,
  }) {
    final filter = PaymentFilter(category: category, paidVia: paidVia);
    Period periodAt(int back) {
      var period = span == Span.week ? Period.week(now) : Period.month(now);
      for (var i = 0; i < back; i++) {
        period = period.previous;
      }
      return period;
    }

    final everything = [
      for (final r in ledger.all)
        if (r.contributionPaise != 0) r,
    ];
    final counted = everything.where((r) => filter.matches(ledger, r)).toList();
    final period = periodAt(back);
    final before = period.previous;
    final soFar = period.contains(now);
    // Half a month can only be compared with half a month.
    final beforeEnd = soFar
        ? before.start.add(IstDay.of(now).addDays(1).start.difference(period.start))
        : before.end;
    // When recording began doesn't depend on the filter.
    final oldest = everything.isEmpty ? null : IstDay.of(everything.first.entry.at);
    // If recording began later than this, a low total only means that some of it is missing.
    final comparable =
        oldest != null && oldest.compareTo(IstDay.of(before.start).addDays(_lateStartDays)) <= 0;

    final apps = _Groups<String>();
    final categories = _Groups<Category>();
    final places = _Groups<String>();
    final earlier = <Category, int>{};
    var total = 0;
    var totalBefore = 0;
    for (final r in counted) {
      final at = r.entry.at;
      final paise = r.contributionPaise;
      if (period.contains(at)) {
        total += paise;
        final paid = ledger.paidWith(r);
        apps.add(paid.paidVia, r);
        categories.add(r.category!, r);
        if (paid.merchant != unknownPayee) places.add(paid.merchantKey, r);
      } else if (comparable && before.contains(at) && at.isBefore(beforeEnd)) {
        totalBefore += paise;
        earlier.update(r.category!, (v) => v + paise, ifAbsent: () => paise);
      }
    }

    Trend trendOf(Category category, int paise) {
      final was = earlier[category] ?? 0;
      if (!comparable || was <= 0) return Trend.fresh;
      // Changes under a tenth are noise.
      if (paise * 10 >= was * 11) return Trend.up;
      return paise * 10 <= was * 9 ? Trend.down : Trend.same;
    }

    final byCategory = [
      for (final (category, paise, items) in categories.largestFirst)
        (
          category: category,
          paise: paise,
          trend: trendOf(category, paise),
          beforePaise: comparable ? earlier[category] ?? 0 : null,
          items: items,
        ),
    ];
    ({Category category, int morePaise})? riser;
    for (final slice in byCategory) {
      final more = slice.paise - (earlier[slice.category] ?? 0);
      if (slice.trend == Trend.up && more > (riser?.morePaise ?? 0)) {
        riser = (category: slice.category, morePaise: more);
      }
    }

    final shownFrom = back - back % _columns;
    return Insights._(
      period: period,
      soFar: soFar,
      hasEarlier: oldest != null && oldest.start.isBefore(period.start),
      totalPaise: total,
      beforePaise: comparable ? totalBefore : null,
      byApp: [
        for (final (name, paise, items) in apps.largestFirst)
          (name: name, paise: paise, items: items),
      ],
      byCategory: byCategory,
      places: [
        for (final (_, paise, items) in places.largestFirst)
          (name: items.first.entry.merchant, paise: paise, items: items),
      ],
      trend: [
        for (var i = _columns - 1; i >= 0; i--)
          switch (periodAt(shownFrom + i)) {
            final p => (
              period: p,
              back: shownFrom + i,
              paise: counted
                  .where((r) => p.contains(r.entry.at))
                  .fold(0, (sum, r) => sum + r.contributionPaise),
            ),
          },
      ],
      riser: riser,
      smallRepeat: span == Span.month ? _smallRepeat(places.largestFirst) : null,
    );
  }

  /// The place with the most spent in small payments, if any place has enough of them.
  static Slice? _smallRepeat(List<(String, int, List<ResolvedEntry>)> places) {
    Slice? most;
    for (final (_, _, items) in places) {
      final back = <String, int>{};
      for (final r in items) {
        if (r.contributionPaise < 0) {
          back.update(
            r.relatedId!,
            (paise) => paise - r.contributionPaise,
            ifAbsent: () => -r.contributionPaise,
          );
        }
      }
      final small = [
        for (final r in items)
          if (r.contributionPaise > (back[r.entry.id] ?? 0) && r.contributionPaise <= smallPaise) r,
      ];
      if (small.length < _repeats) continue;
      final paise = small.fold(0, (sum, r) => sum + r.contributionPaise - (back[r.entry.id] ?? 0));
      if (paise > (most?.paise ?? 0)) {
        most = (name: items.first.entry.merchant, paise: paise, items: small);
      }
    }
    return most;
  }

  /// What a payment can cost and still be easy to forget.
  static const smallPaise = 10000;
  static const _repeats = 3;

  static const _columns = 6;
  static const _lateStartDays = 3;

  final Period period;

  /// Whether [period] is still running.
  final bool soFar;

  /// Whether anything was recorded before [period].
  final bool hasEarlier;
  final int totalPaise;

  /// The period before, or as many days of it as this one has had. Null if it can't be compared.
  final int? beforePaise;

  /// These hold only what is above zero, largest first.
  final List<Slice> byApp;
  final List<CategorySlice> byCategory;
  final List<Slice> places;

  /// Six periods, oldest first. One of them is [period].
  final List<({Period period, int back, int paise})> trend;

  /// The category that grew the most, if one did.
  final ({Category category, int morePaise})? riser;

  /// Three or more payments of [smallPaise] or less at one place in a month, after refunds.
  final Slice? smallRepeat;
}

class _Groups<K> {
  final _all = <K, (int, List<ResolvedEntry>)>{};

  void add(K key, ResolvedEntry item) {
    final (paise, items) = _all[key] ?? (0, const <ResolvedEntry>[]);
    // The ledger is oldest first.
    _all[key] = (paise + item.contributionPaise, [item, ...items]);
  }

  /// Without what was all paid back.
  List<(K, int, List<ResolvedEntry>)> get largestFirst => [
    for (final MapEntry(:key, value: (paise, items)) in _all.entries)
      if (paise > 0) (key, paise, items),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
}
