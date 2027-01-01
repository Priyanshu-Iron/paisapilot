import 'calendar.dart';
import 'entry.dart';
import 'merchant.dart';
import 'purpose_hints.dart';

/// Two records of the same amount at the same place within this time may be one payment.
const duplicateWindow = Duration(minutes: 10);

/// How long after a purchase the same amount from the same place may be its refund.
const refundWindow = Duration(days: 30);

enum EntryState {
  counted,

  /// Money back that has been matched to its purchase.
  refunded,

  /// Waiting for the person. See [ResolvedEntry.review].
  held,

  /// Another record of a payment that is already in the ledger.
  merged,
  duplicate,
  pending,
  failed,

  /// Transfers, top-ups and money in.
  notSpending,
}

enum ReviewReason {
  uncategorised,
  possibleDuplicate,
  unclearType,
  unclearStatus,
  unmatchedRefund,
  conflictingDetails,

  /// Read from a screenshot or heard in a recap, but not clearly.
  shakyReading,
}

enum CategorySource { person, rememberedRule, wordList, purchase }

/// An [Entry] with everything the ledger worked out about it.
class ResolvedEntry {
  const ResolvedEntry(
    this.entry,
    this.state, {
    this.review,
    this.category,
    this.categoryFrom,
    this.contributionPaise = 0,
    this.relatedId,
    this.oneOff = false,
    this.nonSpendingKind,
  });

  final Entry entry;
  final EntryState state;
  final ReviewReason? review;
  final Category? category;
  final CategorySource? categoryFrom;

  /// What this entry adds to spending. Negative for a refund, zero if it does not count.
  final int contributionPaise;

  /// The purchase, payment or earlier record this entry was matched to.
  final String? relatedId;

  /// A counted purchase that isn't a habit, such as an appliance. It still counts as spending.
  final bool oneOff;

  /// May come from a later record with the same reference.
  final EntryKind? nonSpendingKind;
}

class Summary {
  const Summary({
    required this.grossPaise,
    required this.refundPaise,
    required this.byCategory,
    required this.byDay,
  });

  final int grossPaise;
  final int refundPaise;
  final Map<Category, int> byCategory;
  final Map<IstDay, int> byDay;

  int get netPaise => grossPaise - refundPaise;
}

/// The whole ledger, worked out from its entries in one pass. Holds no state of its own.
class Ledger {
  Ledger._(this._byId);

  factory Ledger.resolve(
    List<Entry> entries, {
    required Map<String, Category> rules,
    required PurposeHints hints,
  }) => _Resolver(rules, hints).run(entries);

  final Map<String, ResolvedEntry> _byId;

  /// Oldest first.
  Iterable<ResolvedEntry> get all => _byId.values;

  /// Newest first.
  List<ResolvedEntry> get needsReview =>
      all.where((r) => r.review != null).toList().reversed.toList();

  ResolvedEntry? operator [](String id) => _byId[id];

  /// Amounts reported for this payment, before any choice the person made.
  Map<int, EntrySource> recordedAmounts(String id) => {
    for (final r in all)
      if (r.entry.id == id || r.state == EntryState.merged && r.relatedId == id)
        r.entry.recordedAmountPaise: r.entry.source,
  };

  /// The apps whose alerts reported this payment, by package. Records that were combined with it,
  /// or that the person said only repeat it, are included.
  Set<String> reportersOf(String id) => {
    for (final r in all)
      if (r.entry.id == id ||
          (r.state == EntryState.merged || r.state == EntryState.duplicate) && r.relatedId == id)
        ?r.entry.alertSource,
  };

