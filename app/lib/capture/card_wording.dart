RegExp _re(String pattern) => RegExp(pattern, caseSensitive: false);

/// Up to four words of a card's name. None of them leads to something else.
const _whose =
    r'(?:your |the )?(?:(?!(?:to|for|towards|at|on|from|using|with|by|via|through)\b)[\w&]+ ){0,4}';

/// The rest of a sentence, but not the part that says whom to call about it.
const _stretch =
    r'(?:(?!\b(?:call|report|contact|block|manage|disputes?|number|back)\b)(?:[^.;!?\n]|\.(?=\d))){0,60}?';

/// The card is what paid. A bank also names one in its warnings, and as what was paid.
final paidByCard = _re(
  '\\b(?:spent|used|debited|charged|paid|payment|transaction|txn|purchase)\\b$_stretch'
  '\\b(?:on|using|from|with|by|via|through) (?!the (?:back|number)\\b)${_whose}card\\b'
  r'|\bcard payment (?:of )?(?:₹|rs\.?|inr)\s*[\d,.]+ (?:to|at)\b'
  r'|\bcard (?:is |was |has been )?(?:spent|used|debited|charged)\b',
);

/// Paying a card's bill, or money put back on a card without saying why. What the card was used for
/// is counted already, so this can't be spending, and it isn't income.
final cardBillWording = _re(
  r'\bcredited (?:to|in|on) (?:your )?(?:[\w&]+ ){0,4}card\b'
  r'|\bpayment\b.*\b(?:received|credited)\b.*\bcard\b|\breceived\b.*\bpayment\b.*\bcard\b'
  r'|\bcard (?:bill|payment|dues)\b'
  '|\\b(?:to|for|towards) ${_whose}cards?\\b'
  r'(?=\s*(?:$|[.,;:!(]|(?:via|on|is|was|has|using|from|with|of|successful|successfully'
  r'|a/c|ac|acct|account|services?|ltd|limited)\b))',
);

// An alert can describe paying a merchant as a "card payment". Require
// evidence that the card itself was paid before treating it as a transfer.
final explicitCardBill = _re(
  r'^credit card payment$|\bcard (?:bill|dues|repayment)\b|\b(?:towards|against) (?:your )?(?:credit )?card\b'
  r'|\b(?:debited|paid)\b.*\bfor (?:your )?credit card\b',
);
final _giftCard = _re(r'\bgift cards?\b');
final _merchantPayment = _re(
  r'\bcard payment (?:of )?(?:₹|rs\.?|inr)\s*[\d,.]+ (?:to|at) (?!your (?:credit )?card\b)[a-z]',
);
bool isCardRepayment(String text) =>
    explicitCardBill.hasMatch(text) ||
    (cardBillWording.hasMatch(text) &&
        !_giftCard.hasMatch(text) &&
        !_merchantPayment.hasMatch(text));
