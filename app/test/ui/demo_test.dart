import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/demo/demo.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/insights.dart';
import 'package:paisapilot/domain/ledger.dart';

import '../sample_week.dart';
import '../shared.dart';

void main() {
  test('sample alerts run through the same parser as real ones', () async {
    final demo = Demo.fromJson(canonicalWeek);
    final controller = demo.controller();
    await controller.load();
    final read = <String?>[];
    for (var i = 0; i < Demo.alerts.length; i++) {
      read.add((await demo.play(controller, i))?.merchant);
    }
    expect(read, ['Sri Print Point', 'Asha', 'Banyan Basket', null]);
    final week = controller.ledger.summary(Period.week(demo.now));
    expect(week.netPaise, 190800, reason: 'one purchase counts, the rest do not');
  });

  test('the sample week and its three weeks after add up to the sample’s own figures', () {
    final week = Demo.fromJson(canonicalWeek);
    final later = Demo.fromJson(followupFortnight);
    final ledger = Ledger.resolve(
      [...week.entries, ...later.entries],
      rules: const {},
      hints: hints,
    );
    final expected = followupFortnight['expected'] as Map<String, dynamic>;
    expect(ledger.summary(Period.month(later.now)).netPaise, expected['december_paise']);
    final insights = Insights.of(ledger, Span.week, now: later.now);
    expect(insights.totalPaise, expected['week_paise']);
    expect(insights.beforePaise, expected['week_before_paise']);
    expect(ledger.summary(Period.month(week.now)).netPaise, 178800);
  });

  test('the clock is fixed so the demo always shows the same week', () {
    expect(Demo.fromJson(canonicalWeek).now, DateTime.parse('2026-11-22T19:00:00+05:30'));
  });
}
