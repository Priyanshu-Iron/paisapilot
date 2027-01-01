import 'calendar.dart';
import 'candidate.dart';
import 'entry.dart';
import 'matching.dart';
import 'merchant.dart';

enum RecoveryStatus { missing, matched, check, excluded }

/// Match the entire statement first. Even outside the selected dates, a line
/// can show that a reference was reused or that another row repeats it.
class StatementRecovery {
  StatementRecovery(
    List<(Candidate, Match)> found, {
    required IstDay today,
    required int days,
    required Map<String, Category> rules,
  }) : first = today.addDays(1 - days),
       last = today {
    for (final (i, (row, match)) in found.indexed) {
      if (row.at.isBefore(first.start) || !row.at.isBefore(last.addDays(1).start)) continue;
      final result = switch (match) {
        Excluded() => RecoveryStatus.excluded,
        SamePayment() when !match.amountConflict(row) => RecoveryStatus.matched,
        Repeat(sure: true) => RecoveryStatus.matched,
        NewPayment()
            when row.status == EntryStatus.settled &&
                row.direction == PaymentDirection.outgoing &&
                (row.kind == null || row.kind == EntryKind.expense) &&
                !row.shaky &&
                row.amountPaise != null &&
                canRememberPayee(row.payee) &&
                (merchantCategory(row.payee) != null ||
                    rules.containsKey(merchantKeyOf(row.payee))) =>
          RecoveryStatus.missing,
        _ => RecoveryStatus.check,
      };
      status[i] = result;
      if (match case SamePayment(:final known) when result == RecoveryStatus.matched) {
        sources.update(known.source, (n) => n + 1, ifAbsent: () => 1);
      }
      if (result == RecoveryStatus.missing) {
        byDay.update(IstDay.of(row.at), (n) => n + 1, ifAbsent: () => 1);
      }
    }
  }

  final IstDay first;
  final IstDay last;
  final status = <int, RecoveryStatus>{};
  final sources = <EntrySource, int>{};
  final byDay = <IstDay, int>{};
  int count(RecoveryStatus value) => status.values.where((s) => s == value).length;
}
