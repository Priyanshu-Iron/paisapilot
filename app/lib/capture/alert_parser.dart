import '../domain/entry.dart';
import '../domain/ledger.dart' show duplicateWindow;
import '../domain/money.dart';

export '../domain/entry.dart' show unknownPayee;

RegExp _re(String pattern) => RegExp(pattern, caseSensitive: false, unicode: true);

/// Passwords, requests and debits that have not happened.
final _notAPayment = _re(
  r'\b(otp|one[- ]time|password|cvv|requested|requests?|collect|will be|to be|due|scheduled'
  r'|fraud(?:ulent)?|scam|suspicious|unauthori[sz]ed|tap to pay|pay now|reminder'
  r'|upcoming|verification code|security code|passcode|requesting)\b',
);

/// Usually an advert, but sometimes added to the end of a real payment.
final _promotion = _re(
  r'\b(cashback|offer|discount|coupon|mandate|apply now|pre-?approved|eligible|instant loan'
  r'|invest now|open now|limited period|can be credited|and win|stand a chance'
  r'|credited (?:to your (?:bank )?account )?(?:instantly|in (?:minutes|seconds)|within))\b'
  r'|\bup ?to (?:₹|rs\.?|inr)|(?:₹|\brs\.?|\binr)\s*[\d,.]+ off\b',
);

/// Cashback that has reached the account is money in, and no longer an offer.
final _cashback = _re(
  r'\bcashback(?= (?:of (?:₹|rs\.?|inr)\s*[\d,.]+ )?(?:(?:has been|is|was) )?(?:credited|received) (?:to|in|into) '
  r'(?:your )?(?:bank )?(?:a/c|ac|acct|account)\b)',
);
final _coaxing = _re(
  r'\b(?:get|earn|win|enjoy|grab|avail|up ?to|when|if|once|after|within|every|next|soon)\b'
  r'|\bt ?& ?cs?\b',
);

/// What a bank adds after a real debit. Its warning words describe no fraud, so they mustn't
/// make [_notAPayment] refuse the payment before them.
final _ifNotYou = _re(
  r"\b(?:if (?:this |it )?(?:was |is )?not|if (?:this |it )?(?:wasn|isn)['’]t|not) "
  r'(?:(?:done|made|initiated|authori[sz]ed) by )?you\b(?:(?!₹|\brs\b|\binr\b).)*',
);
final _moneyLeft = _re(r'\b(paid|debited|sent)\b');

/// What is left, or how much may be spent. Never an amount that was paid.
final _balance = _re(
  r'\b(?:avl|avbl|available)?\s*(?:bal(?:ance)?|limit|lmt)\b[^₹\d]*(?:₹|rs\.?|inr)\s*[\d,.]+',
);
final _address = RegExp(r'\S+@\S+');
final _account = _re(r'(?:\byour\s+)?\b(?:a/c|ac|acct|account)\b\.?\s*(?:no\.?)?\s*[x*]*\d*');
final _amount = _re(r'(?:₹|\brs\.?|\binr)\s*(\d(?:[\d,]*\d)?(?:\.\d+)?)');

/// Any mention of rupees, including ways of writing an amount that [_amount] can't read.
final _anyAmount = _re(
  r'(?:₹|\brs\.?|\binr|रु(?:पये|पए)?\.?)\s*[\d०-९]|[\d०-९]\s*(?:rupees?\b|rs\b|रु)',
);
// Only labelled, complete numeric references. Never take a prefix of a longer identifier.
final _reference = _re(
  r'\b(?:utr|ref(?:erence)?|(?:transaction|txn)\s+id)\b\.?\s*'
  r'(?:(?:no|number|id)\b\.?)?\s*[:#-]?\s*(\d{6,20})\b(?![./-]\w)',
);
final _referenceLabel = _re(r'\b(?:utr|ref(?:erence)?|(?:transaction|txn) id)\b');

