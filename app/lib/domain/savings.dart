import 'calendar.dart';
import 'entry.dart';
import 'ledger.dart';

const _maxVisits = 100;
const _lookback = Duration(days: 30);

/// An assumption the person can change, not something read from their history.
const assumedVisits = 4;

/// Spending people can usually adjust. Travel, food at home, bills, health and study are left out.
const _flexible = {Category.food, Category.shopping, Category.entertainment};

/// What spending less per visit could save. An estimate about the future, never money saved.
int projectedSavings({required int costPaise, required int capPaise, required int visits}) {
  if (costPaise < 0 || capPaise < 0 || visits < 0 || visits > _maxVisits) {
    throw ArgumentError('Costs and visits must be sensible, non-negative numbers.');
  }
  final less = costPaise - capPaise;
  return less > 0 ? less * visits : 0;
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
  });

  factory SavingsPlan.fromJson(Map<String, dynamic> json) => SavingsPlan(
    merchant: json['merchant'] as String,
    costPaise: json['cost_paise'] as int,
    capPaise: json['cap_paise'] as int,
    visits: json['visits'] as int,
    month: Period.month(DateTime.parse('${json['month']}-01T00:00:00+05:30')),
    observedVisits: json['observed_visits'] as int,
  );

  final String merchant;

  /// The most recent recorded cost.
  final int costPaise;
  final int capPaise;
  final int visits;
  final Period month;

  /// Recorded visits behind the suggestion, so the person can judge how solid it is.
  final int observedVisits;

  int get lessPerVisitPaise => costPaise > capPaise ? costPaise - capPaise : 0;

  int get projectedPaise =>
      projectedSavings(costPaise: costPaise, capPaise: capPaise, visits: visits);

  SavingsPlan copyWith({int? costPaise, int? capPaise, int? visits}) => SavingsPlan(
    merchant: merchant,
    costPaise: costPaise ?? this.costPaise,
    capPaise: capPaise ?? this.capPaise,
    visits: visits ?? this.visits,
    month: month,
    observedVisits: observedVisits,
  );

  Map<String, dynamic> toJson() => {
    'merchant': merchant,
    'cost_paise': costPaise,
    'cap_paise': capPaise,
    'visits': visits,
    'month': IstDay.of(month.start).toString().substring(0, 7),
    'observed_visits': observedVisits,
  };
}

/// Changes worth considering next month, most actionable first.
///
/// Ranked by how often the habit was recorded, then how recent it is, then the projection.
/// A repeated ₹60 chai is easier to act on than one large dinner.
List<SavingsPlan> suggestWhatIfs(Ledger ledger, {required DateTime now}) {
  final visits = <String, List<Entry>>{};
  for (final r in ledger.all) {
    final recent = !r.entry.at.isAfter(now) && now.difference(r.entry.at) <= _lookback;
    if (r.state == EntryState.counted && recent && _flexible.contains(r.category)) {
      visits.putIfAbsent(r.entry.merchantKey, () => []).add(r.entry);
    }
  }
  final month = Period.month(now).next;
  final ranked =
      [
        for (final entries in visits.values)
          (
            last: entries.last.at,
            plan: SavingsPlan(
              merchant: entries.last.merchant,
              costPaise: entries.last.amountPaise,
              capPaise: _fifthLess(entries.last.amountPaise),
              visits: assumedVisits,
              month: month,
              observedVisits: entries.length,
            ),
          ),
      ].where((s) => s.plan.capPaise > 0).toList()..sort((a, b) {
        final often = b.plan.observedVisits.compareTo(a.plan.observedVisits);
        if (often != 0) return often;
        final recent = b.last.compareTo(a.last);
        return recent != 0 ? recent : b.plan.projectedPaise.compareTo(a.plan.projectedPaise);
      });
  return [for (final s in ranked) s.plan];
}

/// A fifth less, rounded down to a whole ₹10.
int _fifthLess(int paise) => paise * 4 ~/ 5 ~/ 1000 * 1000;