  /// The purchases that the refund [id] could be for: the same place first, then the same amount,
  /// then the newest. Each has enough left to cover it. Empty if [id] can't be a refund.
  List<ResolvedEntry> ordersFor(String id) {
    final refund = _byId[id];
    if (refund == null ||
        refund.state != EntryState.refunded &&
            (refund.state != EntryState.held ||
                directionOf(refund.entry) != PaymentDirection.incoming)) {
      return const [];
    }
    final back = <String, int>{};
    for (final r in all) {
      if (r.state == EntryState.refunded && r.entry.id != id) {
        back[r.relatedId!] = (back[r.relatedId!] ?? 0) + r.entry.amountPaise;
      }
    }
    final e = refund.entry;
    int closest(ResolvedEntry r) =>
        (_samePlace(r.entry, e) ? 0 : 2) + (r.entry.amountPaise == e.amountPaise ? 0 : 1);
    return all
        .where(
          (r) =>
              r.state == EntryState.counted &&
              r.contributionPaise - (back[r.entry.id] ?? 0) >= e.amountPaise &&
              _mayPrecede(r.entry, e),
        )
        .toList()
      ..sort((a, b) {
        final byFit = closest(a).compareTo(closest(b));
        return byFit != 0 ? byFit : b.entry.at.compareTo(a.entry.at);
      });
  }

  /// The purchases that money in could change, as far as its name says: [ordersFor] at its own
  /// place, or anything bought there before if it is too much for one order. A refund under a name
  /// that nothing was bought from, such as a bank's for the shop, could be for any order.
  List<ResolvedEntry> likelyOrdersFor(String id) {
    final orders = ordersFor(id);
    final ResolvedEntry(entry: refund, :state, :review) = _byId[id]!;
    if (refund.merchant == unknownPayee) return orders;
    final here = orders.where((r) => _samePlace(r.entry, refund)).toList();
    if (here.isNotEmpty || state != EntryState.held) return here;
    final before = all.where(
      (r) =>
          r.state == EntryState.counted &&
          _samePlace(r.entry, refund) &&
          _mayPrecede(r.entry, refund),
    );
    return before.isEmpty && review == ReviewReason.unmatchedRefund ? orders : before.toList();
  }

  static bool _samePlace(Entry a, Entry b) =>
      a.recordedMerchant != unknownPayee && a.recordedKey == b.recordedKey ||
      a.merchant != unknownPayee && a.merchantKey == b.merchantKey;

  /// Whose [Entry.paidVia] counts for [r]. Money that came back goes with what it was for.
  Entry paidWith(ResolvedEntry r) =>
      r.contributionPaise < 0 ? this[r.relatedId ?? '']?.entry ?? r.entry : r.entry;

  Summary summary(Period period) {
    var gross = 0;
    var refunds = 0;
    final categories = <Category, int>{};
    final days = <IstDay, int>{};
    for (final r in all) {
      final paise = r.contributionPaise;
      if (paise == 0 || !period.contains(r.entry.at)) continue;
      paise > 0 ? gross += paise : refunds -= paise;
      categories.update(r.category!, (v) => v + paise, ifAbsent: () => paise);
      days.update(IstDay.of(r.entry.at), (v) => v + paise, ifAbsent: () => paise);
    }
    categories.removeWhere((_, paise) => paise == 0);
    return Summary(grossPaise: gross, refundPaise: refunds, byCategory: categories, byDay: days);
  }
}

/// A record with only a day is at noon, which says nothing about what else came first that day.
bool _mayPrecede(Entry purchase, Entry refund) =>
    !purchase.at.isAfter(refund.at) ||
    !(purchase.timeKnown && refund.timeKnown) && IstDay.of(purchase.at) == IstDay.of(refund.at);

/// One payment after its records have been combined.
typedef _Payment = ({Entry entry, EntryKind kind, EntryStatus status, bool conflict, bool shaky});

class _Resolver {
  _Resolver(this._rules, this._hints);

  final Map<String, Category> _rules;
  final PurposeHints _hints;
  final _done = <String, ResolvedEntry>{};
  final _entries = <String, Entry>{};

  /// How much of each counted purchase has not been refunded yet.
  final _refundable = <String, int>{};

  /// How much of each purchase the person has kept for a refund that comes later in the list, so
  /// that an earlier one can't be matched to the same money.
  final _promised = <String, int>{};

  /// Counted purchases by who was paid, oldest first.
  final _purchases = <String, List<Entry>>{};

  /// What has been counted so far, oldest first, by whether it is a refund and by amount.
  final _counted = <(bool refund, int paise), List<Entry>>{};

