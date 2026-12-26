/// Turns a spoken or typed recap into payments the person can check.
library;

import 'dart:convert';

import '../domain/calendar.dart';
import '../domain/candidate.dart';
import '../domain/entry.dart';
import '../domain/money.dart';
import 'day_reader.dart';
import 'extract_reader.dart' show payeeOf;

/// What was understood, and the phrases that need the person.
typedef Recap = ({List<Candidate> candidates, List<String> unclear, bool failed});

/// Reads the JSON that `output_rules` in `shared/capture.json` asks Dictate for. [Recap.failed] is
/// true if it isn't that, and then the words themselves have to be checked.
Recap readRecap(String? output, {required DateTime now, required String batch}) {
  final (expenses, phrases) = switch (_jsonIn(output ?? '')) {
    {'expenses': final List<Object?> expenses, 'unclear': final List<Object?> phrases} => (
      expenses,
      phrases,
    ),
    {'expenses': final List<Object?> expenses} => (expenses, const <Object?>[]),
    _ => (null, const <Object?>[]),
  };
  if (expenses == null) return (candidates: const [], unclear: const [], failed: true);

  final today = IstDay.of(now);
  final candidates = <Candidate>[];
  final unclear = <String>[];
  void ask(Object? phrase) {
    if (phrase is String && phrase.trim().isNotEmpty) unclear.add(phrase.trim());
  }

  for (final item in expenses) {
    if (item is! Map<String, Object?>) continue;
    final paise = switch (item['amount_inr']) {
      final num amount => parseRupees('$amount'),
      final String amount => parseRupees(amount.replaceFirst('₹', '')),
      _ => null,
    };
    if (paise == null) {
      ask(item['what'] ?? item['payee']);
      continue;
    }
    final when = item['when'];
    final day = when == null ? today : dayOf(when, today);
    candidates.add(
      _expense(
        paise,
        _nameOf(item['what'], item['payee']),
        day ?? today,
        batch: batch,
        shaky: day == null,
        platform: switch (item['paid_by']) {
          'cash' => PaymentPlatform.cash,
          'card' => PaymentPlatform.card,
          // "By UPI" doesn't say in which app.
          _ => PaymentPlatform.unknown,
        },
      ),
    );
  }
  phrases.forEach(ask);
  return (candidates: candidates, unclear: unclear, failed: false);
}

final _between = RegExp(r'\n|;|।|\.(?=\s|$)|,(?!\d)|\s+(?:and|aur|और|\+)\s+', caseSensitive: false);
final _amount = RegExp(r'\d[\d,]*(?:\.\d+)?');
final _currency = RegExp(
  r'₹|(?<![\p{L}\p{M}])(?:rs|inr|rupees?|rupaye|rupaya|rupay|रुपये|रुपए|रुपया|रु)(?![\p{L}\p{M}])\.?',
  caseSensitive: false,
  unicode: true,
);

/// Reads words the person typed or corrected, on the phone. Only a phrase with exactly one amount
/// counts as an expense.
Recap readTyped(String text, {required DateTime now, required String batch}) {
  final candidates = <Candidate>[];
  final unclear = <String>[];
  for (final part in _latinDigits(text).split(_between)) {
    final phrase = part.trim();
    if (phrase.isEmpty) continue;
    final amounts = _amount.allMatches(phrase).toList();
    final paise = amounts.length == 1 ? parseRupees(amounts.single[0]!) : null;
    if (paise == null) {
      unclear.add(phrase);
      continue;
    }
    final name = phrase.replaceFirst(_amount, ' ').replaceAll(_currency, ' ');
    candidates.add(
      _expense(paise, _nameOf(name, null), IstDay.of(now), batch: batch, shaky: false),
    );
  }
  return (candidates: candidates, unclear: unclear, failed: false);
}

/// The one amount in [text]. Null if there is none, or more than one.
int? amountIn(String text) {
  final amounts = _amount.allMatches(_latinDigits(text)).toList();
  return amounts.length == 1 ? parseRupees(amounts.single[0]!) : null;
}

/// The most the gateway reads aloud. The same as `max_speech` in `shared/capture.json`.
const _longestReadBack = 500;

/// What is said back to the person, and the language it is said in.
({String text, String language}) readBackOf(List<Candidate> found, {required bool hindi}) {
  final count = found.length;
  final start = hindi
      ? '$count ${count == 1 ? 'kharcha' : 'kharche'}: '
      : '$count ${count == 1 ? 'expense' : 'expenses'}: ';
  final end = hindi ? '. Sahi hai?' : '. Is that right?';
  final parts = [for (final c in found) '${c.payee} ${formatPaise(c.amountPaise!)}'];
  String said(int shown) {
    final left = count - shown;
    final more = left == 0 ? '' : (hindi ? ', aur $left aur' : ', and $left more');
    return '$start${parts.take(shown).join(', ')}$more$end';
  }

  var shown = count;
  while (shown > 0 && said(shown).length > _longestReadBack) {
    shown--;
  }
  return (text: said(shown), language: hindi ? 'hi-IN' : 'en-IN');
}

/// The first JSON object in [text], which may have a fence or a sentence around it.
Object? _jsonIn(String text) {
  final start = text.indexOf('{');
  final end = text.lastIndexOf('}');
  if (start < 0 || end < start) return null;
  try {
    return jsonDecode(text.substring(start, end + 1));
  } on FormatException {
    return null;
  }
}

Candidate _expense(
  int paise,
  String name,
  IstDay day, {
  required String batch,
  required bool shaky,
  PaymentPlatform platform = PaymentPlatform.unknown,
}) => Candidate(
  amountPaise: paise,
  direction: PaymentDirection.outgoing,
  at: day.noon,
  timeKnown: false,
  payee: name,
  source: EntrySource.voice,
  status: EntryStatus.settled,
  platform: platform,
  shaky: shaky,
  batch: batch,
);

/// What was bought, and where if that was said too.
String _nameOf(Object? what, Object? payee) {
  String? clean(Object? text) => switch (payeeOf(text)) {
    unknownPayee => null,
    final name => name[0].toUpperCase() + name.substring(1),
  };
  final (thing, shop) = (clean(what), clean(payee));
  if (thing == null || shop == null) return thing ?? shop ?? unknownPayee;
  return thing.toLowerCase() == shop.toLowerCase() ? thing : '$thing, $shop';
}

String _latinDigits(String text) =>
    text.replaceAllMapped(RegExp('[०-९]'), (digit) => '${digit[0]!.codeUnitAt(0) - 0x966}');
