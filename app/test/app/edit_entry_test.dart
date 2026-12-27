import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';

import '../shared.dart';

final now = DateTime.parse('2026-12-26T21:00:00+05:30');

Entry paid(
  String id, {
  EntrySource source = EntrySource.screenshot,
  String merchant = 'Mira Fern',
  int paise = 14000,
  String? reference,
  String? batch,
  PaymentPlatform platform = PaymentPlatform.unknown,
}) => Entry(
  id: id,
  source: source,
  at: now.subtract(const Duration(hours: 3)),
  merchant: merchant,
  amountPaise: paise,
  kind: EntryKind.expense,
  status: EntryStatus.settled,
  reference: reference,
  batch: batch,
  paymentPlatform: platform,
);

void main() {
  const paytm = (platform: PaymentPlatform.paytm, app: null);
  late LedgerController controller;

  Future<void> open(List<Entry> entries, {Map<String, Category> rules = const {}}) async {
    controller = LedgerController(
      store: MemoryLedgerStore(LedgerData(entries: entries, rules: rules)),
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'new',
    );
    await controller.load();
  }

  Entry stored(String id) => controller.data.entries.firstWhere((e) => e.id == id);

  test('any payment can get another name and Paid via, and it can be undone', () async {
    for (final source in EntrySource.values) {
      await open([paid('a', source: source)]);
      await controller.editEntry('a', merchant: '  Chai   Stall ', paidVia: paytm);
      expect((stored('a').merchant, stored('a').paidVia), ('Chai Stall', 'Paytm'));
      expect(controller.ledger['a']!.contributionPaise, 14000);
      await controller.undo();
      expect((stored('a').merchant, stored('a').paidVia), ('Mira Fern', 'Unknown'));
    }
  });

  test('a name that was typed in is corrected, and any other record keeps its own', () async {
    for (final source in EntrySource.values) {
      await open([paid('a', source: source)]);
      await controller.editEntry('a', merchant: 'Chai Stall', paidVia: paytm);
      final typed = source == EntrySource.manual;
      expect(stored('a').recordedMerchant, typed ? 'Chai Stall' : 'Mira Fern', reason: '$source');
      expect(stored('a').recordedPlatform, typed ? PaymentPlatform.paytm : PaymentPlatform.unknown);
    }
  });

  test('a name with nothing in it changes nothing', () async {
    await open([paid('a')]);
    await controller.editEntry('a', merchant: '  ');
    expect(stored('a').merchant, 'Mira Fern');
  });

  test('the amount and day can change unless an app or a second record gave them', () async {
    final day = DateTime.parse('2026-12-20T12:00:00+05:30');
    for (final (source, can) in [
      (EntrySource.manual, true),
      (EntrySource.screenshot, true),
      (EntrySource.statement, true),
      (EntrySource.voice, true),
      (EntrySource.alert, false),
    ]) {
      await open([paid('a', source: source)]);
      expect(controller.canChangeAmount('a'), can, reason: '$source');
      if (!can) continue;
      await controller.editEntry('a', amountPaise: 9000, at: day);
      expect(controller.ledger['a']!.contributionPaise, 9000);
      expect(stored('a').at, day.toUtc());
      await controller.undo();
      expect(stored('a').amountPaise, 14000);
    }
    await open([paid('a', reference: '111111'), paid('b', reference: '111111')]);
    expect(controller.ledger['b']!.state, EntryState.merged);
    expect((controller.canChangeAmount('a'), controller.canChangeAmount('b')), (false, false));
    expect(() => controller.editEntry('a', amountPaise: 1), throwsStateError);
    expect(stored('a').amountPaise, 14000);
  });

  test('Paid via can go to the rest of what was added together, where it isn’t known', () async {
    await open([
      paid('a', batch: 's1'),
      paid('b', batch: 's1', paise: 100),
      paid('c', batch: 's1', paise: 200, platform: PaymentPlatform.bhim),
      paid('d', batch: 's2', paise: 300),
      paid('e', paise: 400),
    ]);
    expect(controller.alsoWithoutPaidVia('a'), 1);
    expect(controller.alsoWithoutPaidVia('d'), 0);
    expect(controller.alsoWithoutPaidVia('e'), 0);
    await controller.editEntry('a', merchant: 'Chai Stall', paidVia: paytm, wholeBatch: true);
    expect(controller.data.entries.map((e) => e.paidVia), [
      'Paytm',
      'Paytm',
      'BHIM',
      'Unknown',
      'Unknown',
    ]);
    expect(stored('b').merchant, 'Mira Fern');
    await controller.undo();
    expect(stored('b').paidVia, 'Unknown');
  });

  test('a remembered category follows a new name and the payee behind it', () async {
    await open([paid('a')], rules: {'chai stall': Category.other});
    await controller.editEntry('a', merchant: 'Chai Stall');
    await controller.chooseCategory('a', Category.food, remember: true);
    expect(controller.data.rules, {'chai stall': Category.food, 'mira fern': Category.food});
    await controller.undo();
    expect(controller.data.rules, {'chai stall': Category.other});

    await open([paid('a', merchant: unknownPayee)]);
    await controller.editEntry('a', merchant: 'Chai Stall');
    await controller.chooseCategory('a', Category.food, remember: true);
    expect(controller.data.rules, {'chai stall': Category.food});
  });
}