  /// Records other than refunds and money in, by reference.
  final _quotable = <String>{};

  Ledger run(List<Entry> recorded) {
    final entries = recorded.where((e) => !e.dismissed).toList();
    for (final entry in entries) {
      _entries[entry.id] = entry;
      if (entry.reference case final reference?
          when entry.kind != EntryKind.refund && entry.direction != PaymentDirection.incoming) {
        _quotable.add(referenceKey(reference));
      }
    }
    final ordered = [...entries]
      ..sort((a, b) {
        final byTime = a.at.compareTo(b.at);
        return byTime != 0 ? byTime : a.id.compareTo(b.id);
      });
    // Purchases first, because one with only a day can sort after its own refund.
    // Money in comes last, when it is known what has been refunded already.
    final (others, refunds, income) = (<_Payment>[], <_Payment>[], <_Payment>[]);
    for (final payment in _combineRecords(ordered)) {
      final group = switch (payment.kind) {
        EntryKind.refund => refunds,
        EntryKind.income => income,
        _ => others,
      };
      group.add(payment);
    }
    for (final (:entry, kind: _, :status, conflict: _, shaky: _) in refunds) {
      if (_chosenFor(entry) case final chosen?
          when status != EntryStatus.failed &&
              entry.duplicateDecision != DuplicateDecision.duplicate) {
        _promised.update(
          chosen,
          (paise) => paise + entry.amountPaise,
          ifAbsent: () => entry.amountPaise,
        );
      }
    }
    for (final payment in [...others, ...refunds, ...income]) {
      final resolved = _done[payment.entry.id] = _resolve(payment);
      if (resolved.contributionPaise == 0) continue;
      final entry = resolved.entry;
      final refund = resolved.state == EntryState.refunded;
      (_counted[(refund, entry.amountPaise)] ??= []).add(entry);
      if (!refund) (_purchases[entry.recordedKey] ??= []).add(entry);
    }
    return Ledger._({for (final e in ordered) e.id: _done[e.id]!});
  }