final _failed = _re(
  r"\b(failed|declined|unsuccessful|cancelled|canceled|rejected"
  r"|(?:not|never|couldn['’]t|wasn['’]t|hasn['’]t|cannot) (?:be |been )?"
  r"(?:successful|paid|debited|sent|transferred|repaid|returned|credited|received|refunded|reversed|completed))\b",
);
final _pending = _re(r'\b(pending|processing)\b');
final _confirmed = _re(
  r'\b(paid|debited|sent|received|credited|transferred|repaid|returned|spent|added|refunded|successful)\b',
);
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
final _bankReceipt = _re(r'\bsent ' + _amount.pattern + r' to your bank account\b');
final _selfSent = _re(r"\b(?:you|we|i)(?: have|['’]ve)?(?: just| successfully)?$");
final _bankSubject = _re(
  r"^(?:money received )?(\p{L}[\p{L}\p{M}'’-]*(?: \p{L}[\p{L}\p{M}'’-]*){0,3}?)(?: has)?$",
);
final _notSender = _re(
  r"\b(?:not|never|\w+n['’]t|cannot|bank|account|upi|phonepe|received|from|by|and|alert)\b",
);
final _paidToMe = _re(
  r'\b(?:you (?:have been|were) paid|payment to you|(?:paid|sent|transferred|returned|repaid) (?:to )?you|'
  r'(?:paid|sent|transferred|returned|payment of) (?:₹|rs\.?|inr)\s*[\d,.]+ to you)\b',
);
final _outgoing = _re(
  r'\b(?:paid|debited|sent|spent|transferred|repaid|returned|purchase|'
  r'payment (?:of )?(?:(?:₹|rs\.?|inr)\s*[\d,.]+ )?to)\b',
);
final _transfer = _re(r'\btransferred (?:to|(?:₹|rs\.?|inr)\s*[\d,.]+ to)\b');
final _paymentWord = _re(r'\b(?:upi|payment|transaction|transfer|repayment|purchase|reversal)\b');

/// "Transfer of ₹500" or "₹500 payment" names a payment that was made, even with no verb. An advert
/// also says "transfer", but about money that could move.
final _described = _re(
  '\\b(?:(?:payment|transaction|repayment|purchase)(?: of| for)?|transfer of) ${_amount.pattern}'
  '|${_amount.pattern} (?:\\w+ )?(?:payment|transaction|transfer|repayment|purchase)\\b',
);

/// Money moved, but too few alerts say it like this to know what else they mean by it.
final _taken = _re(r'\b(?:deducted|withdrawn|charged|executed|processed|settled)\b');
final _invitation = _re(
  r'\b(?:make|do|complete|every|each|next|first|earn|win|awaits?|unlock|claim)\b|\bt ?& ?cs?\b',
);

/// A voucher or reward that someone got. It isn't money, unless it went to a bank account.
final _reward = () {
  const gift =
      r'(?:e-?)?(?:gift )?(?:vouchers?|gift cards?|rewards?(?: points?)?|scratch cards?)\b';
  // "₹500 from Fern Gift Cards" and "₹500 for a voucher" are money.
  const kind = r'(?:(?!(?:from|by|for|to|towards|at|on|and|via|cash)\b)[\p{L}&-]+ ){0,3}';
  const banked =
      r'(?![^.!?]{0,30}\b(?:to|in|into) (?:your )?'
      r'(?:bank (?:a/c|account)|(?:a/c|ac|acct|account) (?:no\.? ?)?[x*]+\d))';
  final amount = _amount.pattern;
  return _re(
    '\\b(?:received|won|earned|got) (?:(?:an?|your|the) )?(?:$amount )?$kind$gift'
    '(?: (?:of|worth) $amount)?$banked'
    '|(?:$amount $kind$gift|\\b$gift (?:of|worth) $amount) (?:(?:has|have) been |is |was )?'
    '(?:credited|added|sent|received|issued|activated|unlocked)\\b$banked',
  );
}();
final _return = _re(r'\b(?:repaid|repayment|paid back|sent back|returned|back to|p2p)\b');
final _purchase = _re(r'\b(?:purchase|purchased|spent|merchant payment|payment to merchant)\b');
// A bare personal name or an unreadable payee is insufficient evidence of a purchase.
final _business = _re(
  r'\b(?:shop|store|mart|market|basket|stall|café|cafe|restaurant|canteen|metro|'
  r'pharmacy|supermarket|bakery|print point|cinema|hotel|services|ltd|limited|'
  // "Asha Petrol" could be how a person is saved, so the word alone isn't enough.
  r'fuels|(?:petrol|fuel) (?:pump|bunk|station)|'
  r'petroleums?(?: (?:products|corporation|company|dealers|agency|agencies))?)$',
);

