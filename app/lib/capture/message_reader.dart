import '../domain/calendar.dart';
import '../domain/candidate.dart';
import '../domain/entry.dart';
import '../domain/money.dart';
import 'alert_parser.dart';
import 'day_reader.dart';

/// A payment in a message that the person shared or pasted. The message itself isn't kept.
///
/// Without [proven] nothing says that the person paid: anyone can recharge a number or pay a bill,
/// and the message goes to its owner. Without [dayKnown] today was used.
typedef MessageRead = ({Candidate payment, bool proven, bool dayKnown});

const _here = 'message';
final _parser = AlertParser(allowedSources: const {_here}, newId: () => _here);

RegExp _re(String pattern) => RegExp(pattern, caseSensitive: false);

/// As much of a message as is looked at. A recharge receipt can list pages of benefits.
const longestMessage = 4000;

/// Said after a payment, and also in place of one, so only the advice is taken out.
final _advice = _re(r"\b(?:never|do not|don['’]t) (?:share|reply|disclose|click) [^.!?\n]*");
final _link = _re(
  r'(?:\bhttps?://|\bwww\.)\S+|\b[\w-]+(?:\.[\w-]+)*\.(?:com|in|co|ly|me|app|io)/\S*',
);

const _money = r'(?:₹|\brs\.?|\binr)\s*\d[\d,]*(?:\.\d+)?';
final _cardNumber = _re(
  r'\bcard\b\s*(?:(?:no|number)\b\.?\s*)?(?:ending\b\s*(?:(?:in|with)\b\s*)?)?[x*]*\d{2,}',
);

/// What is left or still owed, even when a date stands before the amount.
final _left = _re(r'\b(?:avl|avbl|available|(?:total )?outstanding)\b[^₹.;]{0,60}?' + _money);
final _usedAmount = _re('($_money) (?:is |was |has been )?used\\b');

/// An advert says what a card could be used for.
final _usedFor = _re(
  '(\\b(?:can|may|could|to|will|would|should|must) (?:\\w+ )?be )?'
  '\\b(?:is |was |has been )?used for ($_money)',
);

final _recharge = _re(r'\brecharged?\b');
final _bill = _re(
  r'\bbill\b|\breceived (?:your|the) payment\b|\bpayment\b.*\breceived (?:for|towards|against)\b'
  r'|\bthank(?:s| you) for (?:your |the )?payment\b',
);
final _done = _re(
  r'\b(?:success|successful|successfully|completed|recharged|activated)\b'
  r'|\breceived\b.*\bpayment\b|\bpayment\b.*\breceived\b'
  r'|\bthank(?:s| you) for (?:your |the )?(?:payment|recharge)\b',
);
final _notDone = _re(r"\b(?:not|never|yet)\b|n['’]t\b");

/// Only an account's own words, or "you paid", say whose money it was.
final _ownMoney = _re(
  r"\b(?:debited|spent|withdrawn|refund(?:ed)?|reversed|reversal|you(?:['’]ve| have)? paid"
  r'|paid (?:via|from|using|through)|credited (?:to|in) (?:your )?(?:a/c|ac|acct|account|bank))\b',
);
final _card = _re(r'\bcards?\b');

/// Up to four words of a card's name. None of them leads to something else.
const _whose =
    r'(?:your |the )?(?:(?!(?:to|for|towards|at|on|from|using|with|by|via|through)\b)[\w&]+ ){0,4}';

/// The rest of a sentence, but not the part that says whom to call about it.
const _stretch =
    r'(?:(?!\b(?:call|report|contact|block|manage|disputes?|number|back)\b)(?:[^.;!?\n]|\.(?=\d))){0,60}?';

/// The card is what paid. A bank also names one in its warnings, and as what was paid.
final _paidByCard = _re(
  '\\b(?:spent|used|debited|charged|paid|payment|transaction|txn|purchase)\\b$_stretch'
  '\\b(?:on|using|from|with|by|via|through) (?!the (?:back|number)\\b)${_whose}card\\b'
  r'|\bcard (?:is |was |has been )?(?:spent|used|debited|charged)\b',
);

