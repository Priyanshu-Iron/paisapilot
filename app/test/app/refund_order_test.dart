import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/ui/app.dart';
import 'package:paisapilot/ui/widgets.dart';

import '../domain/ledger_test.dart' show entry;
import '../shared.dart';

/// A refund that could belong to more than one order. Only the person can say which.
void main() {
  final now = DateTime.parse('2026-11-30T09:00:00+05:30');
  Entry order(String id, String at, int rupees, {String shop = 'Zaika Express'}) => entry(
    id,
    at: '2026-11-${at}T20:10:00+05:30',
    merchant: shop,
    paise: rupees * 100,
  ).withDecision(category: Category.food);
  Entry back(
    String id,
    String at,
    int rupees, {
    String shop = 'Zaika Express',
    String? reference,
  }) => entry(
    id,
    at: '2026-11-${at}T11:00:00+05:30',
    merchant: shop,
    paise: rupees * 100,
    kind: EntryKind.refund,
    reference: reference,
  );

  late MemoryLedgerStore store;
  late LedgerController c;
  Future<void> open(List<Entry> entries) async {
    store = MemoryLedgerStore(LedgerData(entries: entries));
    c = LedgerController(
      store: store,
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'new',
    );
    await c.load();
  }

  List<Entry> reordered() => [
    order('older', '08', 460),
    order('first', '11', 420),
    back('refund', '12', 420),
    order('again', '12', 420),
  ];
  int net() => c.ledger.summary(Period.month(now)).netPaise;
  List<String> orders(String id) => [for (final r in c.ledger.ordersFor(id)) r.entry.id];

  test('refunded, then ordered again, counts once after the person picks the order', () async {
    await open(reordered());
    expect(c.ledger['refund']!.review, ReviewReason.unmatchedRefund);
    expect(net(), 130000);
    expect(orders('refund'), [
      'first',
      'older',
    ], reason: 'the same amount first, never a later one');

    await c.matchRefund('refund', 'first');
    expect(c.ledger['refund']!.state, EntryState.refunded);
    expect(c.ledger['refund']!.relatedId, 'first');
    expect(net(), 88000);

    await c.undo();
    expect(c.ledger['refund']!.review, ReviewReason.unmatchedRefund);
    expect(net(), 130000);
  });

  test('the choice is saved, and can be taken back later', () async {
    await open(reordered());
    await c.matchRefund('refund', 'older');
    final saved = LedgerData.fromJson(
      jsonDecode(jsonEncode((await store.load()).toJson())) as Map<String, dynamic>,
    );
    await open(saved.entries);
    expect(c.ledger['refund']!.relatedId, 'older');
    expect(orders('refund'), ['first', 'older'], reason: 'so another can still be picked');
    await c.matchRefund('refund', null);
    expect(c.ledger['refund']!.review, ReviewReason.unmatchedRefund);
    expect(net(), 130000);
  });

  test('an order that can’t cover the refund is neither offered nor taken', () async {
    await open([order('small', '08', 200), order('part', '10', 460), back('r', '12', 420)]);
    // With only one that fits, it was already matched.
    expect(c.ledger['r']!.relatedId, 'part');
    expect(orders('r'), ['part']);
    await expectLater(c.matchRefund('r', 'small'), throwsStateError);
    expect(c.ledger['r']!.relatedId, 'part');
  });

  test('a choice that stopped fitting asks again and never matches something else', () async {
    await open([...reordered()]);
    await c.matchRefund('refund', 'first');
    await c.clarifyKind('first', EntryKind.transfer);
    expect(c.ledger['refund']!.review, ReviewReason.unmatchedRefund);
    expect(net(), 88000, reason: 'older and again');
    await c.undo();
    expect(c.ledger['refund']!.relatedId, 'first');
    expect(net(), 88000);
  });

  test('two refunds can’t take more than one order cost', () async {
    await open([
      order('a', '08', 420),
      order('b', '09', 420),
      back('r1', '12', 420),
      back('r2', '14', 420),
    ]);
    await c.matchRefund('r2', 'a');
    // The earlier refund can now only be for the other order.
    expect(c.ledger['r1']!.relatedId, 'b');
    expect(net(), 0);
    expect(orders('r1'), ['b']);
    await expectLater(c.matchRefund('r1', 'a'), throwsStateError);
  });

  test('part of an order can come back, more than once', () async {
    await open([
      order('a', '08', 420),
      order('b', '09', 420),
      back('r1', '12', 100),
      back('r2', '14', 150),
    ]);
    await c.matchRefund('r1', 'a');
    await c.matchRefund('r2', 'a');
    expect(net(), 59000);
  });

  test('a refund with no name can be for an order anywhere', () async {
    await open([
      order('zaika', '08', 420),
      order('bowl', '09', 420, shop: 'Bowl Story'),
      back('r', '12', 420, shop: unknownPayee),
    ]);
    expect(orders('r'), ['bowl', 'zaika'], reason: 'the newest first');
    await c.matchRefund('r', 'zaika');
    expect(net(), 42000);
  });

  test(
    'a refund from a payment company can be for an order anywhere, its own place first',
    () async {
      await open([
        order('zaika', '08', 420),
        order('cash1', '03', 900, shop: 'Fern Pay'),
        order('cash2', '04', 900, shop: 'Fern Pay'),
        back('r', '12', 420, shop: 'Fern Pay'),
      ]);
      expect(orders('r'), ['cash2', 'cash1', 'zaika']);
    },
  );

  test('a decision made on one record of the refund holds for the payment', () async {
    await open([
      ...reordered().where((e) => e.id != 'refund'),
      back('refund', '12', 420, reference: 'R1'),
      back('copy', '13', 420, reference: 'R1'),
    ]);
    await c.matchRefund('refund', 'first');
    expect(c.ledger['copy']!.state, EntryState.merged);
    expect(net(), 88000);
  });

  test(
    'a refund may still name the first record of an order that has been combined since',
    () async {
      await open(
        [
          ...reordered(),
          entry(
            'bank',
            at: '2026-11-11T20:09:00+05:30',
            merchant: 'Zaika Express',
            paise: 42000,
            reference: 'P1',
          ),
        ].map((e) => e.id == 'first' ? _withReference(e, 'P1') : e).toList(),
      );
      expect(c.ledger['first']!.state, EntryState.merged);
      await store.save(
        LedgerData(
          entries: [for (final e in c.data.entries) e.id == 'refund' ? e.withRefundOf('first') : e],
        ),
      );
      await c.load();
      expect(c.ledger['refund']!.relatedId, 'bank');
    },
  );

  group('Review', () {
    Future<void> show(WidgetTester tester, String id, {double scale = 1}) async {
      tester.view
        ..physicalSize = const Size(392, 1400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(PaisaPilotApp(controller: c));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Transactions'));
      await tester.pumpAndSettle();
      final row = find.byWidgetPredicate((w) => w is EntryRow && w.item.entry.id == id);
      await tester.ensureVisible(row);
      await tester.tap(row);
      await tester.pumpAndSettle();
    }

    testWidgets('lists the orders it could be for, and picking one can be undone', (tester) async {
      final handle = tester.ensureSemantics();
      await open(reordered());
      await show(tester, 'refund');
      expect(find.text('We couldn’t match this refund'), findsOneWidget);
      expect(find.text('11 Nov · Zaika Express · ₹420'), findsOneWidget);
      expect(find.text('8 Nov · Zaika Express · ₹460'), findsOneWidget);
      expect(find.text('Leave it out'), findsOneWidget);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await tester.tap(find.text('11 Nov · Zaika Express · ₹420'));
      await tester.pumpAndSettle();
      expect(net(), 88000);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(net(), 130000);
      handle.dispose();
    });

    testWidgets('a matched refund says which order, and another can be picked', (tester) async {
      await open(reordered());
      await c.matchRefund('refund', 'older');
      await show(tester, 'refund');
      expect(find.text('Taken off your spending in Food.'), findsOneWidget);
      expect(find.textContaining('8 Nov'), findsOneWidget);
      await tester.tap(find.text('Which order was this for?'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('11 Nov · Zaika Express · ₹420'));
      await tester.pumpAndSettle();
      expect(c.ledger['refund']!.relatedId, 'first');
    });

    testWidgets('money in that turns out to be a refund goes straight on to the order', (
      tester,
    ) async {
      Entry credit() => Entry(
        id: 'credit',
        source: EntrySource.alert,
        at: DateTime.parse('2026-11-12T11:00:00+05:30'),
        merchant: 'Zaika Express',
        amountPaise: 42000,
        kind: EntryKind.income,
        direction: PaymentDirection.incoming,
        status: EntryStatus.settled,
      );
      await open([...reordered().where((e) => e.id != 'refund'), credit()]);
      await show(tester, 'credit');
      await tester.tap(find.text('Refund'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('11 Nov · Zaika Express · ₹420'));
      await tester.pumpAndSettle();
      expect(net(), 88000);
    });
  });
}

Entry _withReference(Entry e, String reference) =>
    Entry.fromJson({...e.toJson(), 'reference': reference});
