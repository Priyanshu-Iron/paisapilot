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

  group('where a payment that was read was spent', () {
    const food = Category.food;
    // What a bank says about a debit. It could be a purchase or money for a friend.
    Entry debit(String id, {String to = 'Fern Traders', EntryStatus? status}) => Entry(
      id: id,
      source: EntrySource.alert,
      alertSource: 'com.example.bank',
      at: now.subtract(Duration(hours: 3, minutes: 30 * int.parse(id))),
      merchant: to,
      amountPaise: 6000 + int.parse(id),
      kind: EntryKind.unknown,
      status: status ?? EntryStatus.settled,
      direction: PaymentDirection.outgoing,
    );

    test('is saved with the category, and one undo takes both back', () async {
      await open([paid('a', source: EntrySource.alert, merchant: 'Fern Traders')]);
      await controller.chooseCategory('a', food, name: '  Chaap   Maha ');
      expect((stored('a').merchant, stored('a').recordedMerchant), ('Chaap Maha', 'Fern Traders'));
      expect(controller.ledger['a']!.category, food);
      await controller.undo();
      expect(stored('a').merchant, 'Fern Traders');
      expect(controller.ledger['a']!.review, ReviewReason.uncategorised);
    });

    test('can be left out', () async {
      await open([paid('a', source: EntrySource.alert, merchant: 'Fern Traders')]);
      for (final name in [null, '', '  ']) {
        await controller.chooseCategory('a', food, name: name);
        expect(stored('a').merchant, 'Fern Traders');
      }
    });

    test('is remembered under both names', () async {
      await open([
        paid('a', source: EntrySource.alert, merchant: 'Fern Traders'),
        paid('b', source: EntrySource.alert, merchant: 'Fern Traders', paise: 100),
        paid('c', source: EntrySource.manual, merchant: 'Maha', paise: 200),
      ]);
      await controller.chooseCategory('a', food, remember: true, name: 'Maha');
      expect(controller.ledger['b']!.category, food);
      expect(controller.ledger['c']!.category, food);
      await controller.undo();
      expect(controller.data.rules, isEmpty);
    });

    test('a payment without a name teaches only the name that was given', () async {
      await open([
        paid('a', source: EntrySource.alert, merchant: unknownPayee),
        paid('b', source: EntrySource.alert, merchant: unknownPayee, paise: 100),
      ]);
      await controller.chooseCategory('a', food, remember: true, name: 'Maha');
      expect(controller.data.rules, {'maha': food});
      expect(controller.ledger['b']!.review, ReviewReason.uncategorised);
    });

    test('names given to the same payee come first, then others like what is typed', () async {
      await open([
        paid('1', source: EntrySource.manual, merchant: 'Mango Juice'),
        paid('2', source: EntrySource.alert, merchant: 'Fern Traders', paise: 1),
        paid('3', source: EntrySource.alert, merchant: 'Fern Traders', paise: 2),
        paid('4', source: EntrySource.alert, merchant: unknownPayee, paise: 3),
        paid('5', source: EntrySource.alert, merchant: unknownPayee, paise: 4),
      ]);
      await controller.editEntry('2', merchant: 'Chaap Maha');
      await controller.editEntry('4', merchant: 'Juice Corner');
      expect(controller.namesFor('3', ''), ['Chaap Maha']);
      expect(controller.namesFor('3', 'ma'), ['Chaap Maha', 'Mango Juice']);
      expect(controller.namesFor('3', 'juice'), ['Juice Corner', 'Mango Juice']);
      expect(controller.namesFor('3', 'chaap maha'), isEmpty, reason: 'it is already there');
      expect(controller.namesFor('5', ''), isEmpty, reason: 'nothing says who that was');
      expect(controller.namesFor('5', 'unknown'), isEmpty);
    });

    test(
      'once a category is always used, a bank debit there no longer has to be asked about',
      () async {
        await open([debit('1'), debit('2'), debit('3', to: 'Mira Fern')]);
        expect(controller.ledger['1']!.review, ReviewReason.unclearType);
        await controller.clarifyKind('1', EntryKind.expense);
        await controller.chooseCategory('1', food);
        expect(controller.ledger['2']!.review, ReviewReason.unclearType, reason: 'only this one');
        await controller.chooseCategory('1', food, remember: true);
        expect(controller.ledger['2']!.category, food);
        expect(controller.ledger['2']!.contributionPaise, 6002);
        expect(controller.ledger['3']!.review, ReviewReason.unclearType);
        await controller.clarifyKind('2', EntryKind.transfer);
        expect(controller.ledger['2']!.contributionPaise, 0, reason: 'the person knows better');
      },
    );

    test('that needs a debit that went through', () async {
      await open(
        [debit('1', status: EntryStatus.unknown), debit('2', status: EntryStatus.failed)],
        rules: {'fern traders': food},
      );
      expect(controller.ledger['1']!.review, ReviewReason.unclearStatus);
      expect(controller.ledger['2']!.state, EntryState.failed);
      expect(controller.ledger['1']!.contributionPaise, 0);
    });
  });
}