  Iterable<_Payment> _combineRecords(List<Entry> ordered) sync* {
    // A statement can show both sides of a payment under one reference. A credit
    // alone doesn't prove a refund. Keep it separate from the original debit,
    // even when one of the two was captured by an alert.
    final imported = {
      for (final e in ordered)
        if (e.reference != null &&
            (e.source == EntrySource.statement ||
                e.source == EntrySource.screenshot ||
                e.source.isMessage))
          referenceKey(e.reference!),
    };
    final groups = <Object, List<Entry>>{};
    for (final e in ordered) {
      final reference = e.reference == null ? null : referenceKey(e.reference!);
      // Use recorded facts so a later change of type can't regroup the records.
      final credit =
          e.kind == EntryKind.refund ||
          imported.contains(reference) && e.direction == PaymentDirection.incoming;
      final key = reference == null ? e.id : (reference, credit);
      groups.putIfAbsent(key, () => []).add(e);
    }
    for (final records in groups.values) {
      final first = records.first;
      final app = records.where((e) => e.source == EntrySource.alert && !e.isBankAlert).firstOrNull;
      final paid =
          app ??
          records
              .where(
                (e) =>
                    e.recordedPlatform != PaymentPlatform.unknown &&
                    // See [Entry.isBankAlert].
                    (e.source == EntrySource.alert ||
                        e.recordedPlatform == PaymentPlatform.card ||
                        !first.isBankAlert),
              )
              .firstOrNull;
      for (final extra in records.skip(1)) {
        _done[extra.id] = ResolvedEntry(extra, EntryState.merged, relatedId: first.id);
      }
      final merchants = records.map((e) => e.recordedKey).toSet()
        ..remove(merchantKeyOf(unknownPayee));
      // A decision belongs to the payment, whichever record it was made on.
      // Fill a missing name only when all named copies agree. The source
      // entries stay unchanged, so this does not manufacture a user correction.
      final entry = first.withDecision(
        reportedMerchant: first.recordedMerchant == unknownPayee && merchants.length == 1
            ? records.firstWhere((e) => e.recordedKey == merchants.single).recordedMerchant
            : null,
        upiReported: records.any((e) => e.upiReported),
        paymentPlatform: paid?.recordedPlatform,
        paymentApp: paid?.recordedApp,
        category: _firstSet(records, (e) => e.userCategory),
        confirmedAmount: _firstSet(records, (e) => e.userAmountPaise),
        kind: _firstSet(records, (e) => e.userKind),
        status: _firstSet(records, (e) => e.userStatus),
        duplicate: _firstSet(records, (e) => e.duplicateDecision),
        oneOff: _firstSet(records, (e) => e.userOneOff),
        merchant: _firstSet(records, (e) => e.userMerchant),
        paidVia: _firstSet(records, (e) => e.userPaidVia),
        refundOf: _firstSet(records, (e) => e.refundOf),
      );
      final outcomes = {
        for (final e in records)
          if (e.status.isFinal) e.status,
      };
      final kinds = records.map((e) => e.kind).toSet()..remove(EntryKind.unknown);
      final directions = records.map((e) => e.direction).toSet()..remove(PaymentDirection.unknown);
      final amountsAgree = records.every((e) => e.recordedAmountPaise == first.recordedAmountPaise);
      final sameDetails =
          amountsAgree &&
          directions.length <= 1 &&
          merchants.length <= 1 &&
          kinds.length <= 1 &&
          records.every((e) => !e.conflicting);
      // Confirming success alone never resolves contradictory evidence about the type.
      final disputed = !sameDetails || outcomes.length > 1;
      yield (
        entry: entry,
        kind:
            entry.userKind ??
            (disputed ? EntryKind.unknown : kinds.firstOrNull ?? _kindByRule(entry, directions)),
        status: entry.userStatus ?? outcomes.firstOrNull ?? records.last.status,
        // An earlier decision about success doesn't choose between different amounts.
        conflict:
            entry.userStatus == null && disputed ||
            !amountsAgree &&
                entry.userAmountPaise == null &&
                entry.userStatus != EntryStatus.failed,
        // One clear record of the same payment is enough.
        shaky: records.every((e) => e.needsCheck),
      );
    }
  }

  ResolvedEntry _resolve(_Payment payment) {
    final (:entry, :kind, :status, :conflict, :shaky) = payment;
    ResolvedEntry hold(ReviewReason reason, {String? relatedId}) =>
        ResolvedEntry(entry, EntryState.held, review: reason, relatedId: relatedId);

    if (conflict) return hold(ReviewReason.conflictingDetails);
    switch (status) {
      case EntryStatus.failed:
        return ResolvedEntry(entry, EntryState.failed);
      case EntryStatus.pending:
        return ResolvedEntry(entry, EntryState.pending);
      case _ when shaky:
        return hold(ReviewReason.shakyReading);
      case EntryStatus.unknown when kind == EntryKind.expense || kind == EntryKind.refund:
        return hold(ReviewReason.unclearStatus);
      case EntryStatus.unknown || EntryStatus.settled:
    }
    // A bank rarely says what a debit was for. Ask first whether another app already reported it.
    final comparedAs =
        kind == EntryKind.unknown &&
            entry.isBankAlert &&
            entry.direction == PaymentDirection.outgoing
        ? EntryKind.expense
        : kind;
    if ((comparedAs == EntryKind.expense || comparedAs == EntryKind.refund) &&
        entry.duplicateDecision != DuplicateDecision.separate) {
      final match = _earlierRecordOf(entry, comparedAs);
      if (match != null) {
        return entry.duplicateDecision == DuplicateDecision.duplicate
            ? ResolvedEntry(entry, EntryState.duplicate, relatedId: match.id)
            : hold(ReviewReason.possibleDuplicate, relatedId: match.id);
      }
    }
    switch (kind) {
      case EntryKind.unknown:
        return hold(ReviewReason.unclearType);
      case EntryKind.income when entry.userKind == null && _looksRefunded(entry):
        return hold(ReviewReason.unclearType);
      case EntryKind.transfer || EntryKind.topUp || EntryKind.income:
        return ResolvedEntry(entry, EntryState.notSpending, nonSpendingKind: kind);
      case EntryKind.refund:
        final purchase = _purchaseFor(entry);
        if (purchase == null) return hold(ReviewReason.unmatchedRefund);
        _refundable.update(purchase.entry.id, (left) => left - entry.amountPaise);
        return ResolvedEntry(
          entry,
          EntryState.refunded,
          category: purchase.category,
          categoryFrom: CategorySource.purchase,
          contributionPaise: -entry.amountPaise,
          relatedId: purchase.entry.id,
        );
      case EntryKind.expense:
        _refundable[entry.id] = entry.amountPaise;
        final (category, from) = _categoryOf(entry);
        return ResolvedEntry(
          entry,
          EntryState.counted,
          review: category == null ? ReviewReason.uncategorised : null,
          category: category ?? Category.uncategorised,
          categoryFrom: from,
          contributionPaise: entry.amountPaise,
          oneOff:
              entry.userOneOff ??
              (_hints.looksDurable(entry.merchant) || _hints.looksDurable(entry.recordedMerchant)),
        );
    }
  }

