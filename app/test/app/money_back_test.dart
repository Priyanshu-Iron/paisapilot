import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/ui/app.dart';
import 'package:paisapilot/ui/widgets.dart';

import '../shared.dart';

/// Paid, refunded a minute later, then paid again. The bank words the refund like any money in.
void main() {
  const bank = 'com.kotak811mobilebankingapp.instantsavingsupiscanandpayrecharge';
  final now = DateTime.parse('2026-12-28T21:00:00+05:30');
  late LedgerController controller;
  late MemoryLedgerStore store;
  var ids = 0;

  LedgerController open() => LedgerController(
    store: store,
    hints: hints,
    strategies: strategies,
    clock: () => now,
    newId: () => 'e${++ids}',
    parser: AlertParser(allowedSources: const {bank}, newId: () => 'a${++ids}'),
  );

  Future<Entry> alert(String time, String title, String body) async =>
      (await controller.captureAlert(
        source: bank,
        texts: [title, body],
        receivedAt: DateTime.parse('2026-12-28T$time:00+05:30'),
        deliveryId: 'n${++ids}',
        mayBeReused: true,
      ))!;
  Future<Entry> paid(String time) =>
      alert(time, '₹407.00 paid to FERN BASKET', 'Amount debited from XX1234. Check out details.');
  Future<Entry> back(String time, {String rupees = '407.00', String from = 'FERN BASKET'}) =>
      alert(time, '₹$rupees received from $from', 'Amount credited to XX1234. Check out details.');

  int net() => controller.ledger.summary(Period.month(now)).netPaise;
  ReviewReason? asks(Entry e) => controller.ledger[e.id]!.review;

  // Not in setUp, which runs outside the clock of a widget test.
  Future<void> start() async {
    store = MemoryLedgerStore();
    controller = open();
    await controller.load();
  }

  test('money back for a purchase is asked about, and doesn’t count until then', () async {
    await start();
    final first = await paid('07:48');
    final refund = await back('07:49');
    final second = await paid('08:03');
    await controller.clarifyKind(first.id, EntryKind.expense);
    await controller.clarifyKind(second.id, EntryKind.expense);
    expect(asks(refund), ReviewReason.unclearType);
    expect(net(), 81400);

    await controller.clarifyKind(refund.id, EntryKind.refund);
    expect(controller.ledger[refund.id]!.relatedId, first.id);
    expect(net(), 40700);

    // And after the app is opened again.
    controller = open();
    await controller.load();
    expect(controller.ledger[refund.id]!.state, EntryState.refunded);
    expect(net(), 40700);
  });

  test('payments that were left out by hand can be put right', () async {
    await start();
    final first = await paid('07:48');
    final refund = await back('07:49');
    final second = await paid('08:03');
    await controller.clarifyKind(first.id, EntryKind.transfer);
    await controller.clarifyKind(refund.id, EntryKind.income);
    await controller.clarifyKind(second.id, EntryKind.expense);
    expect(net(), 40700);
    expect(asks(refund), isNull);

    await controller.clarifyKind(refund.id, EntryKind.refund);
    expect(net(), 40700);
    await controller.clarifyKind(first.id, EntryKind.expense);
    expect(controller.ledger[refund.id]!.relatedId, first.id);
    expect(net(), 40700);
  });

  test('other money in is left alone', () async {
    await start();
    final buy = await paid('07:48');
    await controller.clarifyKind(buy.id, EntryKind.expense);
    final others = [await back('07:49', rupees: '500.00'), await back('07:50', from: 'MIRA FERN')];
    for (final other in others) {
      expect(asks(other), isNull);
      expect(controller.ledger[other.id]!.state, EntryState.notSpending);
    }
    // Before the purchase, it can't be a refund of it.
    final before = await back('07:40');
    expect(asks(before), isNull);
  });

  testWidgets('Review asks, and Refund takes it off the total', (tester) async {
    tester.view
      ..physicalSize = const Size(392, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await start();
    final first = await paid('07:48');
    final refund = await back('07:49');
    await controller.clarifyKind(first.id, EntryKind.expense);
    await tester.pumpWidget(PaisaPilotApp(controller: controller));
    await tester.pumpAndSettle();
    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Transactions'));
    await tap(find.byWidgetPredicate((w) => w is EntryRow && w.item.entry.id == refund.id));
    await tap(find.text('Refund'));
    expect(controller.ledger[refund.id]!.state, EntryState.refunded);
    expect(net(), 0);
  });
}
