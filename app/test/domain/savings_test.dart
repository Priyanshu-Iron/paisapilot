import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/savings.dart';

import '../shared.dart';
import 'ledger_test.dart' show entry, now, resolve;

final december = Period.month(now).next;

void main() {
  for (final c in maps(canonicalWeek['savings'])) {
    test('${c['cost']} capped at ${c['cap']} over ${c['visits']} visits', () {
      expect(
        projectedSavings(
          costPaise: c['cost'] as int,
          capPaise: c['cap'] as int,
          visits: c['visits'] as int,
        ),
        c['projected'],
      );
    });
  }

  test('refuses impossible assumptions', () {
    for (final (cost, cap, visits) in [(-1, 0, 1), (1, -1, 1), (1, 0, -1), (1, 0, 101)]) {
      expect(
        () => projectedSavings(costPaise: cost, capPaise: cap, visits: visits),
        throwsArgumentError,
      );
    }
  });

  group('suggestions', () {
    final Ledger canonical = resolve(maps(canonicalWeek['entries']).map(Entry.fromJson).toList());

    test('lead with the most recent flexible habit from the canonical week', () {
      final best = suggestWhatIfs(canonical, now: now).first;
      expect(best.merchant, 'Neem Café');
      expect(best.costPaise, 25000);
      expect(best.capPaise, 20000);
      expect(best.visits, 4);
      expect(best.projectedPaise, 20000);
      expect(best.observedVisits, 1);
      expect(best.month.label, december.label);
    });

    test('leave out needs such as travel, groceries and health', () {
      final merchants = suggestWhatIfs(canonical, now: now).map((s) => s.merchant);
      expect(merchants, ['Neem Café', 'Amaltas Kitchen', 'Kadam Canteen']);
    });

    test('put a repeated habit above a single bigger purchase', () {
      final ledger = resolve([
        entry('a', merchant: 'Chai Stall', paise: 6000, at: '2026-11-18T10:00:00+05:30'),
        entry('b', merchant: 'Chai Stall', paise: 6000, at: '2026-11-19T10:00:00+05:30'),
        entry('c', merchant: 'Garden Restaurant', paise: 90000),
      ]);
      final first = suggestWhatIfs(ledger, now: now).first;
      expect(first.merchant, 'Chai Stall');
      expect(first.observedVisits, 2);
    });

    test('only use purchases that count, from the last 30 days', () {
      final ledger = resolve([
        entry('dup1'),
        entry('dup2', at: '2026-11-22T10:01:00+05:30'),
        entry('old', merchant: 'Old Cafe', at: '2026-10-01T10:00:00+05:30'),
        entry('failed', merchant: 'Failed Cafe', status: EntryStatus.failed),
        entry('unknown', merchant: 'Sri Print Point', at: '2026-11-22T11:00:00+05:30'),
      ]);
      final all = suggestWhatIfs(ledger, now: now);
      expect(all.map((s) => s.merchant), ['Neem Café']);
      expect(all.single.observedVisits, 1);
    });

    test('skip habits too small to change in ₹10 steps', () {
      expect(suggestWhatIfs(resolve([entry('a', paise: 900)]), now: now), isEmpty);
    });
  });

  test('a plan keeps its assumptions and recalculates its projection', () {
    final plan = SavingsPlan(
      merchant: 'Neem Café',
      costPaise: 25000,
      capPaise: 20000,
      visits: 4,
      month: december,
    );
    expect(plan.projectedPaise, 20000);
    expect(plan.copyWith(visits: 2).projectedPaise, 10000);
    final restored = SavingsPlan.fromJson(plan.toJson());
    expect(restored.toJson(), plan.toJson());
    expect(restored.month.label, 'December 2026');
  });
}
