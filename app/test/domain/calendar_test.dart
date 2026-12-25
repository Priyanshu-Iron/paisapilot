import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/domain/calendar.dart';

void main() {
  test('a day starts at midnight IST whatever the device timezone', () {
    expect(IstDay.of(DateTime.parse('2026-11-21T23:59:59+05:30')).toString(), '2026-11-21');
    expect(IstDay.of(DateTime.parse('2026-11-21T18:30:00Z')).toString(), '2026-11-22');
  });

  test('a week runs Monday to Sunday', () {
    final week = Period.week(DateTime.parse('2026-11-22T19:00:00+05:30'));
    expect(week.contains(DateTime.parse('2026-11-16T00:00:00+05:30')), isTrue);
    expect(week.contains(DateTime.parse('2026-11-22T23:59:59+05:30')), isTrue);
    expect(week.contains(DateTime.parse('2026-11-15T23:59:59+05:30')), isFalse);
    expect(week.contains(DateTime.parse('2026-11-23T00:00:00+05:30')), isFalse);
    expect(week.label, '16–22 Nov 2026');
  });

  test('a week can cross a month and a year', () {
    expect(
      Period.week(DateTime.parse('2026-12-31T10:00:00+05:30')).label,
      '28 Dec 2026 – 3 Jan 2027',
    );
    expect(Period.week(DateTime.parse('2026-12-01T10:00:00+05:30')).label, '30 Nov – 6 Dec 2026');
  });

  test('a month includes its first instant and excludes the next month', () {
    final month = Period.month(DateTime.parse('2026-12-25T10:00:00+05:30'));
    expect(month.contains(DateTime.parse('2026-12-01T00:00:00+05:30')), isTrue);
    expect(month.contains(DateTime.parse('2026-12-31T23:59:59+05:30')), isTrue);
    expect(month.contains(DateTime.parse('2027-01-01T00:00:00+05:30')), isFalse);
    expect(month.label, 'December 2026');
    expect(month.next.label, 'January 2027');
  });

  test('shows IST clock time and day names', () {
    final at = DateTime.parse('2026-11-22T13:12:00Z');
    expect(istTime(at), '18:42');
    expect(IstDay.of(at).label, 'Sun, 22 Nov');
  });
}
