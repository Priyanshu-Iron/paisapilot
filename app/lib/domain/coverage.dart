import 'calendar.dart';
import 'entry.dart';
import 'ledger.dart';

typedef Tally = ({int count, int paise});

/// Where a day's recorded payments came from.
class Coverage {
  const Coverage({required this.bySource, required this.held});

  /// Only sources with a payment. Adds up to the day's spending, so a refund takes money off.
  final Map<EntrySource, Tally> bySource;

  /// Waiting in Review, and in no total yet.
  final Tally held;

  Tally get total => bySource.values.fold(_none, _add);
}

const Tally _none = (count: 0, paise: 0);
Tally _add(Tally a, Tally b) => (count: a.count + b.count, paise: a.paise + b.paise);

Coverage coverageOf(Ledger ledger, IstDay day) {
  final bySource = <EntrySource, Tally>{};
  var held = _none;
  for (final r in ledger.all) {
    if (IstDay.of(r.entry.at) != day) continue;
    switch (r.state) {
      case EntryState.counted || EntryState.refunded:
        final one = (count: 1, paise: r.contributionPaise);
        bySource.update(r.entry.source, (sum) => _add(sum, one), ifAbsent: () => one);
      case EntryState.held:
        held = _add(held, (count: 1, paise: r.entry.amountPaise));
      case EntryState.merged ||
          EntryState.duplicate ||
          EntryState.pending ||
          EntryState.failed ||
          EntryState.notSpending:
    }
  }
  return Coverage(bySource: bySource, held: held);
}

/// What the person said their bank balance was.
class BalanceCheck {
  const BalanceCheck({required this.at, required this.paise});

  final DateTime at;
  final int paise;

  static BalanceCheck? tryParse(Object? json) {
    if (json case {'at': final String at, 'paise': final int paise} when paise >= 0) {
      if (DateTime.tryParse(at) case final at?) return BalanceCheck(at: at, paise: paise);
    }
    return null;
  }

  Map<String, dynamic> toJson() => {'at': at.toUtc().toIso8601String(), 'paise': paise};
}

/// How much less is in the bank than the recorded payments explain. Negative if there is more.
///
/// Cash never touches the balance. Neither does a credit card, and the app can't tell one from a
/// debit card. Nothing is ever added to the ledger to make this fit.
int unexplainedPaise({
  required BalanceCheck before,
  required BalanceCheck now,
  required Ledger ledger,
}) {
  var gap = before.paise - now.paise;
  for (final r in ledger.all) {
    final e = r.entry;
    if (!e.at.isAfter(before.at) || e.at.isAfter(now.at) || !_surelyMoved(r)) continue;
    final via = e.userPaidVia?.platform ?? ledger.paidWith(r).paymentPlatform;
    if (via == PaymentPlatform.cash || via == PaymentPlatform.card) {
      continue;
    }
    gap += switch (_directionOf(r)) {
      PaymentDirection.incoming => e.amountPaise,
      PaymentDirection.outgoing => -e.amountPaise,
      PaymentDirection.unknown => 0,
    };
  }
  return gap;
}

/// A question about what a payment was for doesn't make its amount any less certain.
bool _surelyMoved(ResolvedEntry r) => switch (r.state) {
  EntryState.counted || EntryState.refunded || EntryState.notSpending => true,
  EntryState.held =>
    r.review == ReviewReason.unclearType || r.review == ReviewReason.unmatchedRefund,
  EntryState.merged || EntryState.duplicate || EntryState.pending || EntryState.failed => false,
};

PaymentDirection _directionOf(ResolvedEntry r) {
  final e = r.entry;
  // Unless the person said otherwise, a transfer can go either way.
  if (e.userKind == null && e.direction != PaymentDirection.unknown) return e.direction;
  return switch (r.nonSpendingKind ?? e.userKind ?? e.kind) {
    EntryKind.income || EntryKind.refund => PaymentDirection.incoming,
    EntryKind.expense || EntryKind.transfer || EntryKind.topUp => PaymentDirection.outgoing,
    EntryKind.unknown => e.direction,
  };
}
