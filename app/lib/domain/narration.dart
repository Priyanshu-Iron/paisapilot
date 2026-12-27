/// Finds who was paid in a bank's own line about a payment.
library;

import 'entry.dart';

/// Where such a line starts, and what it puts between its parts: `UPI/`, `UPI-`, `NEFT CR-`.
final _channel = RegExp(
  r'(?:^|[\s/-])(?:UPI|IMPS|NEFT|RTGS|BIL)(?: (?:CR|DR|IN|OUT))?([/-])',
  caseSensitive: false,
);
final _edges = RegExp(r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$', unicode: true);

/// An account, a reference, a branch code or a time.
final _number = RegExp(r'\d{6}|^[xX*\d:]+$|^[A-Z]{4}0[A-Z\d]{6}$', caseSensitive: false);
final _bank = RegExp(r'\bBANK\b', caseSensitive: false);

/// Parts that say how the money moved or which bank it went to, never who got it.
const _notNames = {
  'UPI', 'IMPS', 'NEFT', 'RTGS', 'MMT', 'CR', 'DR', 'P2M', 'P2P', 'P2A', 'P2V', 'PAY', 'PAYMENT', //
  'MOB',
  'ONL',
  'PAID',
  'SENT',
  'TRANSFER',
  'TFR',
  'COLLECT',
  'MANDATE',
  'NA',
  'NULL',
  'SBI',
  'ICI',
  'HDF',
  'AXI',
  // The first four letters of the branch codes of the larger banks.
  'SBIN', 'HDFC', 'ICIC', 'UTIB', 'KKBK', 'PUNB', 'YESB', 'BARB', 'CNRB', 'UBIN', 'IDIB', 'IOBA', //
  'BKID', 'IDFB', 'INDB', 'FDRL', 'AIRP', 'PYTM', 'CBIN', 'UCBA', 'MAHB', 'PSIB', 'IBKL', 'RATN', //
  'KARB', 'KVBL', 'SIBL', 'TMBL', 'DCBL', 'BDBL', 'AUBL', 'JAKA', 'DLXB', 'CSBK', 'CIUB', 'ESFB', //
  'UJVN', 'JSFB', 'FINO', 'IPOS', 'JIOP', 'NSPB', 'SCBL', 'CITI', 'HSBC', 'DBSS', 'NKGS', 'SRCB',
};

/// The name in a line such as `UPI/MIRA FERN/SBIN/UPI`. [unknownPayee] if it names nobody, and null
/// if [text] isn't such a line, as with any ordinary shop name.
String? nameInNarration(String text) {
  final start = _channel.firstMatch(text);
  if (start == null) return null;
  // The payment address belongs to whoever was paid. What follows it is a note or their bank.
  final parts = [
    for (final part in text.substring(start.end).split('@').first.split(start[1]!))
      part.replaceAll(_edges, ''),
  ];
  final last = parts.length - 1;
  final name = parts.indexed
      .where(
        (p) =>
            p.$2.length > 1 &&
            !_number.hasMatch(p.$2) &&
            !_notNames.contains(p.$2.toUpperCase()) &&
            // The last part of a line without an address can also be the bank it went to.
            !(p.$1 == last && (text.contains('@') || _bank.hasMatch(p.$2))),
      )
      .firstOrNull
      ?.$2;
  final clean = cleanAppName(name);
  if (clean == null) return unknownPayee;
  final shouted = clean == clean.toUpperCase();
  return clean
      .split(' ')
      .map((word) => word[0].toUpperCase() + (shouted ? word.toLowerCase() : word).substring(1))
      .join(' ');
}
