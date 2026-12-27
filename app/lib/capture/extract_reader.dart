/// Turns what Sarvam read on a screenshot into payments the person can check.
///
/// Days are worked out here, on the phone. Sarvam only copies the words it sees.
library;

import '../domain/calendar.dart';
import '../domain/candidate.dart';
import '../domain/entry.dart';
import '../domain/money.dart';
import '../domain/narration.dart';
import 'day_reader.dart';

/// Below this, a value is shown as unclear. The same as `shaky_below` in `shared/capture.json`.
const shakyBelow = 0.8;

enum ExtractKind { receipt, history, statement }

/// An answer from Document AI Extract, in the shape `shared/capture.json` asks for.
class Extracted {
  const Extracted({
    required this.kind,
    required this.result,
    required this.annotations,
    required this.pages,
  });

  final ExtractKind kind;
  final Map<String, Object?> result;

  /// The same shape as [result], with a confidence and a place for each value.
  final Map<String, Object?> annotations;

  /// How many pages were read. Fewer than were sent means some failed.
  final int pages;
}

/// An answer together with the day each file was made, which the person can put right.
class Reading {
  Reading(this._from, {required this.takenAt, required this.batch, this.guessed = const {}});

  final Extracted _from;

  /// One for each file, in the order they were sent.
  final List<DateTime> takenAt;
  final String batch;

  /// The files whose [takenAt] nobody knows. It is then the day they were added.
  final Set<int> guessed;

  late final List<Candidate> candidates = readExtract(_from, takenAt: takenAt, batch: batch);

  /// The app a receipt says it was paid with, if it isn't one the app knows. Null for a list: a
  /// bank's list has payments from every app.
  String? get otherApp =>
      _from.kind == ExtractKind.receipt &&
          _platform(_from.result['app_name']) == PaymentPlatform.unknown
      ? cleanAppName(_from.result['app_name'])
      : null;

  /// Moves every payment on [page] whose day was counted from the screenshot. The rows stay in the
  /// same places.
  Reading takenOn(int page, IstDay day) => Reading(
    _from,
    takenAt: [for (final (i, at) in takenAt.indexed) i == page ? day.noon : at],
    batch: batch,
    guessed: guessed.difference({page}),
  );

  /// Whether the day of [page] decides the day of any payment.
  bool countsFrom(int page) {
    final other = takenOn(page, IstDay.of(takenAt[page]).addDays(-1)).candidates;
    return candidates.indexed.any((c) => c.$2.at != other[c.$1].at);
  }
}

/// [takenAt] says when each file was made, in the order they were sent.
List<Candidate> readExtract(
  Extracted from, {
  required List<DateTime> takenAt,
  required String batch,
}) {
  final one = from.kind == ExtractKind.receipt;
  final rows = one ? [from.result] : _list(from.result['rows']);
  final notes = one ? [from.annotations] : _list(from.annotations['rows']);
  final app = _platform(from.result[one ? 'app_name' : 'source']);
  final found = <Candidate>[];
  var page = 0;
  for (final (i, row) in rows.indexed) {
    if (row is! Map<String, Object?>) continue;
    final note = switch (i < notes.length ? notes[i] : null) {
      final Map<String, Object?> note => note,
      _ => const <String, Object?>{},
    };
    // A row that doesn't say where it is follows the one above it.
    page = _pageOf(note, takenAt.length) ?? page;
    if (row['amount_inr'] == null && row['date'] == null && row['payee_name'] == null) continue;

    final shot = IstDay.of(takenAt[page]);
    final day = dayOf(row['date'], shot);
    final time = timeOf(row['time']);
    final paise = switch (row['amount_inr']) {
      final Object amount => parseRupees('$amount'),
      null => null,
    };
    final status = statusOf(row['status'], ifMissing: one ? null : EntryStatus.settled);
    final marks = {for (final MapEntry(:key, :value) in note.entries) key: ?_markOf(value)};
    bool clear(String name) => (marks[name]?.confidence ?? 0) >= shakyBelow;
    found.add(
      Candidate(
        amountPaise: paise,
        direction: switch (_word(row['direction'])) {
          'debit' => PaymentDirection.outgoing,
          'credit' => PaymentDirection.incoming,
          _ => PaymentDirection.unknown,
        },
        at: time == null ? (day ?? shot).noon : (day ?? shot).start.add(time),
        timeKnown: time != null,
        payee: payeeOf(row['payee_name']),
        reference: referenceOf(row['upi_reference']),
        source: from.kind == ExtractKind.statement ? EntrySource.statement : EntrySource.screenshot,
        status: status,
        platform: app,
        shaky:
            paise == null ||
            day == null ||
            status == EntryStatus.unknown ||
            !clear('amount_inr') ||
            !(clear('date') || _sameDay(note['date'], day)),
        batch: batch,
        page: page,
        marks: marks,
      ),
    );
  }
  return found;
}

/// The day in a name such as `Screenshot_20261225-201500.png`, at noon. Null if there isn't one.
DateTime? dayInName(String name) {
  final match = RegExp(r'(?<!\d)(20\d\d)(-?)(\d\d)\2(\d\d)(?!\d)').firstMatch(name);
  if (match == null) return null;
  return IstDay.tryDate(int.parse(match[1]!), int.parse(match[3]!), int.parse(match[4]!))?.noon;
}

