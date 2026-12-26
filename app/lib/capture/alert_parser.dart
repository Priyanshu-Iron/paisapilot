import '../domain/entry.dart';
import '../domain/ledger.dart' show duplicateWindow;
import '../domain/money.dart';

export '../domain/entry.dart' show unknownPayee;

RegExp _re(String pattern) => RegExp(pattern, caseSensitive: false, unicode: true);

/// Passwords, requests and debits that have not happened.
final _notAPayment = _re(
  r'\b(otp|one[- ]time|password|cvv|requested|requests?|collect|will be|to be|due|scheduled'
  r'|upcoming|verification code|security code|passcode|requesting)\b',
);

/// Usually an advert, but sometimes added to the end of a real payment.
final _promotion = _re(r'\b(cashback|offer|discount|coupon|mandate)\b');
final _moneyLeft = _re(r'\b(paid|debited|sent)\b');
final _balance = _re(r'\b(?:avl|avbl|available)?\s*bal(?:ance)?\b[^₹\d]*(?:₹|rs\.?|inr)\s*[\d,.]+');
final _address = RegExp(r'\S+@\S+');
final _account = _re(r'(?:\byour\s+)?\b(?:a/c|ac|acct|account)\b\.?\s*(?:no\.?)?\s*[x*]*\d*');
final _amount = _re(r'(?:₹|\brs\.?|\binr)\s*(\d(?:[\d,]*\d)?(?:\.\d+)?)');

/// Any mention of rupees, including ways of writing an amount that [_amount] can't read.
final _anyAmount = _re(
  r'(?:₹|\brs\.?|\binr|रु(?:पये|पए)?\.?)\s*[\d०-९]|[\d०-९]\s*(?:rupees?\b|rs\b|रु)',
);
final _reference = _re(r'\bref(?:erence)?\b\.?\s*(?:no|number|id)?\b\.?\s*:?\s*(\d{6,20})\b');
final _longNumber = RegExp(r'\d{4,}');

final _failed = _re(
  r"\b(failed|declined|unsuccessful|cancelled|canceled|rejected"
  r"|(?:not|never|couldn['’]t|wasn['’]t|hasn['’]t|cannot) (?:be |been )?"
  r"(?:successful|paid|debited|sent|credited|received|refunded|reversed|completed))\b",
);
final _pending = _re(r'\b(pending|processing)\b');
final _confirmed = _re(r'\b(paid|debited|sent|received|credited|added|refunded|successful)\b');
// Starting or approving a refund is not confirmation that the money arrived.
final _unconfirmed = _re(
  r'\b(initiated|initiating|submitted|approved|awaiting|unconfirmed|expected|in progress'
  r'|not confirmed|not yet|unable to|may be|should be|might be|being|in process)\b',
);
final _refundSettled = _re(
  r'\b(credited|received|refunded|reversed|(?:refund|reversal) (?:is |was )?(?:completed|successful))\b',
);

final _refund = _re(r'\b(refund|refunded|reversed|reversal)\b');
final _topUp = _re(r'\badded to\b.*\bwallet\b');
final _paidToMe = _re(r'\b(been paid|paid you)\b');
final _spent = _re(r'\b(paid|debited|payment|spent)\b');
final _moneyIn = _re(r'\b(received|credited)\b');

/// Whole Hindi words. `\b` only knows Latin letters, so the edges are spelled out.
RegExp _hindi(String words) => _re('(?:^|[^\\p{L}\\p{M}])(?:$words)(?![\\p{L}\\p{M}])');

/// Password, cashback, offer, discount, request, due, scheduled and "will be". The Hindi side
/// of [_notAPayment]. "PIN" is left out because real payment alerts warn people not to share it.
final _hindiRefusal = _hindi(
  'ओटीपी|पासवर्ड|कैशबैक|ऑफ\u093C?र|छूट|अनुरोध|देय|निर्धारित|होगा|होगी|होंगे|जाएगा|जाएगी|जाएंगे|जाएँगे',
);