  /// A bank rarely says what a debit was for. If the person always uses a category for this payee,
  /// they have already said that it is a purchase.
  EntryKind _kindByRule(Entry entry, Set<PaymentDirection> directions) =>
      directions.singleOrNull == PaymentDirection.outgoing &&
          (_ruleFor(entry) != null ||
              // Earlier versions kept the name and direction but missed these businesses.
              entry.source == EntrySource.alert &&
                  entry.status == EntryStatus.settled &&
                  merchantCategory(entry.recordedMerchant) != null)
      ? EntryKind.expense
      : EntryKind.unknown;

  Category? _ruleFor(Entry entry) {
    Category? rule(String key) => canRememberPayee(key) ? _rules[key] : null;
    return rule(entry.merchantKey) ?? rule(entry.recordedKey);
  }

  (Category?, CategorySource?) _categoryOf(Entry entry) {
    if (entry.userCategory case final chosen?) return (chosen, CategorySource.person);
    if (_ruleFor(entry) case final rule?) {
      return (rule, CategorySource.rememberedRule);
    }
    if (_hints.localCategory(entry.merchant) ?? _hints.localCategory(entry.recordedMerchant)
        case final word?) {
      return (word, CategorySource.wordList);
    }
    return (null, null);
  }

  Entry? _earlierRecordOf(Entry entry, EntryKind kind) {
    // A reused slot can also point to a still-pending or out-of-order payment.
    final named = _entries[entry.maybeSameAs];
    final way = kind == EntryKind.refund ? PaymentDirection.incoming : PaymentDirection.outgoing;
    if (named != null &&
        // What it was for doesn't matter. One payment can be a transfer here and a purchase there.
        (directionOf(named) == way || directionOf(named) == PaymentDirection.unknown) &&
        (named.userStatus ?? named.status) != EntryStatus.failed &&
        sameReference(named.reference, entry.reference) != false) {
      return named;
    }
    Entry? earliest;
    final alike = _counted[(kind == EntryKind.refund, entry.amountPaise)] ?? const <Entry>[];
    for (final other in alike.reversed) {
      if (entry.at.difference(other.at) > duplicateWindow) break;
      // The bank and the UPI app often name the same shop differently.
      if ((other.recordedKey == entry.recordedKey ||
              other.isBankAlert != entry.isBankAlert && _bothAlerts(other, entry) ||
              _timedMessagePair(other, entry) ||
              entry.duplicateDecision == DuplicateDecision.duplicate) &&
          // One list or recap shows each payment once, so two there are two.
          (entry.batch == null || other.batch != entry.batch) &&
          sameReference(other.reference, entry.reference) != false) {
        earliest = other;
      }
    }
    return earliest ?? alike.where((other) => _sameDayCopy(other, entry)).firstOrNull;
  }

