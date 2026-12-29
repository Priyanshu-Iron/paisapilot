import 'calendar.dart';
import 'entry.dart';
import 'ledger.dart';

/// Which payments to show. Every part that is set has to fit, and nothing here changes a total:
/// a filtered sum is only the sum of [ResolvedEntry.contributionPaise] over what is left.
class PaymentFilter {
  const PaymentFilter({this.days, this.category, this.paidVia});

  /// The first and the last day, both included.
  final (IstDay, IstDay)? days;

  /// What the ledger counts a payment under. One that isn't confirmed has none yet.
  final Category? category;

  /// A name from [Entry.paidVia]. Who reported a payment is something else, and isn't in here.
  final String? paidVia;

  bool get isEmpty => days == null && category == null && paidVia == null;

  /// Each argument is a function, so that a part can also be taken off.
  PaymentFilter copyWith({
    (IstDay, IstDay)? Function()? days,
    Category? Function()? category,
    String? Function()? paidVia,
  }) => PaymentFilter(
    days: days == null ? this.days : days(),
    category: category == null ? this.category : category(),
    paidVia: paidVia == null ? this.paidVia : paidVia(),
  );

  bool matches(Ledger ledger, ResolvedEntry r) {
    if (category != null && r.category != category) return false;
    if (paidVia != null && ledger.paidWith(r).paidVia != paidVia) return false;
    final (first, last) = days ?? (null, null);
    if (first == null || last == null) return true;
    final day = IstDay.of(r.entry.at);
    return day.compareTo(first) >= 0 && day.compareTo(last) <= 0;
  }
}