/// Paid, sent, debited, credited, received, refunded and similar.
final _hindiPayment = _hindi(
  'भुगतान|पेमेंट|लेन-?देन|ट्रांजैक्शन|डेबिट|क्रेडिट|जमा|प्राप्त|मिले|भेजे|भेजा|दिए|कटे|कट गए|कट गया'
  '|काटे|काटा|चुकाए|ट्रांसफ\u093C?र|रिफ\u093C?ंड',
);
final _hindiLetter = RegExp(r'\p{Script=Devanagari}', unicode: true);

/// One entry after its alert was updated.
///
/// What is already known stays, gaps are filled, and a payment that went through or failed
/// never goes back to pending. If the two disagree the entry is flagged for the person, and a
/// later copy can't clear the flag. A final amount replaces a pending one, so that agreeing
/// counts what was really paid.
Entry reconcile(Entry known, Entry update) {
  T filled<T>(T a, T b, T missing) => a == missing ? b : a;
  bool differ<T>(T a, T b, T missing) => a != missing && b != missing && a != b;

  final isOver = known.status.isFinal;
  // The app's name goes with its platform, so both come from the same alert.
  final paid = known.paymentPlatform == PaymentPlatform.unknown ? update : known;
  return Entry(
    id: known.id,
    source: known.source,
    paymentPlatform: paid.paymentPlatform,
    paymentApp: paid.paymentApp,
    at: known.at,
    merchant: filled(known.merchant, update.merchant, unknownPayee),
    amountPaise: !isOver && update.status.isFinal ? update.amountPaise : known.amountPaise,
    kind: filled(known.kind, update.kind, EntryKind.unknown),
    status: isOver || update.status == EntryStatus.unknown ? known.status : update.status,
    reference: known.reference ?? update.reference,
    updatedAt: update.at.isAfter(_lastAlertAt(known)) ? update.at : known.updatedAt,
    maybeSameAs: known.maybeSameAs,
    conflicting:
        known.conflicting ||
        update.conflicting ||
        differ(known.merchantKey, update.merchantKey, merchantKeyOf(unknownPayee)) ||
        known.amountPaise != update.amountPaise ||
        differ(known.kind, update.kind, EntryKind.unknown) ||
        differ(known.reference, update.reference, null) ||
        (isOver && update.status.isFinal && known.status != update.status),
  ).withDecisionsOf(known);
}

/// The payments that came from one notification, oldest first. The first has the notification's
/// own ID, and later ones have a number after it.
List<Entry> paymentsFrom(String notificationId, Iterable<Entry> entries) =>
    entries.where((e) => e.id == notificationId || e.id.startsWith('$notificationId-')).toList();

/// The ID for the next payment from a notification that already has [earlier] payments.
String nextPaymentId(String notificationId, List<Entry> earlier) =>
    '$notificationId-${earlier.length + 1}';

DateTime _lastAlertAt(Entry e) => e.updatedAt ?? e.at;

/// Whether an alert posted at [at] is close enough to the last one about [known] to repeat it.
bool isSoonAfter(Entry known, DateTime at) {
  final elapsed = at.difference(_lastAlertAt(known));
  return !elapsed.isNegative && elapsed <= duplicateWindow;
}

