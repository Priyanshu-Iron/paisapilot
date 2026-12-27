import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/demo/demo.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/insights.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/savings.dart';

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

  test(
    'the savings idea rests on recorded café visits, and the November total is untouched',
    () async {
      final demo = Demo.fromJson(canonicalWeek);
      final controller = demo.controller();
      await controller.load();
      final outlook = savingsOutlook(controller.ledger, now: demo.now);
      final plan = outlook.ideas.single;
      expect((plan.merchant, plan.observedVisits, plan.visits), ('Neem Café', 4, 4));
      expect((plan.costPaise, plan.capPaise, plan.projectedPaise), (25000, 20000, 20000));
      expect(outlook.building.map((h) => h.merchant), ['Amaltas Kitchen', 'Kadam Canteen']);
      expect(controller.ledger.summary(Period.month(demo.now)).netPaise, 178800);
    },
  );

  test('three weeks later, December and the café cap add up to the sample’s own figures', () {
    final week = Demo.fromJson(canonicalWeek);
    final later = Demo.fromJson(followupFortnight);
    final plan = savingsOutlook(
      Ledger.resolve(week.entries, rules: const {}, hints: hints),
      now: week.now,
    ).ideas.single;
    final ledger = Ledger.resolve(
      [...week.entries, ...later.entries],
      rules: const {},
      hints: hints,
    );
    final expected = followupFortnight['expected'] as Map<String, dynamic>;
    final cap = expected['plan'] as Map<String, dynamic>;

    expect(ledger.summary(Period.month(later.now)).netPaise, expected['december_paise']);
    final insights = Insights.of(ledger, Span.week, now: later.now);
    expect(insights.totalPaise, expected['week_paise']);
    expect(insights.beforePaise, expected['week_before_paise']);
    expect((plan.merchant, plan.capPaise), (cap['merchant'], cap['cap_paise']));
    final check = checkPlan(plan, ledger, now: later.now)!;
    expect(
      (check.visits, check.averagePaise, check.oneOffs),
      (cap['visits'], cap['average_paise'], 0),
    );
    expect(
      ledger.summary(Period.month(week.now)).netPaise,
      178800,
      reason: 'November is as it was',
    );
  });

  test('the clock is fixed so the demo always shows the same week', () {
    expect(Demo.fromJson(canonicalWeek).now, DateTime.parse('2026-11-22T19:00:00+05:30'));
  });
}
