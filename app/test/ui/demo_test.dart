import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/demo/demo.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/savings.dart';

import '../shared.dart';

void main() {
  test('sample alerts run through the same parser as real ones', () async {
    final demo = Demo.fromJson(canonicalWeek);
    final controller = demo.controller(hints: hints, strategies: strategies);
    await controller.load();
    final read = <String?>[];
    for (var i = 0; i < Demo.alerts.length; i++) {
      read.add((await demo.playNext(controller))?.merchant);
    }
    expect(read, ['Sri Print Point', 'Asha', 'Banyan Basket', null]);
    expect(demo.next, isNull);
    final week = controller.ledger.summary(Period.week(demo.now));
    expect(week.netPaise, 190800, reason: 'one purchase counts, the rest do not');
  });

  test(
    'the savings idea rests on recorded café visits, and the November total is untouched',
    () async {
      final demo = Demo.fromJson(canonicalWeek);
      final controller = demo.controller(hints: hints, strategies: strategies);
      await controller.load();
      final outlook = savingsOutlook(controller.ledger, now: demo.now);
      final plan = outlook.ideas.single;
      expect((plan.merchant, plan.observedVisits, plan.visits), ('Neem Café', 4, 4));
      expect((plan.costPaise, plan.capPaise, plan.projectedPaise), (25000, 20000, 20000));
      expect(outlook.building.map((h) => h.merchant), ['Amaltas Kitchen', 'Kadam Canteen']);
      expect(controller.ledger.summary(Period.month(demo.now)).netPaise, 178800);
    },
  );

  test('the clock is fixed so the demo always shows the same week', () {
    expect(Demo.fromJson(canonicalWeek).now, DateTime.parse('2026-11-22T19:00:00+05:30'));
  });
}
