import 'calendar.dart';
import 'candidate.dart';
import 'entry.dart';
import 'ledger.dart';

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

  /// A reference identifies the payment, but doesn't resolve a disagreement on
  /// its amount. Recognise the original line again after a manual correction.
  bool amountConflict(Candidate c) =>
      c.amountPaise != null &&
      c.amountPaise != known.recordedAmountPaise &&
      (sameReference(c.reference, known.reference) ?? false) &&
      !_sameLine(c, known);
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
/// entry learns where else it was seen. Conflicting amounts are kept for Review.
typedef FoundRow = ({Candidate found, Match match, bool add});

/// How sure Sarvam Prism has to be before two records count as one payment. The same as
/// `same_at_least` in `shared/capture.json`.
const sameAtLeast = 0.9;

/// Says for each of [found] whether it is new. A payment in [ledger] matches at most one of them,
/// however many records it has. The surest match wins, then the nearest in time.
///
/// A row comes back without its reference if that turns out not to be its own.
List<(Candidate, Match)> matchCandidates(List<Candidate> rows, Ledger ledger) {
  // Only a row with the same reference or amount can match, so nothing else is looked at.
  final byReference = <String, List<ResolvedEntry>>{};
  final byAmount = <int, List<ResolvedEntry>>{};
  for (final known in ledger.all) {
    final Entry(:reference, :amountPaise, :said) = known.entry;
    if (reference != null) (byReference[referenceKey(reference)] ??= []).add(known);
    for (final paise in {amountPaise, ?said.paise}) {
      (byAmount[paise] ??= []).add(known);
    }
  }
  final found = _withOwnReferences(rows, byReference);
  final keys = [for (final c in found) _keyOf(c)];

  final matches = List<Match?>.filled(found.length, null);
  // Two rows on one image can each have a copy on every other image.
  final copied = <(int row, int page)>{};
  for (final (i, c) in found.indexed) {
    if (c.status == EntryStatus.failed || c.status == EntryStatus.pending) {
      matches[i] = const Excluded();
      continue;
    }
    for (var j = 0; j < i; j++) {
      if ((keys[i] == null || keys[i] != keys[j]) &&
          (c.page == found[j].page || c.amountPaise != found[j].amountPaise)) {
        continue;
      }
      if (matches[j] is Excluded || matches[j] is Repeat) continue;
      final sure = _repeats(found[j], c);
      if (sure == null || !copied.add((j, c.page)) && !_sameReference(found[j], c)) continue;
      matches[i] = Repeat(j, sure: sure);
      break;
    }
  }

  final pairs = [
    for (final (i, c) in found.indexed)
      if (matches[i] == null)
        for (final known in {
          ...?byReference[keys[i]],
          ...?byAmount[c.amountPaise],
          ...?byAmount[c.said.paise],
        })
          if (_compare(c, known.entry) case final likeness?)
            (
              row: i,
              known: known,
              likeness: likeness,
              apart: c.at.difference(known.entry.at).abs(),
            ),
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
    return a.known.entry.id.compareTo(b.known.entry.id);
  });
  final used = <String>{};
  for (final (:row, :known, :likeness, apart: _) in pairs) {
    if (matches[row] != null) continue;
    // A reference says which record it is, even while another may be the same payment.
    if (!used.add(_paymentOf(known, ledger)) &&
        likeness != _Likeness.reference &&
        likeness != _Likeness.disputedReference) {
      continue;
    }
    final entry = known.entry;
    matches[row] = likeness == _Likeness.maybe ? MaybeSame(entry) : SamePayment(entry);
  }
  return [for (final (i, c) in found.indexed) (c, matches[i] ?? const NewPayment())];
}

/// Surest first.
enum _Likeness { reference, disputedReference, time, maybe }

bool _live(Entry e) =>
    (e.userStatus ?? e.status) != EntryStatus.failed &&
    e.duplicateDecision != DuplicateDecision.duplicate;

/// The ID that every record of one payment has in common. Until the person has decided, a possible
/// duplicate goes with the payment it may repeat.
String _paymentOf(ResolvedEntry record, Ledger ledger) {
  final passed = <String>{};
  while (passed.add(record.entry.id) &&
      (record.state == EntryState.merged || record.review == ReviewReason.possibleDuplicate)) {
    record = ledger[record.relatedId!]!;
  }
  return record.entry.id;
}

String? _keyOf(Candidate c) => c.reference == null ? null : referenceKey(c.reference!);

final _fromUpi = RegExp(r'^\d{12}$');

