import '../domain/entry.dart';
import '../domain/money.dart';

const unknownPayee = 'Unknown payee';

RegExp _re(String pattern) => RegExp(pattern, caseSensitive: false, unicode: true);

/// Passwords, requests and debits that have not happened.
final _notAPayment = _re(
  r'\b(otp|one[- ]time|password|cvv|requested|requests?|collect|will be|to be|due|scheduled'
  r'|upcoming)\b',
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

final _failed = _re(r'\b(failed|declined|unsuccessful|not successful)\b');
final _pending = _re(r'\b(pending|processing)\b');
final _settled = _re(r'\b(paid|debited|sent|received|credited|added|refunded|refund|successful)\b');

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
  return Entry(
    id: known.id,
    source: known.source,
    paymentPlatform: filled(known.paymentPlatform, update.paymentPlatform, PaymentPlatform.unknown),
    at: known.at,
    merchant: filled(known.merchant, update.merchant, unknownPayee),
    amountPaise: !isOver && update.status.isFinal ? update.amountPaise : known.amountPaise,
    kind: filled(known.kind, update.kind, EntryKind.unknown),
    status: isOver || update.status == EntryStatus.unknown ? known.status : update.status,
    reference: known.reference ?? update.reference,
    conflicting:
        known.conflicting ||
        known.amountPaise != update.amountPaise ||
        differ(known.kind, update.kind, EntryKind.unknown) ||
        differ(known.reference, update.reference, null) ||
        (isOver && update.status.isFinal && known.status != update.status),
  ).withDecisionsOf(known);
}

/// Turns one payment alert into an entry, on the phone.
///
/// The text is read and dropped. Only the fields of [Entry] survive, and account digits,
/// payment addresses and balances have no field to land in. When the wording is unclear the
/// entry is marked unknown for the person to sort out.
class AlertParser {
  const AlertParser({required this.allowedSources, required this.newId});

  // Look up only after the exact source passes the caller's allowlist.
  static const _platforms = {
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
    final status = _failed.hasMatch(clean)
        ? EntryStatus.failed
        : _pending.hasMatch(clean)
        ? EntryStatus.pending
        : _settled.hasMatch(clean)
        ? EntryStatus.settled
        : EntryStatus.unknown;
    // No English payment word, so this may be a balance or a request in Hindi.
    if (kind == EntryKind.unknown && status == EntryStatus.unknown && _hindiLetter.hasMatch(text)) {
      return null;
    }
    return Entry(
      id: id ?? newId(),
      source: EntrySource.alert,
      paymentPlatform: _platforms[source] ?? PaymentPlatform.unknown,
      at: receivedAt,
      merchant: kind == EntryKind.topUp ? 'Wallet top-up' : _payeeOf(clean, kind),
      amountPaise: paise,
      kind: kind,
      status: status,
      reference: _reference.firstMatch(clean)?[1],
    );
  }

  /// Whether text that [parse] couldn't read still seems to report a payment: it names an
  /// amount and says money moved, and it isn't a password, offer, request or future debit.
  bool looksLikePayment(String text) {
    if (_refused(text) || _promotion.hasMatch(text) && !_moneyLeft.hasMatch(text)) return false;
    final clean = _withoutPrivateParts(text);
    return _anyAmount.hasMatch(clean) &&
        [_hindiPayment, _spent, _settled, _failed, _pending].any((words) => words.hasMatch(clean));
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
