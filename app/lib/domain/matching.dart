import 'calendar.dart';
import 'candidate.dart';
import 'entry.dart';
import 'ledger.dart' show duplicateWindow;

/// How a found payment relates to what is already recorded. Worked out on the phone.
sealed class Match {
  const Match();
}

class NewPayment extends Match {
  const NewPayment();
}

/// Already in the ledger.
class SamePayment extends Match {
  const SamePayment(this.known);
  final Entry known;
}

/// May be in the ledger already. Only the person, or Sarvam Prism if they ask it, can tell.
class MaybeSame extends Match {
  const MaybeSame(this.known);
  final Entry known;
}

/// Another picture of a payment found in the same share, such as where two screenshots overlap.
class Repeat extends Match {
  const Repeat(this.of, {required this.sure});

  /// The place of the first one in the list.
  final int of;
  final bool sure;
}

/// Didn't go through, so there is nothing to add.
class Excluded extends Match {
  const Excluded();
}

/// A found payment and what the person decided. If [add] is false and it is a [SamePayment], the
/// entry that is already there only learns where else it was seen.
typedef FoundRow = ({Candidate found, Match match, bool add});

/// How sure Sarvam Prism has to be before two records count as one payment. The same as
/// `same_at_least` in `shared/capture.json`.
const sameAtLeast = 0.9;

/// Says for each of [found] whether it is new. An entry in [ledger] matches at most one of them,
/// and the surest match wins, then the nearest in time.
List<(Candidate, Match)> matchCandidates(List<Candidate> found, List<Entry> ledger) {
  final matches = List<Match?>.filled(found.length, null);
  final usedRows = <int>{};
  for (final (i, c) in found.indexed) {
    if (c.status == EntryStatus.failed || c.status == EntryStatus.pending) {
      matches[i] = const Excluded();
      continue;
    }
    for (var j = 0; j < i; j++) {
      if (matches[j] is Excluded || matches[j] is Repeat) continue;
      final sure = _repeats(found[j], c);
      // Two rows on one image can each have a copy on the next.
      if (sure == null || usedRows.contains(j) && !_sameReference(found[j], c)) continue;
      usedRows.add(j);
      matches[i] = Repeat(j, sure: sure);
      break;
    }
  }

  final pairs = <({int row, Entry entry, _Likeness likeness, Duration apart})>[
    for (final (i, c) in found.indexed)
      if (matches[i] == null)
        for (final entry in ledger)
          if (_live(entry))
            if (_compare(c, entry) case final likeness?)
              (row: i, entry: entry, likeness: likeness, apart: c.at.difference(entry.at).abs()),
  ];
  // Rows and entries break ties, so the answer never depends on how the list was sorted.
  pairs.sort((a, b) {
    for (final order in [
      a.likeness.index.compareTo(b.likeness.index),
      a.apart.compareTo(b.apart),
      a.row.compareTo(b.row),
    ]) {
      if (order != 0) return order;
    }
    return a.entry.id.compareTo(b.entry.id);
  });
  final usedEntries = <String>{};
  for (final (:row, :entry, :likeness, apart: _) in pairs) {
    if (matches[row] != null || !usedEntries.add(entry.id)) continue;
    matches[row] = likeness == _Likeness.maybe ? MaybeSame(entry) : SamePayment(entry);
  }
  return [for (final (i, c) in found.indexed) (c, matches[i] ?? const NewPayment())];
}

/// Surest first.
enum _Likeness { reference, time, maybe }

bool _live(Entry e) =>
    (e.userStatus ?? e.status) != EntryStatus.failed &&
    e.duplicateDecision != DuplicateDecision.duplicate;

bool _sameReference(Candidate a, Candidate b) =>
    a.reference != null && a.reference == b.reference && a.direction == b.direction;

/// Whether [later] shows the payment in [first] again. Null if it's another payment.
bool? _repeats(Candidate first, Candidate later) {
  if (_sameReference(first, later)) return true;
  if (first.page == later.page ||
      first.reference != null && later.reference != null ||
      first.amountPaise == null ||
      first.amountPaise != later.amountPaise ||
      first.direction != later.direction ||
      first.timeKnown != later.timeKnown ||
      first.at != later.at ||
      merchantKeyOf(first.payee) != merchantKeyOf(later.payee)) {
    return null;
  }
  // Two teas on one day look just like one tea on two screenshots.
  return first.timeKnown;
}

/// Which way the money went, as far as anyone has said.
PaymentDirection directionOf(Entry e) => switch (e.userKind ?? e.kind) {
  EntryKind.income || EntryKind.refund => PaymentDirection.incoming,
  EntryKind.expense || EntryKind.transfer || EntryKind.topUp => PaymentDirection.outgoing,
  EntryKind.unknown => e.direction,
};

/// Null if they are different payments.
_Likeness? _compare(Candidate c, Entry e) {
  final direction = directionOf(e);
  if (c.direction != direction &&
      c.direction != PaymentDirection.unknown &&
      direction != PaymentDirection.unknown) {
    return null;
  }
  if (c.reference != null && e.reference != null) {
    return c.reference == e.reference ? _Likeness.reference : null;
  }
  if (c.amountPaise != e.amountPaise || !_paidAlike(c, e)) return null;

  final apart = c.at.difference(e.at).abs();
  final unnamed = c.payee == unknownPayee || e.merchant == unknownPayee;
  final alike = shareWord(c.payee, e.merchant);
  // Typing one in later says nothing about when it was paid.
  if (c.timeKnown && e.timeKnown && e.source != EntrySource.manual) {
    if (apart > duplicateWindow) return null;
    return alike || unnamed ? _Likeness.time : _Likeness.maybe;
  }
  final sameDay = IstDay.of(c.at) == IstDay.of(e.at);
  // People say "chai", and the alert names the stall.
  if ((c.source == EntrySource.voice || e.source == EntrySource.voice || unnamed) && sameDay) {
    return _Likeness.maybe;
  }
  return alike &&
          apart <= const Duration(hours: 36) &&
          c.source != EntrySource.voice &&
          e.source != EntrySource.voice
      ? _Likeness.maybe
      : null;
}

/// False if one was paid in cash or by card and the other can't have been.
bool _paidAlike(Candidate c, Entry e) {
  bool fits(PaymentPlatform one, PaymentPlatform other, EntrySource otherSource) => switch (one) {
    PaymentPlatform.cash =>
      other == PaymentPlatform.cash ||
          other == PaymentPlatform.unknown &&
              (otherSource == EntrySource.manual || otherSource == EntrySource.voice),
    // A bank reports card payments too, without saying so.
    PaymentPlatform.card => other == PaymentPlatform.card || other == PaymentPlatform.unknown,
    _ => true,
  };
  return fits(c.platform, e.paymentPlatform, e.source) &&
      fits(e.paymentPlatform, c.platform, c.source);
}

final _notWord = RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true);

/// Words that many shops have in common.
const _common = {
  'store', 'stores', 'shop', 'stall', 'upi', 'payment', 'payments', 'the', 'and', 'pvt', 'ltd', //
  'private', 'limited', 'india', 'services', 'enterprises', 'traders', 'mr', 'mrs', 'ms', 'shri',
  'sri', 'smt', 'to', 'from', 'स्टोर', 'दुकान', 'श्री', 'को', 'से',
};

/// Whether two names have a telling word in common.
bool shareWord(String a, String b) {
  Set<String> words(String name) => {
    for (final word in name.toLowerCase().split(_notWord))
      if (word.length > 1 && !_common.contains(word)) word,
  };
  return words(a).intersection(words(b)).isNotEmpty;
}
