import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/coverage.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';

import '../shared.dart';

DateTime ist(String at) => DateTime.parse('2026-12-${at.replaceFirst(' ', 'T')}:00+05:30');
var _ids = 0;

Entry entry(
  String at,
  int rupees, {
  String? id,
  EntrySource source = EntrySource.alert,
  EntryKind kind = EntryKind.expense,
  PaymentDirection direction = PaymentDirection.unknown,
  PaymentPlatform platform = PaymentPlatform.phonePe,
  EntryStatus status = EntryStatus.settled,
  String? merchant,
  String? reference,
  bool needsCheck = false,
}) => Entry(
  id: id ?? 'e${++_ids}',
  source: source,
  at: ist(at),
  merchant: merchant ?? 'Shop ${++_ids}',
  amountPaise: rupees * 100,
  kind: kind,
  direction: direction,
  status: status,
  paymentPlatform: platform,
  reference: reference,
  needsCheck: needsCheck,
);

Ledger resolve(List<Entry> entries) => Ledger.resolve(entries, rules: const {}, hints: hints);

void main() {
  final today = IstDay.of(ist('26 21:00'));

  group('the day’s coverage', () {
    test('counts and adds up by source', () {
      final c = coverageOf(
        resolve([
          entry('26 09:00', 20),
          entry('26 10:00', 30),
          entry('26 11:00', 140, source: EntrySource.screenshot),
          entry('26 12:00', 60, source: EntrySource.voice),
          entry('26 13:00', 5, source: EntrySource.manual),
          entry('26 14:00', 7, source: EntrySource.statement),
          entry('25 23:59', 999),
          entry('27 00:00', 999),
        ]),
        today,
      );
      expect(c.bySource, {
        EntrySource.alert: (count: 2, paise: 5000),
        EntrySource.screenshot: (count: 1, paise: 14000),
        EntrySource.voice: (count: 1, paise: 6000),
        EntrySource.manual: (count: 1, paise: 500),
        EntrySource.statement: (count: 1, paise: 700),
      });
      expect(c.total, (count: 6, paise: 26200));
    });

    test('matches the spending shown on Today, refunds included', () {
      final ledger = resolve([
        entry('26 09:00', 100, merchant: 'Neem Books', reference: '900000000001'),
        entry('26 15:00', 40, merchant: 'Neem Books', kind: EntryKind.refund),
        entry('26 16:00', 500, kind: EntryKind.transfer),
      ]);
      final c = coverageOf(ledger, today);
      expect(c.total.paise, 6000);
      expect(c.total.paise, ledger.summary(Period.week(ist('26 21:00'))).byDay[today]);
    });

    test('a payment seen twice counts once, under where it was seen first', () {
      final c = coverageOf(
        resolve([
          entry('26 09:00', 20, merchant: 'Fern', reference: '900000000001'),
          entry(
            '26 09:01',
            20,
            merchant: 'Fern',
            reference: '900000000001',
            source: EntrySource.screenshot,
          ),
        ]),
        today,
      );
      expect(c.bySource, {EntrySource.alert: (count: 1, paise: 2000)});
    });

    test('what waits in Review is apart from the total', () {
      final c = coverageOf(
        resolve([
          entry('26 09:00', 20),
          entry('26 10:00', 80, source: EntrySource.screenshot, needsCheck: true),
        ]),
        today,
      );
      expect(c.total, (count: 1, paise: 2000));
      expect(c.held, (count: 1, paise: 8000));
    });

    test('failed and pending payments are in neither', () {
      final c = coverageOf(
        resolve([
          entry('26 09:00', 20, status: EntryStatus.failed),
          entry('26 10:00', 80, status: EntryStatus.pending),
        ]),
        today,
      );
      expect((c.total.count, c.held.count), (0, 0));
    });
  });

  group('the balance check', () {
    BalanceCheck said(String at, int rupees) => BalanceCheck(at: ist(at), paise: rupees * 100);
    int gap(int before, int now, List<Entry> entries) => unexplainedPaise(
      before: said('26 08:00', before),
      now: said('26 21:00', now),
      ledger: resolve(entries),
    );

    test('is the old balance, less money out, plus money in, less the new balance', () {
      expect(gap(1000, 700, []), 30000);
      expect(gap(1000, 700, [entry('26 09:00', 300)]), 0);
      expect(gap(1000, 700, [entry('26 09:00', 180)]), 12000);
      expect(
        gap(1000, 1200, [entry('26 09:00', 300), entry('26 10:00', 500, kind: EntryKind.income)]),
        0,
      );
    });

    test('is negative when more came in than was recorded', () {
      expect(gap(1000, 1050, []), -5000);
    });

    test('takes in transfers, top-ups and refunds', () {
      expect(
        gap(1000, 540, [
          entry('26 09:00', 300, kind: EntryKind.transfer),
          entry('26 10:00', 200, kind: EntryKind.topUp),
          entry('26 11:00', 100, merchant: 'Neem Books', reference: '900000000002'),
          entry('26 12:00', 140, merchant: 'Neem Books', kind: EntryKind.refund),
        ]),
        0,
        reason: 'the refund is more than the purchase, so its purchase is unknown, but it came in',
      );
    });

    test('leaves out cash and card', () {
      expect(
        gap(1000, 1000, [
          entry('26 09:00', 300, platform: PaymentPlatform.cash),
          entry('26 10:00', 200, platform: PaymentPlatform.card),
        ]),
        0,
      );
    });

    test('uses only what happened between the two', () {
      expect(
        gap(1000, 1000, [entry('26 07:59', 1), entry('26 08:00', 2), entry('26 21:01', 4)]),
        0,
      );
      expect(gap(1000, 1000, [entry('26 08:01', 8), entry('26 21:00', 16)]), -2400);
    });

    test('counts a merged payment once, and a failed one not at all', () {
      expect(
        gap(1000, 980, [
          entry('26 09:00', 20, merchant: 'Fern', reference: '900000000001'),
          entry('26 09:01', 20, merchant: 'Fern', reference: '900000000001'),
          entry('26 10:00', 50, status: EntryStatus.failed),
        ]),
        0,
      );
    });

    test('a bank debit nobody has sorted is money that went out', () {
      expect(
        gap(1000, 980, [
          entry(
            '26 09:00',
            20,
            kind: EntryKind.unknown,
            direction: PaymentDirection.outgoing,
            platform: PaymentPlatform.unknown,
          ),
        ]),
        0,
      );
    });

    test('an unclear reading or a possible duplicate isn’t used to explain it', () {
      expect(gap(1000, 980, [entry('26 09:00', 20, needsCheck: true)]), 2000);
      expect(
        gap(1000, 980, [
          entry('26 09:00', 20, merchant: 'Fern'),
          entry('26 09:05', 20, merchant: 'Fern'),
        ]),
        0,
      );
    });

    test('creates nothing', () {
      final ledger = resolve([entry('26 09:00', 20)]);
      unexplainedPaise(before: said('26 08:00', 100), now: said('26 21:00', 1), ledger: ledger);
      expect(ledger.all, hasLength(1));
    });

    test('is saved with the ledger, and an unreadable one is dropped', () {
      final data = LedgerData(balances: [said('26 08:00', 1000), said('26 21:00', 0)]);
      final back = LedgerData.fromJson(data.toJson());
      expect(back.balances.map((b) => (b.at.toUtc(), b.paise)), [
        (ist('26 08:00').toUtc(), 100000),
        (ist('26 21:00').toUtc(), 0),
      ]);
      expect(LedgerData.fromJson({'entries': <Object>[], 'balances': 'x'}).balances, isEmpty);
      expect(
        LedgerData.fromJson({
          'entries': <Object>[],
          'balances': [
            {'at': 'never', 'paise': 1},
            {'at': '2026-12-26T00:00:00Z', 'paise': -1},
          ],
        }).balances,
        isEmpty,
      );
      expect(data.needsSetup, isFalse);
    });
  });
}
