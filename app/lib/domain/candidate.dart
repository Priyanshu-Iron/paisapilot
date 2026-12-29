import 'entry.dart';

/// What Sarvam said about one value it read.
class Mark {
  const Mark(this.confidence, this.box);

  /// From 0 to 1.
  final double confidence;

  /// Left, top, right and bottom, each from 0 to 1 across the page. Null if it wasn't given.
  final (double, double, double, double)? box;
}

/// What the person says a payment really was.
typedef ReadingFix = ({int amountPaise, String payee, DateTime at, bool timeKnown});

/// A payment that was read or heard but isn't in the ledger. The person decides whether to add it.
class Candidate {
  const Candidate({
    required this.amountPaise,
    required this.direction,
    required this.at,
    required this.timeKnown,
    required this.payee,
    required this.source,
    required this.status,
    required this.shaky,
    required this.batch,
    this.reference,
    this.kind,
    this.platform = PaymentPlatform.unknown,
    this.paidVia,
    this.page = 0,
    this.marks = const {},
    this._asRead,
  });

  /// Null if no exact amount could be read.
  final int? amountPaise;
  final PaymentDirection direction;

  /// Noon if [timeKnown] is false.
  final DateTime at;
  final bool timeKnown;
  final String payee;
  final String? reference;

  /// Null if [direction] is all that is known.
  final EntryKind? kind;
  final EntrySource source;
  final EntryStatus status;

  /// What the source itself says.
  final PaymentPlatform platform;

  /// What the person says instead, or next to a source that doesn't. Matching ignores it.
  final PaidVia? paidVia;

  /// Something that decides the total wasn't read clearly.
  final bool shaky;

  /// One share or recap.
  final String batch;

  /// Which of the shared files this is on, counting from 0.
  final int page;

  /// By the name of the value in `shared/capture.json`.
  final Map<String, Mark> marks;

  final AsRead? _asRead;

  /// What the source said, whatever the person has put right since.
  AsRead get said => _asRead ?? (paise: amountPaise, at: at, payee: payee);

  /// After the person has checked it.
  Candidate fixed(ReadingFix fix) => Candidate(
    amountPaise: fix.amountPaise,
    direction: direction,
    at: fix.at,
    timeKnown: fix.timeKnown,
    payee: fix.payee,
    source: source,
    status: status == EntryStatus.unknown ? EntryStatus.settled : status,
    shaky: false,
    batch: batch,
    reference: reference,
    kind: kind,
    platform: platform,
    paidVia: paidVia,
    page: page,
    asRead: said,
  );

  /// With what the person says about how it was paid.
  Candidate paying(PaidVia paidVia) => _with(paidVia, page, reference);

  Candidate onPage(int page) => _with(paidVia, page, reference);

  Candidate withoutReference() => _with(paidVia, page, null);

  Candidate _with(PaidVia? paidVia, int page, String? reference) => Candidate(
    amountPaise: amountPaise,
    direction: direction,
    at: at,
    timeKnown: timeKnown,
    payee: payee,
    source: source,
    status: status,
    shaky: shaky,
    batch: batch,
    reference: reference,
    kind: kind,
    platform: platform,
    paidVia: paidVia,
    page: page,
    marks: marks,
    asRead: _asRead,
  );

  /// Only for a candidate with an amount. With [maybeSameAs] it waits in Review.
  Entry toEntry(String id, {String? maybeSameAs, DuplicateDecision? duplicate}) => Entry(
    id: id,
    source: source,
    paymentPlatform: platform,
    userPaidVia: paidVia,
    at: at,
    merchant: payee,
    amountPaise: amountPaise!,
    kind:
        kind ??
        switch (direction) {
          PaymentDirection.outgoing => EntryKind.expense,
          PaymentDirection.incoming => EntryKind.income,
          PaymentDirection.unknown => EntryKind.unknown,
        },
    direction: direction,
    status: status,
    reference: reference,
    timeKnown: timeKnown,
    needsCheck: shaky,
    batch: batch,
    asRead: source == EntrySource.statement ? _asRead : null,
    maybeSameAs: maybeSameAs,
    duplicateDecision: duplicate,
  );
}