/// A sentence about an amount that says it wasn't charged.
final _notCharged = _re(
  "(?:\\b(?:not|never|cannot|unable)\\b|n['’]t\\b"
  r'|\bno (?:\w+ )?(?:fees?|charges?|amount|money|payment|transaction|interest|surcharge)\b)'
  r'(?:[^.;!?\n]|\.(?=\d)){0,60}?\b(?:charged|used|spent|deducted|levied)\b',
);
final _anyMoney = _re(_money);
final _sentenceEnd = RegExp(r'(?<=[.!?;])\s+|\n+');

/// A message that denies anything is never sure enough to count.
final _denies = _re(r"\b(?:not|never|cannot|unable)\b|n['’]t\b");

/// Cash is spent later, and may be recorded then.
final _cash = _re(r'\b(?:atm|withdrawn|withdrawal|wdl|cash advance)\b');

/// Money that someone sent, whatever for. A biller names the payer's account, "for your bill".
final _toMe = _re(
  "\\byou(?:['’]ve| have)? received (?:(?:a |the )?(?:payment|money|transfer)\\b|$_money)"
  r'|\breceived\b(?:[^.;!?]|\.(?=\d)){0,40}\bfrom (?!you\b|your\b'
  r'|(?:(?:a/c|ac|acct|account)\b *)?[x*]*\d+ for your\b)\w',
);

/// This message is about a password, even if it goes on like a receipt.
final _code = _re(
  r'\bshare (?:this (?:otp|code|password)|the code)\b|\b(?:use|enter) \d{4,8}\b'
  r'|\b\d{4,8} is (?:the|your) (?:\w+ )?(?:code|otp)\b',
);
final _operator = _re(r'\b(jio|airtel|vi|vodafone|bsnl|mtnl)\b');

/// Jio is a first name too, so whatever stands beside it has to be about a phone.
final _isOperator = _re(
  r'^(?:reliance )?(?:jio|airtel|vi|vodafone|bsnl|mtnl)(?: (?:idea|prepaid|postpaid|recharges?|mobile'
  r'|fiber|fibre|broadband|bills?|payments?|digital|infocomm|telecom|india|limited|ltd))*$',
);

/// The payee is only an address or a number, so it may be a person.
final _someone = _re(r'\S@\S|\bto (?:(?:vpa|upi|mobile|number) )*[+x*]*\d');

/// Paying a card's bill, or money put back on a card without saying why. What the card was used for
/// is counted already, so this can't be spending, and it isn't income.
final _cardBill = _re(
  r'\bcredited (?:to|in|on) (?:your )?(?:[\w&]+ ){0,4}card\b'
  r'|\bpayment\b.*\b(?:received|credited)\b.*\bcard\b|\breceived\b.*\bpayment\b.*\bcard\b'
  r'|\bcard (?:bill|payment|dues)\b'
  '|\\b(?:to|for|towards) ${_whose}cards?\\b'
  r'(?=\s*(?:$|[.,;:!(]|(?:via|on|is|was|has|using|from|with|of|successful|successfully'
  r'|a/c|ac|acct|account|services?|ltd|limited)\b))',
);
final _moved = _re(r'\b(?:credited|received|paid|debited|successful|successfully)\b');
final _outcome = _re(
  r'\b(?:failed|failure|declined|unsuccessful|pending|cancell?ed|rejected|refund(?:ed)?|reversed'
  r'|reversal)\b',
);
final _backAgain = _re(r'\b(?:refund(?:ed)?|reversed|reversal)\b');
final _reward = _re(r'\b(?:cashback|rewards?)\b');
final _upi = _re(r'\bupi\b');

/// "Recharge successful", in the operator's own receipt.
final _recharged = _re(
  r'\brecharge (?:of [^!?;]{0,24}? )?(?:is |was |has been )?(?:successful|completed?|done)\b'
  r'|\bsuccessfully recharged\b|\brecharged successfully\b',
);
final _condition = _re(r'\b(?:if|once|when|after|until|unless|only|will|would|can)\b|\?$');
final _receiptId = _re(r'\b(?:transaction|txn|order|reference|ref|payment) (?:id|no|number)\b');
final _secret = _re(
  r'\b(?:otp|one[- ]time|password|passcode|cvv|(?:verification|security) code)\b',
);
final _wentWrong = _re(
  r'\b(?:failed|failure|declined|unsuccessful|pending|processing|cancell?ed|rejected|reversed'
  r"|not (?:been )?(?:successful|completed|recharged)|not yet|could(?:n['’]t| not) be)\b",
);

