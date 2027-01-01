import '../capture/message_reader.dart';
import '../domain/entry.dart';
import '../domain/ledger.dart';
import '../domain/purpose_hints.dart';

/// Only invented headers. No phone numbers, wildcard suffixes or sender discovery.
enum Issuer {
  bank('LABBANK', 'Sample Bank'),
  card('LABCARD', 'Sample Card');

  const Issuer(this.header, this.label);
  final String header;
  final String label;
}

enum History {
  off(0),
  week(7),
  month(30);

  const History(this.days);
  final int days;
}

/// A test source supplies a body only after issuer and time checks. Never held
/// by the session, including while paused. No Android adapter exists.
typedef SampleSms = ({String sender, DateTime at, String Function() body});

class SmsSession {
  SmsSession(this._clock, this._hints);
  final DateTime Function() _clock;
  final PurposeHints _hints;
  Set<Issuer> _issuers = const {};
  DateTime? _since;
  bool _paused = false;
  final _records = <Entry>[];
  final _reporters = <String, Issuer>{};

  bool get paused => _paused;
  bool get following => _since != null;
  Set<Issuer> get issuers => _issuers;
  Issuer? reporter(String id) => _reporters[id];

  /// Also accepts synthetic alerts and statement lines for reconciliation tests.
  Ledger preview([List<Entry> other = const []]) =>
      Ledger.resolve([...other, ..._records], rules: const {}, hints: _hints);

  /// One synchronous, bounded import. History is never a standing permission.
  void approve({
    required Set<Issuer> issuers,
    required History history,
    required bool future,
    Iterable<SampleSms> samples = const [],
  }) {
    if (issuers.isEmpty || (history == History.off && !future)) {
      throw ArgumentError('Select an issuer and a purpose');
    }
    final now = _clock();
    _issuers = Set.unmodifiable(issuers);
    _paused = false;
    _since = future ? now : null;
    if (history == History.off) return;
    final from = now.subtract(Duration(days: history.days));
    for (final sample in samples) {
      if (!sample.at.isBefore(from) && sample.at.isBefore(now)) _read(sample);
    }
  }

  void pause() {
    if (following) _paused = true;
  }

  void resume() {
    if (!_paused) return;
    _since = _clock();
    _paused = false;
  }

  void revoke() {
    _issuers = const {};
    _since = null;
    _paused = false;
    _records.clear();
    _reporters.clear();
  }

  void receive(SampleSms sample) {
    final since = _since;
    if (_paused || since == null || sample.at.isBefore(since) || sample.at.isAfter(_clock())) {
      return;
    }
    _read(sample);
  }

  void _read(SampleSms sample) {
    final issuer = _issuers.where((i) => i.header == sample.sender).singleOrNull;
    if (issuer == null) return;
    final entry = _payment(sample.body(), sample.at, 'sample-${_records.length}');
    if (entry == null) return;
    _records.add(entry);
    _reporters[entry.id] = issuer;
  }
}

// Accept only the lab's full transaction templates. A registered-looking
// sender and a rupee sign alone cannot turn conversation into a payment.
const _amount = r'(?:₹|Rs\.?|INR) ?\d[\d,]*(?:\.\d{1,2})?';
const _place = r"[a-z][a-z &'’-]{0,39}";
const _digits = r' [x*]{2,8}\d{4}';
const _mask = '(?:$_digits)?';
final _posted = RegExp(
  '^(?:'
  '$_amount spent on your credit card$_mask at $_place|'
  '$_amount debited from a/c$_mask to $_place|'
  '$_amount debited from a/c$_mask towards credit card bill|'
  'Payment of $_amount received towards your credit card$_mask|'
  'Refund of $_amount from $_place credited to your (?:credit card|account)$_mask|'
  '$_amount credited to your account$_mask by $_place'
  r')(?:\. (?:Ref|UTR) \d{12})?\.?$',
  caseSensitive: false,
);
final _exclude = RegExp(
  r'\b(?:otp|one[- ]time|pin|code|password|passcode|cvv|voucher|coupon|reward|offer|cashback|pending|failed|rejected|declined)\b',
  caseSensitive: false,
);
final _masked = RegExp(_digits, caseSensitive: false);

Entry? _payment(String text, DateTime at, String id) {
  if (text.length > 240 || _exclude.hasMatch(text) || !_posted.hasMatch(text)) return null;
  final clean = text.replaceAll(_masked, '');
  final read = readMessage(clean, now: at, batch: id);
  if (read == null) return null;
  final c = read.payment;
  final bill = c.payee == cardBillPayee;
  if ((!bill && !read.proven) ||
      c.shaky ||
      c.amountPaise == null ||
      c.status != EntryStatus.settled ||
      c.direction == PaymentDirection.unknown) {
    return null;
  }
  return Entry(
    id: id,
    source: EntrySource.message,
    at: at,
    merchant: c.payee,
    amountPaise: c.amountPaise!,
    kind: bill ? EntryKind.transfer : c.kind ?? EntryKind.unknown,
    status: c.status,
    // The card issuer acknowledges receipt. The corresponding bank
    // debit is the other side of that transfer.
    direction: bill && text.toLowerCase().startsWith('payment of ')
        ? PaymentDirection.incoming
        : c.direction,
    reference: c.reference,
    paymentPlatform: c.platform,
  );
}
