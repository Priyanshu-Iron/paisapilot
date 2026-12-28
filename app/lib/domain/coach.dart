import 'calendar.dart';
import 'entry.dart';
import 'goal.dart';
import 'insights.dart';
import 'ledger.dart';
import 'savings.dart';

/// The only things that can be asked. There is no box to type in.
enum MoneyQuestion {
  start('Where should I start?'),
  changed('What went up?'),
  repeats('What keeps coming back?'),
  goal('What could help my goal?'),

  /// About how the app counts, so it is only ever answered here.
  total('How is my total worked out?');

  const MoneyQuestion(this.label);
  final String label;

  bool get goesOut => this != total;
}

/// Some money and the payments behind it, newest first.
typedef Part = ({int paise, List<ResolvedEntry> items});

/// One category the person is open to changing, in exact amounts.
class OpenCategory {
  const OpenCategory({
    required this.category,
    required this.paise,
    required this.beforePaise,
    required this.trend,
    required this.repeatingPaise,
    required this.repeatPlaces,
    required this.oneOffPaise,
    required this.items,
    required this.idea,
  });

  final Category category;

  /// After refunds.
  final int paise;

  /// See [CategorySlice.beforePaise].
  final int? beforePaise;
  final Trend trend;
  int get morePaise => paise - (beforePaise ?? paise);

  /// Spent at places with payments on [minVisitDays] or more days, without one-offs. Never more
  /// than [paise].
  final int repeatingPaise;

  /// Those places, most spent first.
  final List<String> repeatPlaces;
  final int oneOffPaise;
  final List<ResolvedEntry> items;

  /// What a lower cap at one of its places could come to next month, if there is enough history.
  final SavingsPlan? idea;
}

/// What the ledger says about one week or month, for Ask your money. All of it is worked out on
/// this device, from the same counted entries as [Insights].
class MoneyPicture {
  MoneyPicture._({
    required this.seen,
    required this.open,
    required this.leftAlone,
    required this.fixed,
    required this.unsorted,
    required this.waiting,
    required this.refunded,
    required this.notSpending,
    required this.goal,
    required this.sharedPaise,
  });

  /// [leaveAlone] are categories the person doesn't want to change. [canChange] says which ones
  /// anyone could.
  factory MoneyPicture.of(
    Ledger ledger,
    Insights seen, {
    required DateTime now,
    required bool Function(Category category) canChange,
    Set<Category> leaveAlone = const {},
    SavingsGoal? goal,
  }) {
    // An older month is judged by what was known when it ended.
    final until = seen.soFar ? now : seen.period.end.subtract(const Duration(microseconds: 1));
    final outlook = savingsOutlook(ledger, now: until);
    final from = IstDay.of(until).addDays(1 - evidenceDays).start;
    final refunds = refundedBy(ledger, until);

    int left(ResolvedEntry r) => r.contributionPaise - (refunds[r.entry.id] ?? 0);
    bool bought(ResolvedEntry r) =>
        r.state == EntryState.counted && !r.entry.at.isAfter(until) && left(r) > 0;
    bool oneOff(ResolvedEntry r) => r.oneOff || outlook.outlierIds.contains(r.entry.id);

    final days = <String, Set<IstDay>>{};
    for (final r in ledger.all) {
      if (bought(r) &&
          !oneOff(r) &&
          !r.entry.at.isBefore(from) &&
          r.entry.merchant != unknownPayee) {
        (days[r.entry.merchantKey] ??= {}).add(IstDay.of(r.entry.at));
      }
    }

    final open = <OpenCategory>[];
    final alone = <Category>[];
    var fixed = const <CategorySlice>[];
    var unsorted = const <CategorySlice>[];
    for (final slice in seen.byCategory) {
      if (slice.category == Category.uncategorised) {
        unsorted = [slice];
      } else if (!canChange(slice.category) || leaveAlone.contains(slice.category)) {
        fixed = [...fixed, slice];
      } else {
        final places = <String, ({String name, int paise})>{};
        var once = 0;
        for (final r in slice.items.where(bought)) {
          if (oneOff(r)) {
            once += left(r);
          } else if ((days[r.entry.merchantKey]?.length ?? 0) >= minVisitDays) {
            places.update(
              r.entry.merchantKey,
              (p) => (name: p.name, paise: p.paise + left(r)),
              ifAbsent: () => (name: r.entry.merchant, paise: left(r)),
            );
          }
        }
        final most = places.values.toList()..sort((a, b) => b.paise.compareTo(a.paise));
        final here = {for (final r in slice.items) r.entry.merchantKey};
        open.add(
          OpenCategory(
            category: slice.category,
            paise: slice.paise,
            beforePaise: slice.beforePaise,
            trend: slice.trend,
            repeatingPaise: _atMost(slice.paise, most.fold(0, (sum, p) => sum + p.paise)),
            repeatPlaces: [for (final p in most) p.name],
            oneOffPaise: _atMost(slice.paise, once),
            items: slice.items,
            // A cap is for next month, so it only follows from now.
            idea: seen.soFar
                ? outlook.ideas.where((i) => here.contains(merchantKeyOf(i.merchant))).firstOrNull
                : null,
          ),
        );
      }
    }
    for (final category in Category.values) {
      if (leaveAlone.contains(category) && canChange(category)) alone.add(category);
    }

    final here = ledger.all.where((r) => seen.period.contains(r.entry.at)).toList().reversed;
    Part sum(Iterable<ResolvedEntry> items, int Function(ResolvedEntry) paise) =>
        (paise: items.fold(0, (sum, r) => sum + paise(r)), items: items.toList());
    Part slices(List<CategorySlice> all) =>
        (paise: all.fold(0, (sum, s) => sum + s.paise), items: [for (final s in all) ...s.items]);
    return MoneyPicture._(
      seen: seen,
      open: open,
      leftAlone: alone,
      fixed: slices(fixed),
      unsorted: slices(unsorted),
      waiting: sum(here.where((r) => r.state == EntryState.held), (r) => r.entry.amountPaise),
      refunded: sum(here.where((r) => r.state == EntryState.refunded), (r) => -r.contributionPaise),
      notSpending: sum(
        here.where((r) => r.state == EntryState.notSpending),
        (r) => r.entry.amountPaise,
      ),
      goal: goal,
      sharedPaise: seen.byCategory.fold(0, (sum, s) => sum + s.paise),
    );
  }

  static int _atMost(int most, int paise) => paise < most ? paise : most;

  final Insights seen;

  /// Largest first.
  final List<OpenCategory> open;

  /// What the person asked to leave alone, even if nothing was spent on it.
  final List<Category> leftAlone;

  /// Everything that isn't up for change: bills, health, study, the rest, and [leftAlone].
  final Part fixed;
  final Part unsorted;

  /// Waiting in Review and in no total. Money back can be among them, so the total can turn out
  /// lower as well as higher.
  final Part waiting;

  /// Already taken off.
  final Part refunded;

  /// Transfers, top-ups and money received. In no total.
  final Part notSpending;
  final SavingsGoal? goal;

  /// What shares are a part of: every category above zero.
  final int sharedPaise;
  int get grossPaise => seen.totalPaise + refunded.paise;

  /// The payments behind a code from an answer, with their sum. A goal has none.
  Part? partFor(String code) {
    for (final c in open) {
      if (c.category.name == code) return (paise: c.paise, items: c.items);
    }
    return switch (code) {
      'fixed' => fixed,
      'unsorted' => unsorted,
      'waiting' => waiting,
      'refunded' => refunded,
      _ => null,
    };
  }
}
