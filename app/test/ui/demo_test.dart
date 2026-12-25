import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/demo/demo.dart';
import 'package:paisapilot/domain/calendar.dart';

import '../shared.dart';

void main() {
  test('sample alerts run through the same parser as real ones', () async {
    final demo = Demo.fromJson(canonicalWeek);
    final controller = demo.controller(hints: hints);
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

  test('the clock is fixed so the demo always shows the same week', () {
    expect(Demo.fromJson(canonicalWeek).now, DateTime.parse('2026-11-22T19:00:00+05:30'));
  });
}