List<Object?> _list(Object? value) => value is List<Object?> ? value : const [];

String _word(Object? value) => value is String ? value.trim().toLowerCase() : '';

Mark? _markOf(Object? note) {
  if (note case {'confidence': final num confidence}) {
    return Mark(confidence.toDouble(), _boxOf(_sourceOf(note)));
  }
  return null;
}

Map<Object?, Object?>? _sourceOf(Object? note) => switch (note) {
  {'sources': [final Map<Object?, Object?> source, ...]} => source,
  _ => null,
};

/// Sarvam gives a value that it copied a `bbox_norm`, and one that it rewrote a `region_norm`.
(double, double, double, double)? _boxOf(Map<Object?, Object?>? source) {
  if ((source?['bbox_norm'] ?? source?['region_norm'])
      case [final num left, final num top, final num right, final num bottom]
      when 0 <= left && left < right && right <= 1 && 0 <= top && top < bottom && bottom <= 1) {
    return (left.toDouble(), top.toDouble(), right.toDouble(), bottom.toDouble());
  }
  return null;
}

/// Files are sent as `1.png`, `2.png` and so on.
int? _pageOf(Map<String, Object?> note, int files) {
  for (final value in note.values) {
    if (_sourceOf(value)?['filename'] case final String name) {
      final number = int.tryParse(name.split('.').first);
      if (number != null && number >= 1 && number <= files) return number - 1;
    }
  }
  return null;
}

/// Sarvam adds `normalized_value` only to a date that can be read one way.
bool _sameDay(Object? note, IstDay day) => switch (note) {
  {'normalized_value': final String value} => value == '$day',
  _ => false,
};

final _clock = RegExp(r'^(\d{1,2}):(\d{2})(?::\d{2})?\s*(?:([ap])\.?m\.?)?$');

/// Since midnight. Null if [text] isn't a time.
Duration? timeOf(Object? text) {
  final match = _clock.firstMatch(_word(text));
  if (match == null) return null;
  var hour = int.parse(match[1]!);
  final minute = int.parse(match[2]!);
  if (match[3] case final half?) {
    if (hour < 1 || hour > 12) return null;
    hour = hour % 12 + (half == 'p' ? 12 : 0);
  }
  return hour > 23 || minute > 59 ? null : Duration(hours: hour, minutes: minute);
}

final _failed = RegExp('fail|unsuccess|not success|declin|reject|cancel|विफल|असफल|रद्द');
final _pending = RegExp('pending|process|progress|initiated|लंबित|प्रक्रिया');
final _settled = RegExp('^(?:payment |transaction )?(?:success|paid|complete|received|sent|सफल)');

/// A list only marks the payments that didn't go through, so nothing there means it did. A
/// receipt always says.
EntryStatus statusOf(Object? text, {required EntryStatus? ifMissing}) {
  final word = _word(text);
  if (word.isEmpty) return ifMissing ?? EntryStatus.unknown;
  if (_failed.hasMatch(word)) return EntryStatus.failed;
  if (_pending.hasMatch(word)) return EntryStatus.pending;
  // "Refunded" doesn't say whether this row is the payment or the money coming back.
  return _settled.hasMatch(word) ? EntryStatus.settled : EntryStatus.unknown;
}

PaymentPlatform _platform(Object? name) {
  final word = _word(name).replaceAll(RegExp('[^a-z]'), '');
  if (word.contains('phonepe')) return PaymentPlatform.phonePe;
  if (word.contains('googlepay') || word == 'gpay') return PaymentPlatform.googlePay;
  if (word.contains('paytm')) return PaymentPlatform.paytm;
  if (word.contains('bhim')) return PaymentPlatform.bhim;
  return PaymentPlatform.unknown;
}

/// Payment addresses, masked accounts, and phone or reference numbers.
final _private = RegExp(r'\S+@\S+|\b[xX*]+\d{3,}|\d{6,}');

/// A name that is safe to show and keep. [unknownPayee] if nothing is left of it.
String payeeOf(Object? text) {
  if (text is! String) return unknownPayee;
  if (nameInNarration(text) case final name?) return name;
  final name = cleanAppName(text.replaceAll(_private, ' '));
  if (name == null) return unknownPayee;
  if (name != name.toUpperCase()) return name;
  return name
      .split(' ')
      .map((word) => word[0].toUpperCase() + word.substring(1).toLowerCase())
      .join(' ');
}

/// Null for something that can stand next to several payments: a row of zeros, or the account the
/// money went to.
String? referenceOf(Object? text) {
  if (text is! String || _towards.hasMatch(text)) return null;
  final reference = text.replaceAll(RegExp(r'\s+'), '').toUpperCase();
  return RegExp(r'^(?=.*\d)(?!(.)\1*$)[A-Z0-9]{6,35}$').hasMatch(reference) ? reference : null;
}

final _towards = RegExp(r'\b(?:to|from)\b', caseSensitive: false);
