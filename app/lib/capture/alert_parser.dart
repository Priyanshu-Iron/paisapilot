import '../domain/entry.dart';
import '../domain/money.dart';

const unknownPayee = 'Unknown payee';

RegExp _re(String pattern) => RegExp(pattern, caseSensitive: false, unicode: true);

final _notAPayment = _re(
  r'\b(otp|one[- ]time|password|cvv|cashback|offer|discount|coupon|requested|requests?|collect'
  r'|will be|due|scheduled|upcoming|mandate)\b',
);
final _balance = _re(r'\b(?:avl|avbl|available)?\s*bal(?:ance)?\b[^₹\d]*(?:₹|rs\.?|inr)\s*[\d,.]+');
final _address = RegExp(r'\S+@\S+');
final _account = _re(r'(?:\byour\s+)?\b(?:a/c|ac|acct|account)\b\.?\s*(?:no\.?)?\s*[x*]*\d*');
final _amount = _re(r'(?:₹|\brs\.?|\binr)\s*(\d(?:[\d,]*\d)?(?:\.\d+)?)');
final _reference = _re(r'\bref(?:erence)?\b\.?\s*(?:no|number|id)?\b\.?\s*:?\s*(\d{6,20})\b');
final _longNumber = RegExp(r'\d{4,}');

final _failed = _re(r'\b(failed|declined|unsuccessful)\b');
final _pending = _re(r'\b(pending|processing)\b');
final _settled = _re(r'\b(paid|debited|sent|received|credited|added|refunded|refund|successful)\b');

final _refund = _re(r'\b(refund|refunded|reversed|reversal)\b');
final _topUp = _re(r'\badded to\b.*\bwallet\b');
final _paidToMe = _re(r'\b(been paid|paid you)\b');
final _spent = _re(r'\b(paid|debited|payment|spent)\b');
final _moneyIn = _re(r'\b(received|credited)\b');

/// Turns one payment alert into an entry, on the phone.
///
/// The text is read and dropped. Only the fields of [Entry] survive, and account digits,
/// payment addresses and balances have no field to land in. When the wording is unclear the
/// entry is marked unknown for the person to sort out.
class AlertParser {
  const AlertParser({required this.allowedSources, required this.newId});

  /// Apps the person has switched on. Text from any other app is not read.
  final Set<String> allowedSources;
  final String Function() newId;

  Entry? parse({required String source, required String text, required DateTime receivedAt}) {
    if (!allowedSources.contains(source)) return null;
    if (text.length > 600 || _notAPayment.hasMatch(text)) return null;

    final clean = text
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(_balance, ' ')
        .replaceAll(_address, ' ')
        .replaceAll(_account, ' ');
    final amounts = _amount.allMatches(clean).toList();
    if (amounts.length != 1) return null;
    final paise = parseRupees(amounts.single[1]!);
    if (paise == null) return null;

    final kind = _kindOf(clean);
    return Entry(
      id: newId(),
      source: EntrySource.alert,
      at: receivedAt,
      merchant: kind == EntryKind.topUp ? 'Wallet top-up' : _payeeOf(clean, kind),
      amountPaise: paise,
      kind: kind,
      status: _failed.hasMatch(clean)
          ? EntryStatus.failed
          : _pending.hasMatch(clean)
          ? EntryStatus.pending
          : _settled.hasMatch(clean)
          ? EntryStatus.settled
          : EntryStatus.unknown,
      reference: _reference.firstMatch(clean)?[1],
    );
  }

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
