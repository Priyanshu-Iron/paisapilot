import '../domain/calendar.dart';

const _months = [
  'jan',
  'feb',
  'mar',
  'apr',
  'may',
  'jun',
  'jul',
  'aug',
  'sep',
  'oct',
  'nov',
  'dec',
];
const _weekdays = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
final _iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})(?!\d)');
final _numbers = RegExp(r'^(\d{1,2})([/.-])(\d{1,2})\2(\d{4}|\d{2})(?!\d)');
// A year of two digits only after a dash. In "25 Dec 10 PM" the 10 is a time.
final _dayFirst = RegExp(
  r'^(\d{1,2})(?:st|nd|rd|th)?[ -]([a-z]{3,9})\.?(?:,?[ -](\d{4})|-(\d{2})(?![\d:]))?(?!\d)',
);
final _monthFirst = RegExp(r'^([a-z]{3,9})\.? (\d{1,2})(?:st|nd|rd|th)?(?:,? (\d{4}))?(?!\d)');
final _weekdayFirst = RegExp(r'^(?:mon|tue|wed|thu|fri|sat|sun)[a-z]*\.?,? (?=\d|[a-z]{3})');
final _firstWord = RegExp(r'^[\p{L}\p{M}]+', unicode: true);

/// Null if [text] isn't a day, or is after [shot].
IstDay? dayOf(Object? text, IstDay shot) {
  final day = _readDay(text is String ? text.trim().toLowerCase() : '', shot);
  return day == null || day.compareTo(shot) > 0 ? null : day;
}

IstDay? _readDay(String text, IstDay shot) {
  if (_weekdayFirst.matchAsPrefix(text) case final m?) {
    if (_readDay(text.substring(m.end), shot) case final day?) return day;
  }
  if (_iso.firstMatch(text) case final m?) {
    return IstDay.tryDate(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  }
  if (_numbers.firstMatch(text) case final m?) {
    final year = int.parse(m[4]!);
    return IstDay.tryDate(year < 100 ? 2000 + year : year, int.parse(m[3]!), int.parse(m[1]!));
  }
  if (_dayFirst.firstMatch(text) case final m?) {
    return _named(m[2]!, m[1]!, m[3] ?? (m[4] == null ? null : '20${m[4]}'), shot);
  }
  if (_monthFirst.firstMatch(text) case final m?) return _named(m[1]!, m[2]!, m[3], shot);
  final word = _firstWord.stringMatch(text);
  // "Kal" and "parson" can also be days to come, but a payment was made in the past.
  final ago = switch (word) {
    'today' || 'aaj' || 'आज' => 0,
    'yesterday' || 'kal' || 'कल' => 1,
    'parson' || 'parso' || 'परसों' => 2,
    _ => null,
  };
  if (ago != null) return shot.addDays(-ago);
  final weekday = _indexOf(_weekdays, word, const [
    'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday', //
  ]);
  if (weekday == null) return null;
  final back = (shot.weekday - 1 - weekday) % 7;
  return shot.addDays(back == 0 ? -7 : -back);
}

IstDay? _named(String name, String day, String? year, IstDay shot) {
  final month = _indexOf(_months, name, const [
    'january', 'february', 'march', 'april', 'may', 'june', //
    'july', 'august', 'september', 'october', 'november', 'december',
  ]);
  if (month == null) return null;
  if (year != null) return IstDay.tryDate(int.parse(year), month + 1, int.parse(day));
  // Up to 8 years back, for 29 February.
  for (var back = 0; back <= 8; back++) {
    final date = IstDay.tryDate(shot.year - back, month + 1, int.parse(day));
    if (date != null && date.compareTo(shot) <= 0) return date;
  }
  return null;
}

/// Where [word] is in [short] or [long].
int? _indexOf(List<String> short, String? word, List<String> long) {
  final at = word == 'sept' ? 8 : short.indexOf(word ?? '');
  final index = at >= 0 && at < short.length ? at : long.indexOf(word ?? '');
  return index < 0 ? null : index;
}
