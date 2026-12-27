/// Calendar days and periods in India Standard Time, whatever the phone is set to.
library;

const _ist = Duration(hours: 5, minutes: 30);
const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String _two(int n) => n.toString().padLeft(2, '0');

/// IST clock time such as 18:42.
String istTime(DateTime at) {
  final local = at.toUtc().add(_ist);
  return '${_two(local.hour)}:${_two(local.minute)}';
}

class IstDay implements Comparable<IstDay> {
  const IstDay._(this._date);

  factory IstDay.of(DateTime at) {
    final local = at.toUtc().add(_ist);
    return IstDay._(DateTime.utc(local.year, local.month, local.day));
  }

  /// Null if there is no such date, such as 31 February.
  static IstDay? tryDate(int year, int month, int day) {
    final date = DateTime.utc(year, month, day);
    return date.month == month && date.day == day ? IstDay._(date) : null;
  }

  /// Midnight of the calendar date, held in UTC only so date arithmetic has no DST.
  final DateTime _date;

  DateTime get start => _date.subtract(_ist);

  /// Stands in for a time that isn't known.
  DateTime get noon => start.add(const Duration(hours: 12));
  int get year => _date.year;
  int get month => _date.month;
  int get day => _date.day;
  int get weekday => _date.weekday;

  IstDay addDays(int days) => IstDay._(DateTime.utc(year, month, day + days));

  String get label => '${_weekdays[weekday - 1]}, $shortDate';

  /// [label], and the year if it isn't the one [now] is in.
  String labelAt(DateTime now) => year == IstDay.of(now).year ? label : '$label $year';
  String get shortDate => '$day ${_months[month - 1].substring(0, 3)}';

  @override
  int compareTo(IstDay other) => _date.compareTo(other._date);
  @override
  bool operator ==(Object other) => other is IstDay && other._date == _date;
  @override
  int get hashCode => _date.hashCode;
  @override
  String toString() => '$year-${_two(month)}-${_two(day)}';
}

/// Includes its first instant and excludes [end].
class Period {
  const Period._(this._first, this._after, this.label);

  factory Period.week(DateTime now) {
    final today = IstDay.of(now);
    final first = today.addDays(1 - today.weekday);
    final last = first.addDays(6);
    final label = first.year != last.year
        ? '${first.shortDate} ${first.year} – ${last.shortDate} ${last.year}'
        : first.month != last.month
        ? '${first.shortDate} – ${last.shortDate} ${last.year}'
        : '${first.day}–${last.shortDate} ${last.year}';
    return Period._(first, first.addDays(7), label);
  }

  factory Period.month(DateTime now) {
    final today = IstDay.of(now);
    return Period._month(today.year, today.month);
  }

  factory Period._month(int year, int month) {
    final first = IstDay._(DateTime.utc(year, month));
    return Period._(
      first,
      IstDay._(DateTime.utc(year, month + 1)),
      '${_months[first.month - 1]} ${first.year}',
    );
  }

  final IstDay _first;
  final IstDay _after;

  bool get _isWeek => _after == _first.addDays(7);

  /// The first day of a week, or the month, for the foot of a chart.
  String get short => _isWeek ? _first.shortDate : _months[_first.month - 1].substring(0, 3);
  final String label;

  DateTime get start => _first.start;
  DateTime get end => _after.start;

  /// The calendar month after the one this period starts in.
  Period get next => Period._month(_first.year, _first.month + 1);

  /// The week or month before this one.
  Period get previous =>
      _isWeek ? Period.week(_first.addDays(-7).noon) : Period._month(_first.year, _first.month - 1);

  bool contains(DateTime at) => !at.isBefore(start) && at.isBefore(end);
}
