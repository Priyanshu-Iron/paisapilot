import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/data/encrypted_ledger_store.dart';
import 'package:paisapilot/data/ios_backup.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/ui/device_app.dart';
import 'package:paisapilot/ui/strings.dart';

import '../shared.dart';

class LockableStore extends MemoryLedgerStore {
  LockableStore(this.error)
    : super(LedgerData(entries: maps(canonicalWeek['entries']).map(Entry.fromJson).toList()));
  Object? error;
  var erased = false;

  @override
  Future<LedgerData> load() async => error == null ? await super.load() : throw error!;
  @override
  Future<void> erase() async {
    erased = true;
    error = null;
    await super.erase();
  }
}

void main() {
  Future<LockableStore> start(WidgetTester tester, Object? error) async {
    final store = LockableStore(error);
    final controller = LedgerController(
      store: store,
      hints: hints,
      strategies: strategies,
      clock: () => DateTime.parse(canonicalWeek['now'] as String),
      newId: () => 'x',
    );
    await tester.pumpWidget(DeviceApp(controller: controller));
    await tester.pumpAndSettle();
    return store;
  }

  testWidgets('opens the ledger saved on the device', (tester) async {
    await start(tester, null);
    expect(find.text('₹1,788'), findsOneWidget);
  });

  testWidgets('an alert that arrives before the app opens is added to the saved ledger', (
    tester,
  ) async {
    final controller = LedgerController(
      store: LockableStore(null),
      hints: hints,
      strategies: strategies,
      clock: () => DateTime.parse(canonicalWeek['now'] as String),
      newId: () => 'x',
      parser: AlertParser(allowedSources: const {'com.example.pay'}, newId: () => 'y'),
    );
    Future<void> deliver(String text) => controller.captureAlert(
      source: 'com.example.pay',
      texts: [text],
      receivedAt: controller.clock(),
      deliveryId: 'd1',
    );
    final early = deliver('₹120 payment to SRI PRINT POINT is pending.');
    await tester.pumpWidget(DeviceApp(controller: controller));
    await early;
    await tester.pumpAndSettle();
    expect(find.text('₹1,788'), findsOneWidget, reason: 'pending is not spent');

    await deliver('₹120.00 paid to SRI PRINT POINT via UPI. UPI Ref 512345678901.');
    await tester.pumpAndSettle();
    expect(find.text('₹1,908'), findsOneWidget);
  });

  testWidgets('a locked ledger hides amounts and is erased only on request', (tester) async {
    final store = await start(tester, const LedgerLocked());
    expect(find.text('We can’t open your ledger'), findsOneWidget);
    expect(find.textContaining('₹'), findsNothing);
    expect(store.erased, isFalse);

    await tester.tap(find.text('Erase and start again'));
    await tester.pumpAndSettle();
    expect(store.erased, isFalse, reason: 'asks first');
    await tester.tap(find.widgetWithText(TextButton, 'Erase everything'));
    await tester.pumpAndSettle();
    expect(store.erased, isTrue);
    expect(find.text('Get started'), findsOneWidget, reason: 'an erased ledger is a new one');
  });

  testWidgets('stays closed until iPhone backup exclusion is confirmed', (tester) async {
    final store = await start(tester, const BackupProtectionUnavailable());
    expect(find.text(Strings.english.openFailed), findsOneWidget);
    expect(find.text(Strings.english.backupFailed), findsOneWidget);
    expect(find.textContaining('₹'), findsNothing);
    expect(find.text(Strings.english.eraseAgain), findsNothing, reason: 'the ledger is fine');

    await tester.tap(find.text('हिन्दी'));
    await tester.pumpAndSettle();
    expect(find.text(Strings.hindi.backupFailed), findsOneWidget);

    store.error = null;
    await tester.tap(find.text(Strings.hindi.retry));
    await tester.pumpAndSettle();
    expect(find.text('₹1,788'), findsOneWidget);
    expect(store.erased, isFalse);
  });

  testWidgets('another failure can be retried without losing data', (tester) async {
    final store = await start(tester, Exception('storage busy'));
    expect(find.text('Erase and start again'), findsNothing);
    store.error = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('₹1,788'), findsOneWidget);
    expect(store.erased, isFalse);
  });
}