/// Banks also print numbers that several payments share: a loan, an account, or a payment and its
/// charge. The ledger takes one reference for one payment, so each keeps only its own.
List<Candidate> _withOwnReferences(
  List<Candidate> rows,
  Map<String, List<ResolvedEntry>> byReference,
) {
  final sharing = <String, List<int>>{};
  for (final (i, c) in rows.indexed) {
    if (c.source != EntrySource.statement ||
        c.status == EntryStatus.failed ||
        c.status == EntryStatus.pending) {
      continue;
    }
    if (_keyOf(c) case final key?) (sharing[key] ??= []).add(i);
  }
  final shared = <int>{};
  sharing.forEach((key, all) {
    final most = all.map((i) => rows[i].said.paise ?? 0).reduce((a, b) => a > b ? a : b);
    // The biggest is the payment, and the others are what the bank took for it.
    final (main, charges) = (<int>[], <int>[]);
    for (final i in all) {
      ((rows[i].said.paise ?? 0) == most ? main : charges).add(i);
    }
    shared.addAll(charges);
    bool another(Candidate a, Candidate b) =>
        !_wentBack(a.direction, b.direction) &&
        (_farApart(a.said, b.said) || a.page == b.page && !_fromUpi.hasMatch(key));
    if (main.any((i) => main.any((j) => i < j && another(rows[i], rows[j])))) shared.addAll(main);

    final known = [
      for (final ResolvedEntry(:entry) in byReference[key] ?? const <ResolvedEntry>[])
        if (entry.source == EntrySource.statement || entry.alsoFrom.contains(EntrySource.statement))
          entry,
    ];
    if (known.isEmpty) return;
    for (final i in all) {
      final c = rows[i];
      final own = known.any(
        (e) =>
            e.said.paise == c.said.paise &&
            (_wentBack(e.direction, c.direction) || !_farApart(e.said, c.said)),
      );
      if (!own) shared.add(i);
    }
  });
  return [for (final (i, c) in rows.indexed) shared.contains(i) ? c.withoutReference() : c];
}

/// Two exports can put one payment on different days, but only just.
bool _farApart(AsRead a, AsRead b) => a.at.difference(b.at).abs() > const Duration(days: 3);

bool _wentBack(PaymentDirection a, PaymentDirection b) =>
    a != b && a != PaymentDirection.unknown && b != PaymentDirection.unknown;

/// Whether both are the same line of a statement, which has each payment once. What the person
/// has changed or said since makes no difference to that.
bool _sameLine(Candidate c, Entry e) =>
    c.source == EntrySource.statement &&
    e.source == EntrySource.statement &&
    c.said.paise == e.said.paise &&
    c.said.at == e.said.at &&
    !_wentBack(c.direction, e.direction) &&
    merchantKeyOf(c.said.payee) == merchantKeyOf(e.said.payee);

bool _sameReference(Candidate a, Candidate b) =>
    a.direction == b.direction && (sameReference(a.reference, b.reference) ?? false);

/// Whether [later] shows the payment in [first] again. Null if it's another payment.
bool? _repeats(Candidate first, Candidate later) {
  if (_sameReference(first, later)) return true;
  if (first.page == later.page ||
      sameReference(first.reference, later.reference) == false ||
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

/// Null if they are different payments.
_Likeness? _compare(Candidate c, Entry e) {
  if (_sameLine(c, e)) {
    return switch (sameReference(c.reference, e.reference)) {
      true => _Likeness.reference,
      false => null,
      null => _Likeness.time,
    };
  }
  if (!_live(e)) return null;
  final direction = directionOf(e);
  if (c.direction != direction &&
      c.direction != PaymentDirection.unknown &&
      direction != PaymentDirection.unknown) {
    return null;
  }
  switch (sameReference(c.reference, e.reference)) {
    case true:
      // Prefer the agreeing record on reimport, even if the other is closer in time.
      return c.amountPaise == e.recordedAmountPaise
          ? _Likeness.reference
          : _Likeness.disputedReference;
    case false:
      return null;
    case null:
  }
  if (c.amountPaise != e.amountPaise || !_paidAlike(c, e)) return null;

  final apart = c.at.difference(e.at).abs();
  final unnamed = c.payee == unknownPayee || e.recordedMerchant == unknownPayee;
  final alike = shareWord(c.payee, e.recordedMerchant) || shareWord(c.payee, e.merchant);
  // Typing one in later says nothing about when it was paid.
  if (c.timeKnown && e.timeKnown && e.source != EntrySource.manual) {
    if (apart > duplicateWindow) return null;
    return alike || unnamed ? _Likeness.time : _Likeness.maybe;
  }
  // Payment apps mostly agree on a name. A bank may name the owner, and people say "chai".
  final comparable =
      !unnamed && _appNamed(c.source, c.platform) && _appNamed(e.source, e.recordedPlatform);
  if (!comparable && IstDay.of(c.at) == IstDay.of(e.at)) return _Likeness.maybe;
  return alike &&
          apart <= const Duration(hours: 36) &&
          c.source != EntrySource.voice &&
          e.source != EntrySource.voice
      ? _Likeness.maybe
      : null;
}

/// Whether a payment app wrote the name. Only a bank's records don't say which app paid.
bool _appNamed(EntrySource source, PaymentPlatform platform) =>
    (source == EntrySource.alert || source == EntrySource.screenshot) &&
    platform != PaymentPlatform.unknown;

/// False if one was paid in cash or by card and the other can't have been.
bool _paidAlike(Candidate c, Entry e) {
  // A card can be charged through a UPI app, and only the app's alert says which one.
  if (c.source.isMessage && c.platform == PaymentPlatform.card) {
    return e.recordedPlatform != PaymentPlatform.cash;
  }
  bool fits(PaymentPlatform one, PaymentPlatform other, EntrySource otherSource) => switch (one) {
    PaymentPlatform.cash =>
      other == PaymentPlatform.cash ||
          other == PaymentPlatform.unknown &&
              (otherSource == EntrySource.manual || otherSource == EntrySource.voice),
    // A bank reports card payments too, without saying so.
    PaymentPlatform.card => other == PaymentPlatform.card || other == PaymentPlatform.unknown,
    _ => true,
  };
  return fits(c.platform, e.recordedPlatform, e.source) &&
      fits(e.recordedPlatform, c.platform, c.source);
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