/// A notification ID identifies a slot. A post at a new time may be another payment.
Entry placeInNotification(Entry read, Iterable<Entry> entries) {
  final earlier = paymentsFrom(read.id, entries);
  final newest = earlier.lastOrNull;
  if (newest == null) return read;

  for (final previous in earlier) {
    // A refund can quote the purchase reference, even in the very same slot.
    if ((previous.kind == EntryKind.refund) != (read.kind == EntryKind.refund)) continue;
    if (read.reference != null && previous.reference == read.reference) {
      return reconcile(previous, read);
    }
    // Settling a pending payment changes its stored fields. A replay of its first
    // post must not create another pending payment.
    if (previous.updatedAt != null &&
        previous.at == read.at &&
        read.status == EntryStatus.pending &&
        previous.status.isFinal &&
        read.reference == null &&
        previous.amountPaise == read.amountPaise &&
        previous.merchantKey == read.merchantKey &&
        previous.kind == read.kind) {
      return previous;
    }
    if ((previous.at == read.at || previous.updatedAt == read.at) &&
        previous.amountPaise == read.amountPaise &&
        previous.merchantKey == read.merchantKey &&
        previous.reference == read.reference &&
        previous.kind == read.kind &&
        previous.status == read.status &&
        previous.conflicting == read.conflicting) {
      return previous;
    }
  }

  final distinctRefs = newest.reference != null && read.reference != null;
  final sameAmount = newest.amountPaise == read.amountPaise;
  final sameShop = newest.merchantKey == read.merchantKey;
  final plausibleShop =
      sameShop || newest.merchant == unknownPayee || read.merchant == unknownPayee;
  if (!distinctRefs &&
      (newest.status == EntryStatus.pending ||
          (newest.status.isFinal && newest.status != read.status)) &&
      read.status.isFinal &&
      sameAmount &&
      sameShop &&
      newest.merchant != unknownPayee &&
      newest.kind == read.kind &&
      isSoonAfter(newest, read.at)) {
    return reconcile(newest, read);
  }

  final ambiguous = !distinctRefs && (sameAmount || plausibleShop) && newest.kind == read.kind;
  return Entry(
    id: nextPaymentId(read.id, earlier),
    source: read.source,
    paymentPlatform: read.paymentPlatform,
    paymentApp: read.paymentApp,
    at: read.at,
    merchant: read.merchant,
    amountPaise: read.amountPaise,
    kind: read.kind,
    status: read.status,
    reference: read.reference,
    conflicting: read.conflicting,
    maybeSameAs: ambiguous ? newest.id : null,
  );
}

/// Turns one payment alert into an entry, on the phone.
///
/// The text is read and dropped. Only the fields of [Entry] survive, and account digits,
/// payment addresses and balances have no field to land in. When the wording is unclear the
/// entry is marked unknown for the person to sort out.
class AlertParser {
  const AlertParser({required this.allowedSources, required this.newId});

  /// The payment apps a person can choose on Android. `supportedSources` in Kotlin has the same
  /// list. Look up only after the exact source passes the caller's allowlist.
  static const platforms = {
    'com.phonepe.app': PaymentPlatform.phonePe,
    'com.google.android.apps.nbu.paisa.user': PaymentPlatform.googlePay,
    'net.one97.paytm': PaymentPlatform.paytm,
    'in.org.npci.upiapp': PaymentPlatform.bhim,
  };

  /// Apps the person has switched on. Text from any other app is not read.
  final Set<String> allowedSources;
  final String Function() newId;

