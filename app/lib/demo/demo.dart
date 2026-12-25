import '../app/ledger_controller.dart';
import '../assistant/classify_client.dart';
import '../capture/alert_parser.dart';
import '../data/ledger_store.dart';
import '../domain/entry.dart';
import '../domain/purpose_hints.dart';

/// A made-up week for the browser demo, on a fixed date.
class Demo {
  Demo._(this.now, this._entries);

  factory Demo.fromJson(Map<String, dynamic> json) => Demo._(
    DateTime.parse(json['now'] as String),
    (json['entries'] as List<dynamic>).cast<Map<String, dynamic>>().map(Entry.fromJson).toList(),
  );

  static const _source = 'sample.payments';

  /// Fictional alerts: a shop no rule knows, a transfer that may or may not be spending, a
  /// failed payment, and a password message that must be ignored.
  static const alerts = [
    '₹120.00 paid to SRI PRINT POINT via UPI. UPI Ref 512345678901.',
    'You sent ₹400 to ASHA. UPI Ref 512345678907',
    'Payment of ₹308 to BANYAN BASKET failed. UPI Ref 512345678904',
    '482913 is your OTP to pay ₹120. Do not share it.',
  ];

  final DateTime now;
  final List<Entry> _entries;
  var _played = 0;
  var _ids = 0;

  /// The sample that [playNext] will read, or null when all have been played.
  String? get next => _played < alerts.length ? alerts[_played] : null;

  LedgerController controller({required PurposeHints hints, ClassifyClient? ai}) =>
      LedgerController(
        store: MemoryLedgerStore(LedgerData(entries: _entries)),
        hints: hints,
        clock: () => now,
        newId: () => 'demo-${++_ids}',
        parser: AlertParser(allowedSources: const {_source}, newId: () => 'demo-${++_ids}'),
        ai: ai,
      );

  /// Runs the next sample through the real parser.
  Future<Entry?> playNext(LedgerController controller) => controller.captureAlert(
    source: _source,
    texts: [alerts[_played++]],
    receivedAt: now.subtract(Duration(minutes: 60 - _played)),
  );
}
