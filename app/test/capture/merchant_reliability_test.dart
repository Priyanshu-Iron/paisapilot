import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/coverage.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/payment_app.dart';

import '../shared.dart';

void main() {
  final kotak = AlertParser.bankApps.keys.singleWhere((p) => AlertParser.nameOf(p) == 'Kotak811');
  final now = DateTime.utc(2027, 1, 5, 5);
  var sequence = 0;
  final parser = AlertParser(allowedSources: AlertParser.sources, newId: () => 'e${++sequence}');
  Entry read(String text, {String? source, int minutes = 0}) => parser.parse(
    text: text,
    source: source ?? kotak,
    receivedAt: now.add(Duration(minutes: minutes)),
  )!;
  Ledger resolve(List<Entry> entries, {Map<String, Category> rules = const {}}) =>
      Ledger.resolve(entries, rules: rules, hints: hints);
  const shop = 'Sample Bike Service Centre';
  const debit = '₹20 debited from a/c XX1234 to $shop via UPI. Ref 123456789012';
  const back = 'Refund of ₹20 from $shop credited to your account. Ref 123456789012';
  test('Kotak811 reports a settled ₹20 bike service without identifying the UPI app', () {
    final e = read(debit);
    expect(
      (e.status, e.direction, e.merchant),
      (EntryStatus.settled, PaymentDirection.outgoing, shop),
    );
    final ledger = resolve([e]);
    expect(ledger[e.id]!.contributionPaise, 2000);
    expect(ledger[e.id]!.category, Category.travel);
    expect(ledger.needsReview, isEmpty);
    expect(ledger.reportersOf(e.id), {kotak});
    expect(Entry.fromJson(e.toJson()).instrument, PaymentInstrument.upi);
    expect(e.actualApp, isNull);
    final card = read('₹20 spent using your credit card at $shop.');
    expect(
      (card.instrument, card.actualApp, card.alertSource),
      (PaymentInstrument.card, null, kotak),
    );
    final old = Entry.fromJson(e.toJson()..['kind'] = 'unknown');
    expect(resolve([old])[old.id]!.contributionPaise, 2000);
    expect(resolve([old.withDecision(kind: EntryKind.transfer)])[old.id]!.contributionPaise, 0);
    expect((e.paymentPlatform, e.paymentApp), (PaymentPlatform.unknown, null));
  });

  for (final (category, merchant) in [
    (Category.travel, 'Sample Garage'),
    (Category.travel, 'Sample Bike Service Centre Pvt Ltd'),
    (Category.travel, 'Sample Auto Service Center'),
    (Category.travel, 'Sample Petrol Pump'),
    (Category.groceries, 'Sample Kirana'),
    (Category.groceries, 'Sample Groceries'),
    (Category.utilities, 'Sample Electricity Board'),
    (Category.utilities, 'Sample Mobile Recharge'),
    (Category.shopping, 'Sample Garments'),
    (Category.shopping, 'Sample Electronics'),
    (Category.health, 'Sample Medical Centre'),
    (Category.health, 'Sample Diagnostics'),
    (Category.education, 'Sample Public School'),
    (Category.education, 'Sample Coaching Classes'),
    (Category.entertainment, 'Sample Multiplex'),
    (Category.entertainment, 'Sample Movie Theatre'),
    (Category.food, 'Sample Tea Corner'),
  ]) {
    test('settled merchant evidence for $merchant', () {
      for (final verb in ['debited', 'paid', 'sent']) {
        final e = read('₹20 $verb to $merchant via UPI.');
        final r = resolve([e])[e.id]!;
        expect(
          (e.kind, r.category, r.review, r.contributionPaise),
          (EntryKind.expense, category, null, 2000),
          reason: verb,
        );
      }
    });
  }

  test('remarks, contact labels and transfers do not imply a shop', () {
    for (final who in [
      'Asha',
      'Asha Bike',
      'Asha Petrol',
      'Asha Tea',
      'Asha for mobile recharge',
      'Asha for bike service centre',
      'Garage Asha',
      'Asha School Friend',
    ]) {
      expect(read('₹20 paid to $who').kind, EntryKind.unknown, reason: who);
    }
    for (final text in [
      'You transferred ₹20 to $shop',
      '₹20 transferred from a/c XX1234 to $shop',
      '₹20 repaid to $shop',
      '₹20 paid to Sample Credit Card Services for credit card bill',
      'You received ₹20 from $shop',
      'Payment of ₹20 to $shop is pending',
      'Payment of ₹20 to $shop failed',
    ]) {
      final e = read(text);
      expect(
        resolve([e], rules: {e.merchantKey: Category.travel})[e.id]!.contributionPaise,
        0,
        reason: text,
      );
    }
    expect(
      parser.parse(source: kotak, text: 'You received a ₹20 shopping voucher', receivedAt: now),
      isNull,
    );
    final gift = read('₹20 spent at Sample Gift Cards');
    expect(gift.kind, EntryKind.expense);
    final purchase = read('Card payment of ₹20 at Sample Cafe successful');
    expect(purchase.kind, EntryKind.expense);
    final mixed = read('₹20 debited to Sample Pharmacy and credited ₹20 from Asha');
    expect(resolve([mixed])[mixed.id]!.review, ReviewReason.conflictingDetails);
    final ambiguous = read('₹20 paid to Sample Grocery Cafe');
    expect(resolve([ambiguous])[ambiguous.id]!.review, ReviewReason.uncategorised);
  });

  test('a card purchase, warning and subsequent refund leave the bank balance unchanged', () {
    for (final verb in ['at', 'to']) {
      final purchase = read(
        'Card payment of ₹20 $verb Sample Cafe successful. Never share UPI PIN.',
      );
      expect((purchase.kind, purchase.instrument), (EntryKind.expense, PaymentInstrument.card));
      final refund = read('Refund of ₹20 from Sample Cafe credited.', minutes: 10);
      final ledger = resolve([purchase, refund]);
      expect(ledger[refund.id]!.state, EntryState.refunded);
      expect(
        unexplainedPaise(
          before: BalanceCheck(at: now.subtract(const Duration(minutes: 1)), paise: 50000),
          now: BalanceCheck(at: refund.at, paise: 50000),
          ledger: ledger,
        ),
        0,
      );
    }
    expect(read('Card payment of ₹20 to your credit card successful').kind, EntryKind.transfer);
  });

  test('a merged bank report stays identifiable and preserves earlier corrections', () {
    final bank = read(debit).withDecision(
      merchant: 'My garage',
      category: Category.other,
      paidVia: (platform: PaymentPlatform.cash, app: null),
    );
    final app = read(debit, source: 'com.phonepe.app', minutes: 1);
    final ledger = resolve([app, bank]);
    final item = ledger[bank.id]!;
    expect(item.entry.isBankAlert, isTrue);
    expect(ledger.reportersOf(bank.id), {kotak, 'com.phonepe.app'});
    expect(
      (item.entry.merchant, item.category, item.entry.instrument, item.entry.actualApp),
      ('My garage', Category.other, PaymentInstrument.cash, null),
    );
  });

  test('a matching named copy resolves an anonymous debit without inventing an override', () {
    final first = read('₹20 debited from a/c XX1234. Ref 123456789012');
    final named = read(debit, minutes: 1);
    final ledger = resolve([first, named]);
    final resolved = ledger[first.id]!;
    expect((resolved.category, resolved.contributionPaise), (Category.travel, 2000));
    expect(ledger.needsReview, isEmpty);
    expect((resolved.entry.merchant, resolved.entry.userMerchant), (shop, null));
    expect(resolved.entry.instrument, PaymentInstrument.upi);
    expect(resolved.entry.actualApp, isNull);
    expect(first.recordedMerchant, unknownPayee);
    final different = read(debit.replaceFirst(shop, 'Sample Pharmacy'), minutes: 2);
    expect(resolve([first, named, different])[first.id]!.review, ReviewReason.conflictingDetails);
  });

  test('a date-only statement and an alert hours apart need one decision, in either order', () {
    final row = Entry(
      id: 'statement',
      source: EntrySource.statement,
      merchant: shop,
      amountPaise: 2000,
      at: IstDay.of(now).noon,
      timeKnown: false,
      direction: PaymentDirection.outgoing,
      kind: EntryKind.expense,
      status: EntryStatus.settled,
    );
    for (final offset in [-180, 360]) {
      final alert = read(debit, minutes: offset);
      final ledger = resolve([row, alert]);
      expect(ledger.summary(Period.month(now)).netPaise, 2000);
      expect(ledger.needsReview.single.review, ReviewReason.possibleDuplicate);
      final another = Entry.fromJson(row.toJson()..['reference'] = '123456789013');
      expect(resolve([another, alert]).summary(Period.month(now)).netPaise, 4000);
    }
  });

  test('partial refund offsets its referenced purchase after an equal repurchase and reload', () {
    final first = read(debit);
    final another = read(debit.replaceFirst('789012', '789013'), minutes: 1);
    final refund = read(back.replaceFirst('₹20', '₹7.50'), minutes: 1440);
    final ledger = resolve([
      for (final e in [refund, another, first]) Entry.fromJson(e.toJson()),
    ]);
    expect(ledger[refund.id]!.relatedId, first.id);
    expect(ledger.summary(Period.month(now)).netPaise, 3250);
    expect(ledger.needsReview, isEmpty);
  });

  test('copies, next-day refund, repurchase and negative daily net', () {
    final a = read(debit);
    final b = read(debit, source: 'com.phonepe.app', minutes: 1);
    final c = read(back, minutes: 1440);
    final d = read(back, minutes: 1441);
    final e = read(debit.replaceFirst('789012', '789013'), minutes: 2880);
    final ledger = resolve([e, d, c, b, a]);
    expect(ledger.needsReview, isEmpty);
    expect(ledger[b.id]!.state, EntryState.merged);
    expect(ledger[a.id]!.entry.paymentPlatform, PaymentPlatform.phonePe);
    expect(ledger[c.id]!.relatedId, a.id);
    expect(ledger[d.id]!.state, EntryState.merged);
    final summary = ledger.summary(Period.month(now));
    expect(summary.byDay[IstDay.of(c.at)], -2000);
    expect((summary.grossPaise, summary.refundPaise, summary.netPaise), (4000, 2000, 2000));
  });

  test(
    'remember, correct and undo across reload without learning an app or unknown name',
    () async {
      final first = read(debit);
      final second = read('₹40 debited to $shop');
      final unnamed = read('₹12 debited from your account');
      final store = MemoryLedgerStore(LedgerData(entries: [first, second, unnamed]));
      Future<LedgerController> open() async {
        final controller = LedgerController(
          store: store,
          hints: hints,
          strategies: strategies,
          clock: () => now,
          newId: () => 'unused',
        );
        await controller.load();
        return controller;
      }

      final controller = await open();
      await controller.chooseCategory(unnamed.id, Category.food, remember: true);
      expect(controller.data.rules, isEmpty);
      await controller.chooseCategory(first.id, Category.other, remember: true);
      final reloaded = await open();
      expect(reloaded.ledger[second.id]!.categoryFrom, CategorySource.rememberedRule);
      await reloaded.chooseCategory(second.id, Category.shopping);
      expect(reloaded.ledger[second.id]!.category, Category.shopping);
      await reloaded.undo();
      expect(reloaded.ledger[second.id]!.category, Category.other);
      final names = paidViaNames([
        PaymentApp.of('test.wallet', 'Sample Pay')!,
        PaymentApp.of('test.twin', 'sample pay')!,
        PaymentApp.of('test.other', 'PhonePe')!,
      ]);
      expect(names, ['Sample Pay']);
      await reloaded.editEntry(
        first.id,
        paidVia: (platform: PaymentPlatform.otherUpi, app: names.single),
      );
      expect(reloaded.ledger[first.id]!.entry.paidVia, 'Sample Pay');
      expect(reloaded.ledger[second.id]!.entry.paymentPlatform, PaymentPlatform.unknown);
      await reloaded.undo();
      expect(reloaded.ledger[first.id]!.entry.paymentApp, isNull);
    },
  );
}