  /// Reads [text] as one payment, or returns null. The entry gets [id] if there is one.
  Entry? parse({
    required String source,
    required String text,
    required DateTime receivedAt,
    String? id,
    List<String> parts = const [],
  }) {
    if (!allowedSources.contains(source)) return null;
    if (text.length > 600 || _refused(text) || _promotion.hasMatch(text)) return null;
    // The rules below only know English, so they could get a Hindi alert wrong.
    if (_hindiPayment.hasMatch(text)) return null;

    final clean = _withoutPrivateParts(text);
    // The same amount said twice is one amount. An unreadable one counts as different.
    final amounts = {for (final found in _amount.allMatches(clean)) parseRupees(found[1]!)};
    if (amounts.length != 1) return null;
    final paise = amounts.single;
    if (paise == null) return null;

    final kind = _kindOf(clean);
    // Negative phrases like "not debited" do not also assert success.
    final positive = clean.replaceAll(_failed, ' ');
    final confirmed = (kind == EntryKind.refund ? _refundSettled : _confirmed).hasMatch(positive);
    final uncertain = _unconfirmed.hasMatch(clean);
    final outcomes = [_failed.hasMatch(clean), _pending.hasMatch(clean), confirmed];
    final merchants = {
      for (final part in parts) merchantKeyOf(_payeeOf(_withoutPrivateParts(part), kind)),
    }..remove(merchantKeyOf(unknownPayee));
    final references = _reference.allMatches(clean).map((m) => m[1]).toSet();
    final conflicting =
        outcomes.where((present) => present).length > 1 ||
        merchants.length > 1 ||
        references.length > 1 ||
        (_moneyLeft.hasMatch(clean) && _refund.hasMatch(clean)) ||
        (parts.any((part) => _moneyIn.hasMatch(part) && !_moneyLeft.hasMatch(part)) &&
            parts.any(_moneyLeft.hasMatch));

    final status = _failed.hasMatch(clean)
        ? EntryStatus.failed
        : _pending.hasMatch(clean)
        ? EntryStatus.pending
        : confirmed && !uncertain
        ? EntryStatus.settled
        : EntryStatus.unknown;
    // No English payment word, so this may be a balance or a request in Hindi.
    if (kind == EntryKind.unknown && status == EntryStatus.unknown && _hindiLetter.hasMatch(text)) {
      return null;
    }
    return Entry(
      id: id ?? newId(),
      source: EntrySource.alert,
      paymentPlatform: platforms[source] ?? PaymentPlatform.unknown,
      at: receivedAt,
      merchant: kind == EntryKind.topUp ? 'Wallet top-up' : _payeeOf(clean, kind),
      amountPaise: paise,
      kind: kind,
      status: status,
      reference: references.length == 1 ? references.single : null,
      conflicting: conflicting,
    );
  }

  /// Whether text that [parse] couldn't read still seems to report a payment: it names an
  /// amount and says money moved, and it isn't a password, offer, request or future debit.
  bool looksLikePayment(String text) {
    if (_refused(text) || _promotion.hasMatch(text) && !_moneyLeft.hasMatch(text)) return false;
    final clean = _withoutPrivateParts(text);
    return _anyAmount.hasMatch(clean) &&
        [
          _hindiPayment,
          _spent,
          _confirmed,
          _refund,
          _failed,
          _pending,
        ].any((words) => words.hasMatch(clean));
  }

  static bool _refused(String text) => _notAPayment.hasMatch(text) || _hindiRefusal.hasMatch(text);

  static String _withoutPrivateParts(String text) => text
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(_balance, ' ')
      .replaceAll(_address, ' ')
      .replaceAll(_account, ' ');

  static EntryKind _kindOf(String text) {
    if (_refund.hasMatch(text)) return EntryKind.refund;
    if (_topUp.hasMatch(text)) return EntryKind.topUp;
    if (_paidToMe.hasMatch(text)) return EntryKind.income;
    if (_moneyIn.hasMatch(text) && !_moneyLeft.hasMatch(text)) return EntryKind.income;
    if (_spent.hasMatch(text)) return EntryKind.expense;
    if (_moneyIn.hasMatch(text)) return EntryKind.income;
    // "Sent" can mean a shop or a friend, so it is not assumed to be spending.
    return EntryKind.unknown;
  }

  static String _payeeOf(String text, EntryKind kind) {
    final before = switch (kind) {
      EntryKind.refund || EntryKind.income => 'from|by',
      _ => 'to|at',
    };
    final found = _re(
      '\\b(?:$before)\\s+(\\p{L}[\\p{L}\\d&\' -]*?)\\s*'
      '(?=\$|[.,;:₹(]|\\b(?:via|on|is|of|was|has|for|using|with|and|upi|ref|failed|credited'
      '|debited|pending|declined|successful|rs|inr)\\b)',
    ).firstMatch(text);
    final words = (found?[1] ?? '')
        .replaceAll(_longNumber, ' ')
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
        .join(' ');
    if (words.isEmpty) return unknownPayee;
    return words.length > 40 ? words.substring(0, 40).trimRight() : words;
  }
}