  // Banks and statements may abbreviate the shop differently. Without a
  // common reference, ask about equal amounts within the window in either order.
  static bool _timedMessagePair(Entry a, Entry b) {
    bool pair(Entry message, Entry other) =>
        message.source.isMessage &&
        message.timeKnown &&
        (other.source == EntrySource.alert ||
            other.source == EntrySource.statement ||
            other.source.isMessage && other.timeKnown);
    return pair(a, b) || pair(b, a);
  }

  /// Pasted messages and some statements give only a day. Noon is a
  /// placeholder, so the ten-minute comparison alone could double-count.
  static bool _sameDayCopy(Entry a, Entry b) {
    bool pair(Entry message, Entry other) =>
        message.source.isMessage &&
        message.paymentPlatform != PaymentPlatform.cash &&
        (other.source == EntrySource.alert && !message.timeKnown ||
            other.source == EntrySource.statement && message.timeKnown && !other.timeKnown);
    // A late alert must not add a second purchase just because an
    // earlier import used noon for an unknown time. Different references
    // still protect two purchases at the same place for the same price.
    bool statement(Entry row, Entry alert) =>
        row.source == EntrySource.statement &&
        !row.timeKnown &&
        alert.source == EntrySource.alert &&
        row.recordedMerchant != unknownPayee &&
        row.recordedKey == alert.recordedKey;
    return (pair(a, b) || pair(b, a) || statement(a, b) || statement(b, a)) &&
        IstDay.of(a.at) == IstDay.of(b.at) &&
        sameReference(a.reference, b.reference) != false;
  }

  static bool _bothAlerts(Entry a, Entry b) =>
      a.source == EntrySource.alert && b.source == EntrySource.alert;

  int _left(Entry purchase) => _refundable[purchase.id]! - (_promised[purchase.id] ?? 0);

  /// The purchase the person picked. Its record may have been combined with an earlier one since.
  String? _chosenFor(Entry refund) {
    final id = refund.refundOf;
    final record = _done[id];
    return record?.state == EntryState.merged ? record!.relatedId : id;
  }

  ResolvedEntry? _purchaseFor(Entry refund) {
    if (_chosenFor(refund) case final chosen?) {
      _promised.update(chosen, (paise) => paise - refund.amountPaise, ifAbsent: () => 0);
      final purchase = _done[chosen];
      // If it no longer fits, ask again instead of matching something else.
      return purchase?.state == EntryState.counted &&
              _refundable[chosen]! >= refund.amountPaise &&
              _mayPrecede(purchase!.entry, refund)
          ? purchase
          : null;
    }
    // Some refunds quote the purchase, others carry a new transaction reference.
    // Never redirect a known reference, even if another purchase could cover more.
    if (refund.reference case final reference? when _quotable.contains(referenceKey(reference))) {
      final purchase = _purchases.values
          .expand((all) => all)
          .where((e) => (sameReference(e.reference, reference) ?? false) && _mayPrecede(e, refund))
          .singleOrNull;
      if (purchase == null || _left(purchase) < refund.amountPaise) return null;
      if (refund.recordedMerchant != unknownPayee &&
          purchase.recordedMerchant != unknownPayee &&
          purchase.recordedKey != refund.recordedKey) {
        return null;
      }
      return _done[purchase.id];
    }
    if (refund.recordedMerchant == unknownPayee) return null;
    final purchase = (_purchases[refund.recordedKey] ?? const <Entry>[])
        .where((e) => _left(e) >= refund.amountPaise && _mayPrecede(e, refund))
        .singleOrNull;
    return purchase == null ? null : _done[purchase.id];
  }

  /// Banks word a refund like any other money in. If the same place was paid exactly this much not
  /// long before, only the person can tell.
  bool _looksRefunded(Entry credit) =>
      credit.recordedMerchant != unknownPayee &&
      (_purchases[credit.recordedKey] ?? const <Entry>[]).any(
        (e) =>
            e.amountPaise == credit.amountPaise &&
            _refundable[e.id]! >= credit.amountPaise &&
            _mayPrecede(e, credit) &&
            credit.at.difference(e.at) <= refundWindow,
      );
}

T? _firstSet<T extends Object>(List<Entry> records, T? Function(Entry) read) =>
    records.map(read).nonNulls.firstOrNull;
