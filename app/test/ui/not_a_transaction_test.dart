import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/ui/entry_screen.dart';
import 'package:paisapilot/ui/strings.dart';

import '../shared.dart';

/// The way out for an alert in Review that never was a transaction.
void main() {
  final now = DateTime.parse('2026-12-28T18:00:00+05:30');
  final s = Strings.english;

  Future<LedgerController> open(WidgetTester tester, Entry entry) async {
    tester.view
      ..physicalSize = const Size(392, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = LedgerController(
      store: MemoryLedgerStore(LedgerData(entries: [entry])),
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'new',
    );
    await controller.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => openEntry(context, controller, entry.id),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return controller;
  }

  Entry alert(EntryKind kind, EntryStatus status) => Entry(
    id: 'a',
    source: EntrySource.alert,
    at: now.subtract(const Duration(days: 1)),
    merchant: unknownPayee,
    amountPaise: 50000,
    kind: kind,
    status: status,
  );

  testWidgets('it can be thrown out of Review, and brought back', (tester) async {
    final controller = await open(tester, alert(EntryKind.unknown, EntryStatus.unknown));
    await tester.ensureVisible(find.text(s.notTransaction));
    await tester.tap(find.text(s.notTransaction));
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
    expect(find.text(s.entryRemoved), findsOneWidget);
    expect(controller.ledger.all, isEmpty);

    await tester.tap(find.text(s.undo));
    await tester.pumpAndSettle();
    expect(controller.ledger['a']!.review, ReviewReason.unclearType);
  });

  testWidgets('a payment that counts doesn’t offer it', (tester) async {
    await open(tester, alert(EntryKind.expense, EntryStatus.settled));
    expect(find.text(s.changeType), findsOneWidget);
    expect(find.text(s.notTransaction), findsNothing);
  });
}