/// Names that say what is sold, so they are no person's. "Asha Tea" could be how someone is saved,
/// so such a word needs a place next to it.
final _foodPlace = _re(
  r'\b(?:bir[iy]?yani|briyani|chaap|momos?|dosa|idli|pizza|burgers?|parathas?|samosa|kulfi|lassi|'
  r'mithai|dhaba|bhojnalaya|eatery|swiggy|zomato)\b|'
  r'\b(?:juice|tea|chai|coffee|snacks?|food) (?:corner|point|centre|center|house|bar|junction)$|'
  r'\b(?:sweets|bakers)$',
);
final _debitCredit = _re(r'\bdebited (?:from )?\s*and credited to\b');
final _spent = _re(r'\b(paid|debited|payment|spent)\b');
final _sent = _re(r'\bsent\b');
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
  final paid = known.recordedPlatform == PaymentPlatform.unknown ? update : known;
  return Entry(
    id: known.id,
    source: known.source,
    alertSource: known.alertSource ?? update.alertSource,
    paymentPlatform: paid.recordedPlatform,
    paymentApp: paid.recordedApp,
    at: known.at,
    merchant: filled(known.recordedMerchant, update.recordedMerchant, unknownPayee),
    amountPaise: !isOver && update.status.isFinal ? update.amountPaise : known.recordedAmountPaise,
    kind: filled(known.kind, update.kind, EntryKind.unknown),
    status: isOver || update.status == EntryStatus.unknown ? known.status : update.status,
    direction: filled(known.direction, update.direction, PaymentDirection.unknown),
    reference: known.reference ?? update.reference,
    updatedAt: update.at.isAfter(_lastAlertAt(known)) ? update.at : known.updatedAt,
    maybeSameAs: known.maybeSameAs,
    alsoFrom: known.alsoFrom,
    conflicting:
        known.conflicting ||
        update.conflicting ||
        differ(known.recordedKey, update.recordedKey, merchantKeyOf(unknownPayee)) ||
        known.recordedAmountPaise != update.amountPaise ||
        differ(known.direction, update.direction, PaymentDirection.unknown) ||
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
        previous.recordedAmountPaise == read.amountPaise &&
        previous.recordedKey == read.recordedKey &&
        previous.kind == read.kind) {
      return previous;
    }
    if ((previous.at == read.at || previous.updatedAt == read.at) &&
        previous.recordedAmountPaise == read.amountPaise &&
        previous.recordedKey == read.recordedKey &&
        previous.reference == read.reference &&
        previous.kind == read.kind &&
        previous.status == read.status &&
        previous.conflicting == read.conflicting) {
      return previous;
    }
  }

  final distinctRefs = newest.reference != null && read.reference != null;
  final sameAmount = newest.recordedAmountPaise == read.amountPaise;
  final sameShop = newest.recordedKey == read.recordedKey;
  final plausibleShop =
      sameShop || newest.recordedMerchant == unknownPayee || read.recordedMerchant == unknownPayee;
  if (!distinctRefs &&
      (newest.status == EntryStatus.pending ||
          (newest.status.isFinal && newest.status != read.status)) &&
      read.status.isFinal &&
      sameAmount &&
      sameShop &&
      newest.recordedMerchant != unknownPayee &&
      newest.kind == read.kind &&
      isSoonAfter(newest, read.at)) {
    return reconcile(newest, read);
  }

  final ambiguous = !distinctRefs && (sameAmount || plausibleShop) && newest.kind == read.kind;
  return Entry(
    id: nextPaymentId(read.id, earlier),
    source: read.source,
    alertSource: read.alertSource,
    paymentPlatform: read.paymentPlatform,
    paymentApp: read.paymentApp,
    at: read.at,
    merchant: read.merchant,
    amountPaise: read.amountPaise,
    kind: read.kind,
    status: read.status,
    reference: read.reference,
    direction: read.direction,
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

  /// The UPI apps a person can choose on Android. Look up only after the exact source passes the
  /// caller's allowlist.
  static const platforms = {
    'com.phonepe.app': PaymentPlatform.phonePe,
    'com.google.android.apps.nbu.paisa.user': PaymentPlatform.googlePay,
    'net.one97.paytm': PaymentPlatform.paytm,
    'in.org.npci.upiapp': PaymentPlatform.bhim,
  };

  /// Bank apps a person can choose, one by one. A bank reports a debit whichever UPI app made the
  /// payment, so these never fill in Paid via. [Entry.alertSource] keeps which bank it was.
  static const bankApps = {
    'com.kotak811mobilebankingapp.instantsavingsupiscanandpayrecharge': 'Kotak811',
    'com.msf.kbank.mobile': 'Kotak Bank (Old)',
    'com.sbi.lotusintouch': 'YONO SBI',
    'com.hdfcbank.android.now': 'HDFC Bank App',
    'com.csam.icici.bank.imobile': 'ICICI iMobile',
    'com.axis.mobile': 'Axis Mobile',
  };

  /// Every app whose alerts can be read. `supportedSources` in Kotlin and the manifest have the
  /// same list, and a test compares them.
  static final sources = {...platforms.keys, ...bankApps.keys};

  static String? nameOf(String source) => platforms[source]?.label ?? bankApps[source];

  /// Apps the person has switched on. Text from any other app is not read.
  final Set<String> allowedSources;
  final String Function() newId;

  /// A non-summary can repeat its body inside expanded text. Split only two
  /// independently complete lines, never a direction or reference on its own.
  List<Entry> parsePair({
    required String source,
    required List<String> parts,
    required DateTime receivedAt,
    String? id,
  }) {
    if (!allowedSources.contains(source)) return const [];
    final text = parts.join(' ');
    if (text.length > 600 || _refused(text) || _isPromotion(text)) return const [];
    final lines = parts.expand((p) => p.split('\n')).map((line) => line.trim()).toSet()
      ..removeAll({'', 'Payment', 'Payments', 'UPI', 'PhonePe', 'Payment successful'});
    if (lines.length != 2 || !lines.every(_reference.hasMatch)) return const [];
    final entries = <Entry>[];
    for (final line in lines) {
      final e = parse(
        source: source,
        text: line,
        receivedAt: receivedAt,
        id: id ?? entries.firstOrNull?.id,
      );
      if (e == null ||
          e.status != EntryStatus.settled ||
          e.conflicting ||
          e.reference == null ||
          e.direction == PaymentDirection.unknown ||
          e.kind == EntryKind.refund ||
          e.kind == EntryKind.topUp) {
        return const [];
      }
      entries.add(e);
    }
    return entries.first.reference != entries.last.reference &&
            entries.first.direction != entries.last.direction
        ? entries
        : const [];
  }

  /// Reads [text] as one payment, or returns null. The entry gets [id] if there is one.
  Entry? parse({
    required String source,
    required String text,
    required DateTime receivedAt,
    String? id,
    List<String> parts = const [],
  }) {
    if (!allowedSources.contains(source)) return null;
    if (text.length > 600 || _refused(text) || _isPromotion(text)) return null;
    // The rules below only know English, so they could get a Hindi alert wrong.
    if (_hindiPayment.hasMatch(text)) return null;

    final clean = _withoutPrivateParts(text);
    // The same amount said twice is one amount. An unreadable one counts as different.
    final amounts = {for (final found in _amount.allMatches(clean)) parseRupees(found[1]!)};
    if (amounts.length != 1) return null;
    final paise = amounts.single;
    if (paise == null) return null;

    if (![_confirmed, _failed, _pending, _refund].any((r) => r.hasMatch(clean)) &&
        !(_paymentWord.hasMatch(clean) && (_taken.hasMatch(clean) || _reference.hasMatch(text))) &&
        !(_described.hasMatch(clean) && !_invitation.hasMatch(clean))) {
      return null;
    }

    final lines = (parts.isEmpty ? [text] : parts)
        .expand((part) => part.split('\n'))
        .map(_readLine)
        .toList();
    // Keep phrase boundaries. A body ending in "paid" and a new line starting
    // with "You received" must not become the single phrase "paid you".
    final incoming = lines.any(
      (line) =>
          line.bankSender != null ||
          _paidToMe.hasMatch(line.text) ||
          _moneyIn.hasMatch(line.text.replaceAll(_debitCredit, 'debited to')),
    );
    final outgoing = lines.any((line) => _outgoing.hasMatch(line.text.replaceAll(_paidToMe, ' ')));
    final mixed = incoming && outgoing;
    final direction = mixed
        ? PaymentDirection.unknown
        : incoming
        ? PaymentDirection.incoming
        : outgoing
        ? PaymentDirection.outgoing
        : PaymentDirection.unknown;
    final refund = _refund.hasMatch(clean);
    final names = <String, String>{};
    for (final line in lines) {
      final name = line.bankSender ?? _payeeOf(line.text, incoming || refund);
      if (name != unknownPayee) names[merchantKeyOf(name)] = name;
    }
    final merchant = mixed ? unknownPayee : names.values.singleOrNull ?? unknownPayee;
    final kind = mixed ? EntryKind.unknown : _kindOf(clean, merchant, incoming);
    // Negative phrases like "not debited" do not also assert success.
    final positive = clean.replaceAll(_failed, ' ');
    final confirmed = (kind == EntryKind.refund ? _refundSettled : _confirmed).hasMatch(positive);
    final uncertain = _unconfirmed.hasMatch(clean);
    final outcomes = [_failed.hasMatch(clean), _pending.hasMatch(clean), confirmed];
    // Redaction must not turn a nearby account number into a labelled reference.
    final references = _reference
        .allMatches(text.replaceAll(_address, '•'))
        .map((m) => m[1])
        .toSet();
    final conflicting =
        outcomes.where((present) => present).length > 1 ||
        names.length > 1 ||
        references.length > 1 ||
        (outgoing && refund) ||
        mixed;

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
      alertSource: source,
      paymentPlatform: platforms[source] ?? PaymentPlatform.unknown,
      at: receivedAt,
      merchant: kind == EntryKind.topUp ? 'Wallet top-up' : merchant,
      direction: direction,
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
    if (_refused(text) || _isPromotion(text) && !_moneyLeft.hasMatch(text)) return false;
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

  /// [text] without "Not you? Block your card …". Those words say nothing about the payment.
  static String withoutWarning(String text) => text.replaceAll(_ifNotYou, ' ');

  /// Whether [text] is a password, a request, or something that hasn't happened.
  static bool refuses(String text) => _refused(text);

  /// Whether [text] says that a payment failed, or hasn't gone through yet.
  static bool isUnfinished(String text) =>
      [_failed, _pending, _unconfirmed].any((words) => words.hasMatch(text));

  /// Every different amount in [text], without balances. Null stands for one that isn't exact.
  static Set<int?> amountsIn(String text) => {
    for (final found in _amount.allMatches(_withoutPrivateParts(text))) parseRupees(found[1]!),
  };

  static bool _isPromotion(String text) => _promotion.hasMatch(
    _coaxing.hasMatch(text)
        ? text
        : text.replaceAll(RegExp(r'\s+'), ' ').replaceAll(_cashback, ' '),
  );

  static bool _refused(String text) =>
      _notAPayment.hasMatch(text.replaceAll(_ifNotYou, ' ')) || _hindiRefusal.hasMatch(text);

  // Match before account redaction removes the recipient. Only this particular
  // "sent" is incoming. Other verbs on the line still count as evidence.
  static ({String text, String? bankSender}) _readLine(String raw) {
    final line = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    final receipt = _bankReceipt.firstMatch(line);
    if (receipt != null) {
      final prefix = line.substring(0, receipt.start).trim();
      if (!_selfSent.hasMatch(prefix)) {
        // Never search the destination details for a name, even after "by" or "from".
        final subject = _bankSubject.firstMatch(prefix)?[1];
        return (
          text: _withoutPrivateParts(line.replaceRange(receipt.start, receipt.end, ' • ')),
          bankSender: subject == null || _notSender.hasMatch(subject)
              ? unknownPayee
              : _name(subject),
        );
      }
    }
    return (text: _withoutPrivateParts(line), bankSender: null);
  }

  static String _withoutPrivateParts(String text) => text
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(_reward, ' ')
      .replaceAll(_balance, ' ')
      .replaceAll(_address, ' ')
      .replaceAll(_account, ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static EntryKind _kindOf(String text, String merchant, bool incoming) {
    if (_refund.hasMatch(text)) return EntryKind.refund;
    if (_topUp.hasMatch(text)) return EntryKind.topUp;
    if (incoming) return EntryKind.income;
    if (_return.hasMatch(text) || _transfer.hasMatch(text)) {
      return EntryKind.transfer;
    }
    if (_purchase.hasMatch(text) ||
        _spent.hasMatch(text) && _business.hasMatch(merchant) ||
        (_spent.hasMatch(text) || _sent.hasMatch(text)) && _foodPlace.hasMatch(merchant)) {
      return EntryKind.expense;
    }
    return EntryKind.unknown;
  }

  static String _payeeOf(String text, bool incoming) {
    final before = incoming ? 'from|by' : 'to|at';
    text = text.replaceAll(_reference, '.').split(_referenceLabel).first.trim();
    final found = _re(
      '\\b(?:$before)\\s+(\\p{L}[\\p{L}\\p{M}&\' -]*?)\\s*'
      '(?=\$|[.,;:₹(]|\\b(?:via|on|is|of|was|has|for|using|with|and|upi|failed|credited'
      '|paid|sent|received|debited|pending|declined|successful|successfully|rs|inr)\\b)',
    ).firstMatch(text);
    // Only take a subject when it is directly attached to an explicit "paid you".
    final subject = incoming
        ? _re(
            r"^([\p{L}\p{M}][\p{L}\p{M}'-]*(?: [\p{L}\p{M}'-]+){0,3}?) (?:has )?(?:sent|paid) you\b",
          ).firstMatch(text)
        : null;
    return _name(found?[1] ?? subject?[1] ?? '');
  }

  static String _name(String name) {
    // "to VPA asha@okbank" has no name once the address is gone.
    final words = name
        .replaceFirst(_re(r'^vpa\b'), '')
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
        .join(' ');
    if (words.isEmpty ||
        _re(
          r'^(?:you|your|me|wallet|bank|upi|account|pay|the|via|has|payment|money|amount|someone|unknown|to|from)\b',
        ).hasMatch(words)) {
      return unknownPayee;
    }
    return words.length > 40 ? words.substring(0, 40).trimRight() : words;
  }
}
