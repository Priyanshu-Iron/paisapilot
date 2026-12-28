import 'calendar.dart';
import 'entry.dart';
import 'ledger.dart';

/// The most visits a plan can hold.
const maxVisits = 100;

/// How far back a habit is looked for, in IST days including today.
const evidenceDays = 30;

/// Separate days a habit needs before a cap is suggested.
const minVisitDays = 3;

/// A purchase costing more than this many times the shop's usual one is treated as a one-off.
const _farAboveUsual = 3;

/// Spending people can usually adjust. Travel, food at home, bills, health and study are left out.
const flexibleCategories = {Category.food, Category.shopping, Category.entertainment};

/// What spending less per visit could save. An estimate about the future, never money saved.
int projectedSavings({required int costPaise, required int capPaise, required int visits}) {
  if (costPaise < 0 || capPaise < 0 || visits < 0 || visits > maxVisits) {
    throw ArgumentError('Costs and visits must be sensible, non-negative numbers.');
  }
  final less = costPaise - capPaise;
  return less > 0 ? less * visits : 0;
}

/// Whole months of putting [monthlyPaise] aside to reach a target, or null if that never happens.
int? monthsToGoal({required int targetPaise, required int monthlyPaise}) =>
    monthlyPaise <= 0 ? null : (targetPaise + monthlyPaise - 1) ~/ monthlyPaise;

/// Where a plan's cost and visit count come from.
enum PlanBasis {
  /// Worked out from visits on separate days in the ledger.
  recorded,

  /// Typed by the person as a what-if.
  entered,

  /// Saved by a version that guessed the visit count. Nobody has confirmed it.
  unconfirmed,
}

/// A cap on one habit for one future month.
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

  int get lessPerVisitPaise => costPaise > capPaise ? costPaise - capPaise : 0;

  int get projectedPaise =>
      projectedSavings(costPaise: costPaise, capPaise: capPaise, visits: visits);

  bool hasEnded(DateTime now) => !now.isBefore(month.end);

  /// The cap is always the person's choice. A new cost or visit count is no longer history, and
  /// only a visit count from the person replaces a guessed one.
  SavingsPlan copyWith({int? costPaise, int? capPaise, int? visits}) => SavingsPlan(
    merchant: merchant,
    costPaise: costPaise ?? this.costPaise,
    capPaise: capPaise ?? this.capPaise,
    visits: visits ?? this.visits,
    month: month,
    observedVisits: observedVisits,
    basis: visits != null || (costPaise != null && basis == PlanBasis.recorded)
        ? PlanBasis.entered
        : basis,
  );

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

/// What the ledger can and can't say about saving next month.
class SavingsOutlook {
  const SavingsOutlook({
    required this.ideas,
    required this.building,
    required this.oneOffs,
    required this.outlierIds,
  });

  /// Caps worth considering, most repeated habit first. Each has [minVisitDays] behind it.
  final List<SavingsPlan> ideas;

  /// Shops without enough separate days yet, closest first. These never get a cap.
  final List<({String merchant, int days})> building;

  /// Purchases left out because they look like, or were marked as, one-offs.
  final int oneOffs;

  /// Entries automatically omitted by the price check, after refunds and personal choices.
  final Set<String> outlierIds;
}

typedef _Purchase = ({Entry entry, int paise, bool? marked});

/// Looks for repeated, adjustable spending in the last [evidenceDays] days.
///
/// A visit is one IST day with a purchase that still costs something after refunds. The cost is
/// the average over those days, rounded down, so a projection can't be more than the same cap
/// would have saved on the visits it is based on.
SavingsOutlook savingsOutlook(Ledger ledger, {required DateTime now}) {
  final from = IstDay.of(now).addDays(1 - evidenceDays).start;
  final refunded = refundedBy(ledger, now);

  var oneOffs = 0;
  final outliers = <String>{};
  final shops = <String, List<_Purchase>>{};
  final unnamed = merchantKeyOf(unknownPayee);
  for (final r in ledger.all) {
    final e = r.entry;
    if (r.state != EntryState.counted ||
        !flexibleCategories.contains(r.category) ||
        e.at.isBefore(from) ||
        e.at.isAfter(now) ||
        e.merchantKey == unnamed) {
      continue;
    }
    final paise = r.contributionPaise - (refunded[e.id] ?? 0);
    if (paise <= 0) continue;
    if (r.oneOff) {
      oneOffs++;
    } else {
      shops.putIfAbsent(e.merchantKey, () => []).add((
        entry: e,
        paise: paise,
        marked: e.userOneOff,
      ));
    }
  }

  final month = Period.month(now).next;
  final ideas = <({DateTime last, SavingsPlan plan})>[];
  final building = <({String merchant, int days})>[];
  for (final purchases in shops.values) {
    final sorted = [for (final p in purchases) p.paise]..sort();
    final usual = sorted[(sorted.length - 1) ~/ 2];
    final habit = <_Purchase>[];
    for (final p in purchases) {
      if (p.marked != false && p.paise > usual * _farAboveUsual) {
        outliers.add(p.entry.id);
      } else {
        habit.add(p);
      }
    }
    final days = {for (final p in habit) IstDay.of(p.entry.at)}.length;
    final latest = habit.last.entry;
    if (days < minVisitDays) {
      building.add((merchant: latest.merchant, days: days));
      continue;
    }
    final cost = habit.fold(0, (sum, p) => sum + p.paise) ~/ days;
    final cap = _fifthLess(cost);
    if (cap == 0) continue;
    ideas.add((
      last: latest.at,
      plan: SavingsPlan(
        merchant: latest.merchant,
        costPaise: cost,
        capPaise: cap,
        visits: days,
        month: month,
        observedVisits: days,
        basis: PlanBasis.recorded,
      ),
    ));
  }
  ideas.sort((a, b) {
    final often = b.plan.observedVisits.compareTo(a.plan.observedVisits);
    if (often != 0) return often;
    final recent = b.last.compareTo(a.last);
    return recent != 0 ? recent : b.plan.projectedPaise.compareTo(a.plan.projectedPaise);
  });
  building.sort((a, b) {
    final closest = b.days.compareTo(a.days);
    return closest != 0 ? closest : a.merchant.compareTo(b.merchant);
  });
  return SavingsOutlook(
    ideas: [for (final i in ideas) i.plan],
    building: building,
    oneOffs: oneOffs + outliers.length,
    outlierIds: Set.unmodifiable(outliers),
  );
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

/// The visits recorded in a plan's own month, to set beside its cap and the cost it started from.
///
/// It says what was recorded. It can't say why that changed, or that anything was saved.
class PlanCheck {
  const PlanCheck({required this.visits, required this.averagePaise, required this.oneOffs});

  /// IST days with a purchase that still costs something after refunds.
  final int visits;

  /// Per visit, rounded down as in [SavingsPlan.costPaise]. Zero without visits.
  final int averagePaise;

  /// Purchases left out by the same rules as in [savingsOutlook].
  final int oneOffs;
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
  var oneOffs = 0;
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
    if (r.oneOff || (e.userOneOff != false && paise > plan.costPaise * _farAboveUsual)) {
      oneOffs++;
    } else {
      days.add(IstDay.of(e.at));
      spent += paise;
    }
  }
  return PlanCheck(
    visits: days.length,
    averagePaise: days.isEmpty ? 0 : spent ~/ days.length,
    oneOffs: oneOffs,
  );
}

/// A fifth less, rounded down to a whole ₹10.
int _fifthLess(int paise) => paise * 4 ~/ 5 ~/ 1000 * 1000;
