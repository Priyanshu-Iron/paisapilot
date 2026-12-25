import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/capture/device_capture.dart';
import 'package:paisapilot/data/encrypted_ledger_store.dart' show LedgerLocked;
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/ui/brand.dart';
import 'package:paisapilot/ui/device_app.dart';

import '../fake_android.dart';
import '../shared.dart';

/// Notes whether capture had been turned off by the time the ledger was erased.
class ErasingStore extends MemoryLedgerStore {
  ErasingStore(this._android);
  final FakeAndroid _android;
  bool? captureWasOff;
  bool locked = false;
  bool failErase = false;

  @override
  Future<LedgerData> load() async {
    if (locked) throw const LedgerLocked();
    return super.load();
  }

  @override
  Future<void> erase() async {
    captureWasOff = _android.calls.contains('forget');
    if (failErase) throw Exception('temporary failure');
    locked = false;
    await super.erase();
  }
}

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  final now = DateTime.parse('2026-11-22T19:00:00+05:30');
  const paid = '₹120.00 paid to SRI PRINT POINT via UPI. UPI Ref 512345678901.';
  late LedgerController controller;

  /// Starts the phone app. Leaves out [android] for an iPhone.
  Future<void> start(
    WidgetTester tester, {
    FakeAndroid? android,
    LedgerStore? store,
    Size? size,
  }) async {
    tester.view
      ..physicalSize = size ?? const Size(392, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    controller = LedgerController(
      // Setup has its own tests, so these start after it.
      store: store ?? MemoryLedgerStore(const LedgerData(setup: SetupStage.done)),
      hints: hints,
      clock: () => now,
      newId: () => 'typed',
      parser: android == null
          ? null
          : AlertParser(allowedSources: AlertParser.platforms.keys.toSet(), newId: () => 'unused'),
    );
    await tester.pumpWidget(
      DeviceApp(
        controller: controller,
        capture: android == null ? null : DeviceCapture(controller),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> openSettings(WidgetTester tester) => tap(tester, find.byTooltip('Settings'));

  Finder appSwitch(String name) => find.widgetWithText(SwitchListTile, name);

  FakeAndroid reading() => FakeAndroid()
    ..access = true
    ..connected = true
    ..chosen = {phonePe};

  testWidgets('iPhone never shows notification setup', (tester) async {
    await start(tester);
    await openSettings(tester);
    expect(find.text('Payment alerts'), findsNothing);
    expect(find.textContaining('notification'), findsNothing);
  });

  testWidgets('starts in manual mode and asks Android for nothing', (tester) async {
    final android = FakeAndroid();
    await start(tester, android: android);
    await openSettings(tester);
    expect(find.text('Off. You add expenses yourself.'), findsOneWidget);
    expect(
      tester.widgetList<SwitchListTile>(find.byType(SwitchListTile)).where((tile) => tile.value),
      isEmpty,
    );
    expect(android.calls, isNot(contains('openAccessSettings')));
    expect(android.calls, isNot(contains('setSource')));
  });

  testWidgets('denying access still allows manual entry', (tester) async {
    await start(tester, android: FakeAndroid()..chosen = {phonePe});
    await openSettings(tester);
    expect(find.text('Off. PaisaPilot doesn’t have notification access.'), findsOneWidget);
    await tap(tester, find.byTooltip('Back'));
    await tap(tester, find.text('Add expense'));
    await tester.enterText(find.byType(TextFormField).at(0), '40');
    await tester.enterText(find.byType(TextFormField).at(1), 'Tea Stall');
    await tap(tester, find.text('Save expense'));
    expect(controller.data.entries.single.source, EntrySource.manual);
  });

  testWidgets('explains the access, then opens Settings only when asked', (tester) async {
    final android = FakeAndroid();
    await start(tester, android: android);
    await openSettings(tester);
    expect(find.textContaining('see notifications from every app'), findsOneWidget);
    final button = find.widgetWithText(FilledButton, 'Open notification access settings');
    expect(tester.widget<FilledButton>(button).onPressed, isNull, reason: 'no app is chosen');

    await tap(tester, appSwitch('PhonePe'));
    expect(android.chosen, {phonePe});
    expect(android.calls, isNot(contains('openAccessSettings')));
    await tap(tester, button);
    expect(android.calls.where((c) => c == 'openAccessSettings'), hasLength(1));
  });

  testWidgets('says so when the phone has no such settings page', (tester) async {
    await start(
      tester,
      android: FakeAndroid()
        ..chosen = {phonePe}
        ..hasSettings = false,
    );
    await openSettings(tester);
    await tap(tester, find.text('Open notification access settings'));
    expect(find.textContaining('Look for “notification access”'), findsOneWidget);
  });

  testWidgets('shows the new status after returning from Android’s settings', (tester) async {
    final android = FakeAndroid()..chosen = {phonePe};
    await start(tester, android: android);
    await openSettings(tester);
    await android.sendLifecycle(AppLifecycleState.inactive);
    android
      ..access = true
      ..connected = true;
    await android.sendLifecycle(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('On for PhonePe.'), findsOneWidget);
    expect(find.text('Change or remove access'), findsOneWidget);
  });

  testWidgets('does not claim to be on before Android connects', (tester) async {
    await start(tester, android: reading()..connected = false);
    await openSettings(tester);
    expect(find.textContaining('Waiting for Android'), findsOneWidget);
    expect(find.textContaining('On for'), findsNothing);
  });

  testWidgets('offers only the four apps, and only those installed', (tester) async {
    await start(tester, android: FakeAndroid()..installed = {paytm});
    await openSettings(tester);
    for (final (name, installed) in [
      ('PhonePe', false),
      ('Google Pay', false),
      ('Paytm', true),
      ('BHIM', false),
    ]) {
      final tile = tester.widget<SwitchListTile>(appSwitch(name));
      expect(tile.onChanged != null, installed, reason: name);
    }
    expect(find.text('Not installed on this phone'), findsNWidgets(3));
  });

  testWidgets('pausing shows the last alert time', (tester) async {
    final android = reading();
    await start(tester, android: android);
    await android.deliver(paid, at: now.subtract(const Duration(hours: 1)));
    await android.deliver(paid, at: now);
    await tester.pumpAndSettle();
    expect(find.textContaining('Last payment alert recorded: 22 Nov, 19:00.'), findsOneWidget);
    await openSettings(tester);
    await tap(tester, appSwitch('Pause'));
    expect(android.paused, isTrue);
    expect(find.textContaining('Paused.'), findsOneWidget);
    expect(find.text('Last payment alert recorded: 22 Nov, 19:00.'), findsOneWidget);
  });

  testWidgets('reports alerts that were not recorded', (tester) async {
    final android = reading()..missed = 3;
    await start(tester, android: android);
    await android.deliver('₹120 का भुगतान SRI PRINT POINT को किया गया।', at: now);
    await tester.pumpAndSettle();
    expect(find.textContaining('1 payment alert couldn’t be read'), findsOneWidget);
    expect(find.textContaining('3 alerts were dropped'), findsOneWidget);
    await openSettings(tester);
    expect(find.textContaining('1 payment alert couldn’t be read'), findsOneWidget);
    expect(find.textContaining('3 alerts were dropped'), findsOneWidget);
  });

  testWidgets('unavailable capture can retry and unsaved alerts are visible', (tester) async {
    final android = reading()..statusAvailable = false;
    await start(tester, android: android);
    expect(find.text('Add expense'), findsOneWidget);
    await openSettings(tester);
    android
      ..statusAvailable = true
      ..unsaved = true;
    await tap(tester, find.text('Retry payment alerts'));
    expect(find.textContaining('haven’t been saved'), findsOneWidget);
    expect(find.text('On for PhonePe.'), findsNothing);
  });

  testWidgets('a duplicate refund previews a credit only when both are confirmed', (tester) async {
    final android = reading();
    await start(tester, android: android);
    await android.deliver(
      '₹100 paid to TEA STALL.',
      id: 'buy',
      at: now.subtract(const Duration(minutes: 5)),
    );
    const refund = 'Refund of ₹20 from TEA STALL credited.';
    await android.deliver(refund, at: now.subtract(const Duration(minutes: 1)));
    await android.deliver(refund, at: now);
    await tester.pumpAndSettle();
    await tap(tester, find.textContaining('Check ').first);
    await tap(tester, find.text('Tea Stall').first);
    expect(find.text('One refund or two?'), findsOneWidget);
    expect(find.text('Week total ₹80'), findsOneWidget);
    expect(find.text('Week total ₹60'), findsOneWidget);
    await tap(tester, find.text('Keep both refunds'));
    expect(controller.ledger.all.last.contributionPaise, -2000);
  });

  testWidgets('locked recovery retries each partial failure independently of status', (
    tester,
  ) async {
    final android = reading()
      ..canForget = false
      ..statusAvailable = false;
    final store = ErasingStore(android)..locked = true;
    await start(tester, android: android, store: store);
    Future<void> erase() async {
      await tap(tester, find.text('Erase and start again'));
      await tap(tester, find.widgetWithText(TextButton, 'Erase everything'));
    }

    await erase();
    expect(store.captureWasOff, isNull);
    expect(find.textContaining('Your ledger was kept'), findsOneWidget);
    android.canForget = true;
    store.failErase = true;
    await erase();
    expect(android.chosen, isEmpty);
    expect(store.locked, isTrue);
    expect(find.textContaining('Ledger erase failed'), findsOneWidget);
    expect(android.calls, isNot(contains('ready')), reason: 'no ledger is open to take alerts');
    store.failErase = false;
    await erase();
    expect(find.text('Get started'), findsOneWidget, reason: 'an erased ledger is a new one');
    expect(find.textContaining('Everything was erased'), findsOneWidget);
  });

  testWidgets('erasing a locked ledger lets Android deliver alerts again', (tester) async {
    final android = reading();
    final store = ErasingStore(android)..locked = true;
    await start(tester, android: android, store: store);
    expect(android.calls, isEmpty, reason: 'a locked ledger can’t take alerts');

    await tap(tester, find.text('Erase and start again'));
    await tap(tester, find.widgetWithText(TextButton, 'Erase everything'));
    expect(android.calls, ['forget', 'ready', 'status']);

    await tap(tester, find.text('Get started'));
    await tap(tester, find.text('Set up payment alerts'));
    await tap(tester, appSwitch('PhonePe'));
    await android.deliver(paid, at: now);
    await tester.pumpAndSettle();
    expect(controller.data.entries.single.source, EntrySource.alert);
  });

  testWidgets('hides the old ledger while an erase waits for Android', (tester) async {
    final android = reading();
    await start(tester, android: android);
    await android.deliver(paid, at: now);
    await tester.pumpAndSettle();
    expect(find.textContaining('₹120'), findsWidgets);

    final answer = Completer<void>();
    android.forgetGate = answer.future;
    await openSettings(tester);
    await tap(tester, find.widgetWithText(TextButton, 'Erase everything'));
    await tester.tap(find.widgetWithText(TextButton, 'Erase everything').last);
    // The opening screen's spinner never settles.
    await tester.pump();
    await tester.pump();
    expect(controller.erasing, isTrue);
    expect(find.byType(OpeningScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.textContaining('₹'), findsNothing);

    answer.complete();
    await tester.pumpAndSettle();
    expect(find.text('Get started'), findsOneWidget);
    expect(controller.data.entries, isEmpty);
  });

  testWidgets('erasing everything also turns capture off', (tester) async {
    final android = reading();
    final store = ErasingStore(android);
    await start(tester, android: android, store: store);
    await openSettings(tester);
    await tap(tester, find.widgetWithText(TextButton, 'Erase everything'));
    await tap(tester, find.widgetWithText(TextButton, 'Erase everything').last);
    expect(android.chosen, isEmpty);
    expect(store.captureWasOff, isTrue, reason: 'so no alert can land in the new ledger');
    expect(find.textContaining('Payment alerts are off'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
  });

  testWidgets('fits a small phone at double text size', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await start(tester, android: reading(), size: const Size(320, 640));
    await openSettings(tester);
    for (var i = 0; i < 12; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('controls are labelled and large enough to tap', (tester) async {
    final handle = tester.ensureSemantics();
    await start(tester, android: reading());
    await openSettings(tester);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