/// A plan is often named by its price, with no rupee sign. Only its own label makes a number one:
/// a phone number, an ID, a data size and a number of days all look alike.
final _planPrice = _re(
  r'\b(?:plan (?:name|price|amount|mrp)|pack (?:name|price)|mrp|recharge amount)\s*[:=-]\s*'
  r'(?:(?:₹|rs\.?|inr)\s*)?(\d[\d,]{0,5}(?:\.\d{1,2})?)(?![.,\d]*\d)(?![\w/%-])'
  r'(?!\s*(?:[gmkt]b|days?|weeks?|months?|years?|hours?|hrs?|min(?:ute)?s?|sms|%)\b)',
);
const _operators = {
  'jio': 'Jio',
  'airtel': 'Airtel',
  'vi': 'Vi',
  'vodafone': 'Vodafone',
  'bsnl': 'BSNL',
  'mtnl': 'MTNL',
};
final _on = _re(r'(?<!\bas )\bon ');

/// Reads [text] on this device. Null if it is a password, a request, an offer or a reminder, or
/// has no payment that went through.
MessageRead? readMessage(String text, {required DateTime now, required String batch}) {
  if (text.length > longestMessage || _code.hasMatch(text)) return null;
  final unwarned = AlertParser.withoutWarning(text);
  final lines = unwarned
      .replaceAll(_link, ' ')
      .replaceAll(_advice, ' ')
      // "Rs. 299" isn't the end of a sentence.
      .replaceAll(_re(r'\brs\.\s*'), 'Rs ')
      .replaceAll(_cardNumber, 'card')
      .replaceAll(_left, ' ')
      .replaceAll(RegExp(' +'), ' ');
  // "Rs 99 could not be charged", or a fee on some other amount.
  if (lines
      .split(_sentenceEnd)
      .any((line) => _notCharged.hasMatch(line) && _anyMoney.hasMatch(line))) {
    return null;
  }
  // What followed a warning, such as "Not you? Call us. Amount reversed".
  final undone = _outcome.allMatches(text).length > _outcome.allMatches(unwarned).length;
  final plain = lines
      .replaceAll(_re(r'\bcharged (?:to|on)\b'), 'spent on')
      .replaceAllMapped(_usedAmount, (m) => '${m[1]} spent')
      .replaceAllMapped(_usedFor, (m) => m[1] == null ? 'spent ${m[2]}' : m[0]!);
  final said = plain.replaceAll(RegExp(r'\s+'), ' ').trim();
  final today = IstDay.of(now);

  MessageRead found({
    required int? paise,
    required String payee,
    required PaymentDirection direction,
    required EntryKind kind,
    required EntryStatus status,
    required bool proven,
    PaymentPlatform platform = PaymentPlatform.unknown,
    IstDay? day,
    String? reference,
    bool shaky = false,
  }) => (
    payment: Candidate(
      amountPaise: paise,
      direction: direction,
      kind: kind,
      at: (day ?? today).noon,
      timeKnown: false,
      payee: payee,
      source: EntrySource.message,
      platform: platform,
      status: status,
      shaky: shaky,
      batch: batch,
      reference: reference,
    ),
    proven: proven,
    dayKnown: day != null,
  );

  final owned = _ownMoney.hasMatch(said);
  final isRecharge = _recharge.hasMatch(said);

  /// Something was recharged or paid for, but not who paid. Any day in it is more likely when the
  /// plan ends. With several amounts, the plan, the talktime and an offer all look alike.
  MessageRead claimed(Set<int?> amounts, {required String payee, IstDay? day}) => found(
    paise: amounts.length == 1 ? amounts.single : null,
    payee: payee,
    direction: PaymentDirection.outgoing,
    kind: payee == _billPayee ? EntryKind.unknown : EntryKind.expense,
    status: EntryStatus.settled,
    proven: false,
    day: day,
  );

  if (!owned && !undone && _isReceipt(plain, said)) {
    return claimed({
      ...AlertParser.amountsIn(said),
      ..._planPrice.allMatches(said).map((m) => parseRupees(m[1]!)),
    }, payee: _payee(said, isRecharge: true));
  }
  if (said.length > 600 || AlertParser.refuses(said)) return null;

  final day = _on
      .allMatches(said)
      .map((m) => dayOf(said.substring(m.end), today))
      .nonNulls
      .firstOrNull;
  final isCard = _card.hasMatch(said);
  final cardBill = isCard && _cardBill.hasMatch(said) && !_backAgain.hasMatch(said);
  final service = cardBill || (isRecharge || _bill.hasMatch(said)) && !_toMe.hasMatch(said);
  if (service && !owned) {
    final done = cardBill ? _moved : _done;
    if (undone ||
        !done.hasMatch(said) ||
        _notDone.hasMatch(said) ||
        AlertParser.isUnfinished(said) ||
        cardBill && _reward.hasMatch(said)) {
      return null;
    }
    return claimed(
      AlertParser.amountsIn(said),
      payee: cardBill ? _billPayee : _payee(said, isRecharge: isRecharge),
      day: cardBill ? day : null,
    );
  }

  final read = _parser.parse(source: _here, text: said, receivedAt: now);
  if (read == null) {
    if (!_parser.looksLikePayment(said) || AlertParser.isUnfinished(said)) return null;
    return found(
      paise: null,
      payee: unknownPayee,
      direction: PaymentDirection.unknown,
      kind: EntryKind.unknown,
      status: EntryStatus.unknown,
      proven: true,
      day: day,
    );
  }
  final unnamed = read.merchant == unknownPayee;
  final refund = read.kind == EntryKind.refund;
  final cash = _cash.hasMatch(said) && !refund;
  // Next to someone's name, "bill" or "recharge" is only a remark.
  final forService =
      service &&
      (unnamed ? !_someone.hasMatch(text) : _isOperator.hasMatch(read.merchant)) &&
      read.direction == PaymentDirection.outgoing &&
      read.kind == EntryKind.unknown;
  // The parser takes a line break for a space, so a warning on its own line looks like one sentence.
  final withCard = plain.split('\n').any(_paidByCard.hasMatch);
  // A payee that is a card is owed its bill.
  final toCard = cardBill || _card.hasMatch(read.merchant);
  // A denial, or an outcome after the warning, leaves it to the person.
  final unsure = undone || _denies.hasMatch(said);
  // A card pays shops, never people.
  final byCard =
      !toCard &&
      !cash &&
      !unnamed &&
      withCard &&
      read.kind == EntryKind.unknown &&
      !read.conflicting;
  final kind = toCard && !refund
      ? EntryKind.unknown
      : byCard || forService
      ? EntryKind.expense
      : read.kind;
  return found(
    paise: read.amountPaise,
    payee: cardBill
        ? _billPayee
        : forService && unnamed
        ? _payee(said, isRecharge: isRecharge)
        : read.merchant,
    // "Payment reversed" and "refund sent to you" name the purchase, but the money came back.
    direction: refund
        ? PaymentDirection.incoming
        : byCard || cardBill
        ? PaymentDirection.outgoing
        : read.direction,
    kind: kind == EntryKind.expense && (cash || unsure) ? EntryKind.unknown : kind,
    status: read.status,
    platform:
        !toCard &&
            !cash &&
            !_upi.hasMatch(said) &&
            (byCard || isCard && refund || withCard && read.kind == EntryKind.expense)
        ? PaymentPlatform.card
        : PaymentPlatform.unknown,
    proven: true,
    day: day,
    reference: read.reference,
    shaky: read.conflicting || undone,
  );
}

/// Whether [said] is an operator's receipt for a recharge that went through. Its benefits can hold
/// any words, such as "offer" or "will be", so only the sentence that says so has to be plain.
/// [lines] is the same with its line breaks.
bool _isReceipt(String lines, String said) =>
    !_secret.hasMatch(said) &&
    !_wentWrong.hasMatch(said) &&
    (_planPrice.hasMatch(said) || _receiptId.hasMatch(said)) &&
    lines
        .split(_sentenceEnd)
        .map((line) => line.trim())
        .any((line) => _recharged.hasMatch(line) && !_condition.hasMatch(line));

const _billPayee = 'Card bill payment';

String _payee(String text, {required bool isRecharge}) {
  final operator = _operators[_operator.firstMatch(text)?[1]?.toLowerCase()];
  return switch ((operator, isRecharge)) {
    (final name?, true) => '$name Recharge',
    (final name?, false) => '$name Bill',
    (null, true) => 'Recharge',
    (null, false) => 'Bill payment',
  };
}
