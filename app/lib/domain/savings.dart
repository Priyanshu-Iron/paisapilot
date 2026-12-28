import 'calendar.dart';
import 'entry.dart';
import 'ledger.dart';

/// How far back Ask your money looks for places that repeat, in IST days including today.
const evidenceDays = 30;

/// Separate days a place needs before it counts as one that repeats.
const minVisitDays = 3;

/// A purchase costing more than this many times the shop's usual one is treated as a one-off.
const _farAboveUsual = 3;

/// Spending people can usually adjust. Travel, food at home, bills, health and study are left out.
const flexibleCategories = {Category.food, Category.shopping, Category.entertainment};

/// Where a plan's cost and visit count come from.
enum PlanBasis {
  /// Worked out from visits on separate days in the ledger.
  recorded,

  /// Typed by the person as a what-if.
  entered,

  /// Saved by a version that guessed the visit count. Nobody has confirmed it.
  unconfirmed,
}

/// A cap on one habit for one month, set before weekly plans replaced them. No new ones are made.
class SavingsPlan {
  const SavingsPlan({
    required this.merchant,
    required this.costPaise,
    required this.capPaise,
    required this.visits,
    required this.month,
    this.observedVisits = 0,
    this.basis = PlanBasis.entered,
  });

  factory SavingsPlan.fromJson(Map<String, dynamic> json) => SavingsPlan(
    merchant: json['merchant'] as String,
    costPaise: json['cost_paise'] as int,
    capPaise: json['cap_paise'] as int,
    visits: json['visits'] as int,
    month: Period.month(DateTime.parse('${json['month']}-01T00:00:00+05:30')),
    observedVisits: json['observed_visits'] as int,
    basis: PlanBasis.values.asNameMap()[json['basis']] ?? PlanBasis.unconfirmed,
  );

  final String merchant;

  /// Average recorded cost of a visit after refunds, or what the person typed.
  final int costPaise;
  final int capPaise;
  final int visits;
  final Period month;

  /// Separate days with a recorded visit behind the suggestion.
  final int observedVisits;
  final PlanBasis basis;

  Map<String, dynamic> toJson() => {
    'merchant': merchant,
    'cost_paise': costPaise,
    'cap_paise': capPaise,
    'visits': visits,
    'month': IstDay.of(month.start).toString().substring(0, 7),
    'observed_visits': observedVisits,
    'basis': basis.name,
  };
}

/// Purchases in the last [evidenceDays] days that cost far more than usual at their place, after
/// refunds. They are left out as one-offs unless the person says otherwise.
Set<String> costlyOneOffs(Ledger ledger, {required DateTime now}) {
  final from = IstDay.of(now).addDays(1 - evidenceDays).start;
  final refunded = refundedBy(ledger, now);
  final unnamed = merchantKeyOf(unknownPayee);
  final places = <String, List<({Entry entry, int paise})>>{};
  for (final r in ledger.all) {
    final e = r.entry;
    if (r.state != EntryState.counted ||
        r.oneOff ||
        !flexibleCategories.contains(r.category) ||
        e.at.isBefore(from) ||
        e.at.isAfter(now) ||
        e.merchantKey == unnamed) {
      continue;
    }
    final paise = r.contributionPaise - (refunded[e.id] ?? 0);
    if (paise > 0) (places[e.merchantKey] ??= []).add((entry: e, paise: paise));
  }
  return {
    for (final purchases in places.values)
      if ([for (final p in purchases) p.paise]..sort() case final sorted)
        for (final p in purchases)
          if (p.entry.userOneOff == null &&
              p.paise > sorted[(sorted.length - 1) ~/ 2] * _farAboveUsual)
            p.entry.id,
  };
}

/// What has come back by [now] for each purchase, by its ID.
Map<String, int> refundedBy(Ledger ledger, DateTime now) {
  final refunded = <String, int>{};
  for (final r in ledger.all) {
    if (r.state == EntryState.refunded && !r.entry.at.isAfter(now)) {
      refunded.update(
        r.relatedId!,
        (paise) => paise - r.contributionPaise,
        ifAbsent: () => -r.contributionPaise,
      );
    }
  }
  return refunded;
}

/// What was recorded in an old cap's own month, one-offs left out.
class PlanCheck {
  const PlanCheck({required this.visits, required this.totalPaise});

  /// IST days with a purchase that still costs something after refunds.
  final int visits;

  /// Everything those visits cost.
  final int totalPaise;
}

/// Null before the plan's month starts, and for a plan that isn't based on recorded visits.
PlanCheck? checkPlan(SavingsPlan plan, Ledger ledger, {required DateTime now}) {
  if (plan.observedVisits == 0 ||
      plan.basis == PlanBasis.unconfirmed ||
      now.isBefore(plan.month.start)) {
    return null;
  }
  final refunded = refundedBy(ledger, now);
  final shop = merchantKeyOf(plan.merchant);
  final days = <IstDay>{};
  var spent = 0;
  for (final r in ledger.all) {
    final e = r.entry;
    if (r.state != EntryState.counted ||
        e.merchantKey != shop ||
        !plan.month.contains(e.at) ||
        e.at.isAfter(now)) {
      continue;
    }
    final paise = r.contributionPaise - (refunded[e.id] ?? 0);
    if (paise <= 0) continue;
    if (r.oneOff || (e.userOneOff != false && paise > plan.costPaise * _farAboveUsual)) continue;
    days.add(IstDay.of(e.at));
    spent += paise;
  }
  return PlanCheck(visits: days.length, totalPaise: spent);
}
