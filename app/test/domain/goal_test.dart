import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/goal.dart';
import 'package:paisapilot/domain/money.dart';

import '../shared.dart';

const goal = SavingsGoal(name: 'Goa trip', targetPaise: 1200000);

class FullDisk extends MemoryLedgerStore {
  FullDisk(super.data);
  bool full = false;

  @override
  Future<void> save(LedgerData data) async {
    if (full) throw Exception('disk full');
    await super.save(data);
  }
}

void main() {
  final now = DateTime.parse(canonicalWeek['now'] as String);
  final entries = maps(canonicalWeek['entries']).map(Entry.fromJson).toList();
  late FullDisk store;
  late LedgerController controller;

  setUp(() async {
    store = FullDisk(LedgerData(entries: entries, goal: goal));
    controller = LedgerController(
      store: store,
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'typed',
    );
    await controller.load();
  });

  SavingsGoal current() => controller.data.goal!;

  test('counts only what the person says, and never changes the ledger', () async {
    List<int> totals() => [for (final r in controller.ledger.all) r.contributionPaise];
    final before = totals();
    expect(current().asidePaise, 0);
    await controller.putAside(50000);
    await controller.putAside(25050);
    expect(current().asidePaise, 75050);
    expect(current().leftPaise, 1124950);
    expect(current().aside.last.at, now);
    expect(totals(), before);
  });

  test('can be undone, or taken back one at a time', () async {
    await controller.putAside(50000);
    await controller.putAside(20000);
    await controller.undo();
    expect(current().asidePaise, 50000);
    await controller.takeBackAside();
    expect(current().aside, isEmpty);
    await controller.undo();
    expect(current().asidePaise, 50000);
  });

  test('is reached at the target, and stays reached beyond it', () async {
    await controller.putAside(1199999);
    expect(current().isReached, isFalse);
    await controller.putAside(1);
    expect(current().isReached, isTrue);
    await controller.putAside(500);
    expect((current().isReached, current().leftPaise), (true, 0));
  });

  test('refuses an amount that is not positive or adds up to too much', () async {
    for (final paise in [0, -1, maxAmountPaise + 1]) {
      await expectLater(controller.putAside(paise), throwsArgumentError);
    }
    await controller.putAside(maxAmountPaise);
    await expectLater(controller.putAside(1), throwsArgumentError);
    expect(current().asidePaise, maxAmountPaise);
  });

  test('a failed save adds nothing', () async {
    store.full = true;
    await expectLater(controller.putAside(50000), throwsException);
    expect(current().asidePaise, 0);
  });

  test('without a goal there is nothing to add to', () async {
    await controller.setGoal(null);
    await expectLater(controller.putAside(100), throwsStateError);
  });

  test('survives saving, and a goal from an older version starts at nothing', () {
    SavingsGoal? read(Object? json) => SavingsGoal.tryParse(jsonDecode(jsonEncode(json)));
    final saved = goal.withAside([SetAside(at: now, paise: 50000)]);
    expect(read(saved.toJson())!.toJson(), saved.toJson());
    expect(read({'name': 'Goa trip', 'target_paise': 1200000})!.aside, isEmpty);
  });

  test('an amount that can’t be read is kept with its goal, never dropped', () {
    for (final aside in <Object>[
      'broken',
      [1],
      [
        {'at': 'never', 'paise': 1},
      ],
      for (final paise in [0, -5, 1.5, '10', maxAmountPaise + 1])
        [
          {'at': '2026-12-01T10:00:00Z', 'paise': paise},
        ],
      [
        for (var i = 0; i < 2; i++) {'at': '2026-12-01T10:00:00Z', 'paise': maxAmountPaise},
      ],
    ]) {
      final raw = {...goal.toJson(), 'aside': aside};
      final data = LedgerData.fromJson({'goal': raw});
      expect(data.goal, isNull, reason: '$aside');
      expect(data.toJson()['goal'], raw);
    }
  });
}
