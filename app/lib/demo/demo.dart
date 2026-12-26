import '../domain/entry.dart';

/// A made-up week for the browser demo, on a fixed date, with a few earlier café visits.
class Demo {
  Demo._(this.now, this.entries);

  factory Demo.fromJson(Map<String, dynamic> json) =>
      Demo._(DateTime.parse(json['now'] as String), [
        for (final part in ['earlier_visits', 'entries'])
          for (final e in json[part] as List<dynamic>) Entry.fromJson(e as Map<String, dynamic>),
      ]);

  /// Fictional alerts: a shop no rule knows, a transfer that may or may not be spending, a
  /// failed payment, and a password message that must be ignored.
  static const alerts = [
    '₹120.00 paid to SRI PRINT POINT via UPI. UPI Ref 512345678901.',
    'You sent ₹400 to ASHA. UPI Ref 512345678907',
    'Payment of ₹308 to BANYAN BASKET failed. UPI Ref 512345678904',
    '482913 is your OTP to pay ₹120. Do not share it.',
  ];

  /// When alert number [index] arrives. All of them are in the last hour of the week.
  DateTime alertTime(int index) => now.subtract(Duration(minutes: 59 - index));

  /// The demo's clock never moves.
  final DateTime now;
  final List<Entry> entries;

  bool isIn(List<Entry> ledger) => ledger.any((e) => e.id == entries.first.id);
}
