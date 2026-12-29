import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/assistant/gateway.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/capture/device_capture.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/discovery/upi_discovery.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/ui/brand.dart';
import 'package:paisapilot/ui/device_app.dart';
import 'package:paisapilot/ui/strings.dart';

import '../fake_android.dart';
import '../fake_upi_apps.dart';
import '../connected.dart';
import '../shared.dart';

/// Can run out of space.
class FullStore extends MemoryLedgerStore {
  FullStore() : super(const LedgerData(setup: SetupStage.done));
  var full = false;

  @override
  Future<void> save(LedgerData data) async {
    if (full) throw Exception('disk full');
    await super.save(data);
  }
}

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
  const english = Strings.english;
  late LedgerController controller;
  late FakeUpiApps upi;

  /// Starts the phone app. Leaves out [android] for an iPhone. [installed] is what Android says
  /// can open a UPI link.
  Future<void> start(
    WidgetTester tester, {
    FakeAndroid? android,
    Object? installed = const [phonePeApp, kotak],
    LedgerStore? store,
    AssistantConnection? assistant,
    Size? size,
  }) async {
    tester.view
      ..physicalSize = size ?? const Size(392, 3000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    upi = FakeUpiApps(installed);
    final discovery = UpiDiscovery(supported: android != null);
    addTearDown(discovery.dispose);
    controller = LedgerController(
      // Setup has its own tests, so these start after it.
      store: store ?? MemoryLedgerStore(const LedgerData(setup: SetupStage.done)),
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'typed',
      parser: android == null
          ? null
          : AlertParser(allowedSources: AlertParser.sources, newId: () => 'unused'),
      assistant: assistant,
    );
    await tester.pumpWidget(
      DeviceApp(
        controller: controller,
        capture: android == null ? null : DeviceCapture(controller),
        discovery: discovery,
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
  SwitchListTile tile(WidgetTester tester, String name) =>
      tester.widget<SwitchListTile>(appSwitch(name));

  /// The topmost one that can be tapped, for text that a sheet or menu repeats.
  Future<void> tapText(WidgetTester tester, String text) =>
      tap(tester, find.text(text).hitTestable().last);

  Future<void> comeBack(WidgetTester tester, FakeAndroid android) async {
    await android.sendLifecycle(AppLifecycleState.inactive);
    await android.sendLifecycle(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  }

  Future<void> addExpense(
    WidgetTester tester, {
    required String at,
    required String paidVia,
  }) async {
    await tapText(tester, 'Add expense');
    await tester.enterText(find.byType(TextFormField).at(0), '40');
    await tester.enterText(find.byType(TextFormField).at(1), at);
    await tapText(tester, 'Unknown');
    await tapText(tester, paidVia);
    await tapText(tester, 'Save expense');
  }

  FakeAndroid reading() => FakeAndroid()
    ..access = true
    ..connected = true
    ..chosen = {phonePe};

  testWidgets('iPhone never shows notification setup', (tester) async {
    await start(tester);
    await openSettings(tester);
    expect(find.text('Payment alerts'), findsNothing);
    expect(find.textContaining('notification'), findsNothing);
    expect(find.text(english.upiAppsTitle), findsNothing);
    expect(upi.calls, isEmpty);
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
    await tap(tester, find.text(english.agree));
    expect(android.chosen, {phonePe});
    expect(android.calls, isNot(contains('openAccessSettings')));
    await tap(tester, button);
    expect(android.calls.where((c) => c == 'openAccessSettings'), hasLength(1));
  });

  testWidgets('explains Android’s block on apps from a file, only while access is needed', (
    tester,
  ) async {
    final android = FakeAndroid();
    await start(tester, android: android);
    await openSettings(tester);
    expect(find.text(english.restrictedHint), findsNothing, reason: 'no app is chosen');
    await tap(tester, appSwitch('PhonePe'));
    await tap(tester, find.text(english.agree));
    expect(find.text(english.restrictedHint), findsOneWidget);
    expect(english.restrictedHint, contains('only if you trust'));
    android
      ..access = true
      ..connected = true;
    await comeBack(tester, android);
    expect(find.text(english.restrictedHint), findsNothing);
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
    await tap(tester, find.text(english.agree));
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

  group('the list of UPI apps', () {
    testWidgets('is what Android found, not a fixed four', (tester) async {
      await start(tester, android: FakeAndroid(), installed: const [paytmApp, kotak, hdfc]);
      await openSettings(tester);
      for (final name in ['Paytm', 'Kotak Bank', 'HDFC Bank']) {
        expect(tile(tester, name).onChanged, isNotNull, reason: name);
        expect(tile(tester, name).value, isFalse, reason: name);
      }
      for (final name in ['PhonePe', 'Google Pay', 'BHIM']) {
        expect(appSwitch(name), findsNothing, reason: name);
      }
      expect(find.text(english.appReadsAlerts), findsOneWidget);
      expect(find.text(english.appManualOnly), findsNWidgets(2));
    });

    testWidgets('turns on Kotak811 alone and names it', (tester) async {
      final android = FakeAndroid()
        ..access = true
        ..connected = true
        ..installed = {phonePe, kotak811};
      await start(tester, android: android);
      await openSettings(tester);
      await tap(tester, appSwitch('Kotak811'));
      // First what reading alerts means, then what this bank's alerts can hold.
      expect(find.text(english.bankConsentAllow('Kotak811')), findsNothing);
      await tap(tester, find.text(english.agree));
      await tap(tester, find.text(english.bankConsentAllow('Kotak811')));
      expect(android.chosen, {kotak811});
      expect(find.text(english.alertsOn('Kotak811')), findsOneWidget);
    });

    testWidgets('puts a bank app in Paid via without asking for alert access', (tester) async {
      final android = FakeAndroid();
      await start(tester, android: android);
      await openSettings(tester);
      await tap(tester, appSwitch('Kotak Bank'));
      expect(tile(tester, 'Kotak Bank').value, isTrue);
      expect(controller.data.paymentApps.single.name, 'Kotak Bank');
      expect(find.text('Off. You add expenses yourself.'), findsOneWidget);
      final openAccess = find.widgetWithText(FilledButton, english.openAccess);
      expect(
        tester.widget<FilledButton>(openAccess).onPressed,
        isNull,
        reason: 'its alerts can’t be read, so there is nothing to allow',
      );

      await tap(tester, find.byTooltip('Back'));
      await addExpense(tester, at: 'Tea Stall', paidVia: 'Kotak Bank');
      final entry = controller.data.entries.single;
      expect((entry.source, entry.paidVia), (EntrySource.manual, 'Kotak Bank'));
      expect(android.chosen, isEmpty);
      expect(android.calls, isNot(contains('setSource')));
      expect(android.calls, isNot(contains('openAccessSettings')));
    });

    testWidgets('follows installs and uninstalls, and keeps what was picked', (tester) async {
      final android = reading();
      await start(tester, android: android);
      await openSettings(tester);
      await tap(tester, appSwitch('Kotak Bank'));

      upi.reply = const [hdfc];
      await comeBack(tester, android);
      expect(appSwitch('HDFC Bank'), findsOneWidget);
      expect(find.text(english.appMissing), findsNWidgets(2));
      expect(tile(tester, 'PhonePe').value, isTrue);
      expect(tile(tester, 'Kotak Bank').value, isTrue);
      expect(find.text('On for PhonePe.'), findsOneWidget);

      await tap(tester, appSwitch('Kotak Bank'));
      expect(controller.data.paymentApps, isEmpty);
      expect(appSwitch('Kotak Bank'), findsNothing);
      await tap(tester, appSwitch('PhonePe'));
      expect(android.chosen, isEmpty);
      expect(appSwitch('PhonePe'), findsNothing);
    });

    testWidgets('is shared with Add expense, which offers apps nobody picked', (tester) async {
      await start(tester, android: FakeAndroid(), installed: const [phonePeApp, kotak, hdfc]);
      await openSettings(tester);
      expect(tile(tester, 'HDFC Bank').value, isFalse);
      await tap(tester, find.byTooltip('Back'));

      // Android never answers this look, so the names can only come from the one in Settings.
      final never = Completer<void>();
      upi.gate = never;
      await addExpense(tester, at: 'Tea Stall', paidVia: 'HDFC Bank');
      expect(controller.data.entries.single.paidVia, 'HDFC Bank');
      expect(controller.data.paymentApps, isEmpty);
      never.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('that fails says so, leaves alerts alone and can be retried', (tester) async {
      await start(tester, android: reading());
      upi.fails = true;
      await openSettings(tester);
      expect(find.text(english.upiAppsUnavailable), findsOneWidget);
      expect(find.text(english.appMissing), findsNothing);
      expect(tile(tester, 'PhonePe').value, isTrue);
      expect(find.text('On for PhonePe.'), findsOneWidget);

      upi.fails = false;
      await tap(tester, find.text(english.retry));
      expect(find.text(english.upiAppsUnavailable), findsNothing);
      expect(appSwitch('Kotak Bank'), findsOneWidget);
    });

    testWidgets('still takes a bank app while the alert status is unknown', (tester) async {
      final android = reading()..statusAvailable = false;
      await start(tester, android: android);
      await openSettings(tester);
      expect(find.text(english.alertsUnavailable), findsOneWidget);
      expect(find.text(english.appAlertsUnknown), findsOneWidget);
      expect(tile(tester, 'PhonePe').onChanged, isNull);
      await tap(tester, appSwitch('Kotak Bank'));
      expect(controller.data.paymentApps.single.name, 'Kotak Bank');

      android.statusAvailable = true;
      await tap(tester, find.text(english.retryAlerts));
      expect(tile(tester, 'PhonePe').value, isTrue);
      expect(tile(tester, 'Kotak Bank').value, isTrue);
    });

    testWidgets('says when a pick could not be saved', (tester) async {
      final store = FullStore();
      await start(tester, android: FakeAndroid(), store: store);
      await openSettings(tester);
      store.full = true;
      await tap(tester, appSwitch('Kotak Bank'));
      expect(find.text(english.saveFailed), findsOneWidget);
      expect(tile(tester, 'Kotak Bank').value, isFalse);
    });

    testWidgets('never reaches Sarvam, whether picked or only found', (tester) async {
      final requests = <http.Request>[];
      final assistant = connection(
        MockClient((request) async {
          requests.add(request);
          return http.Response(
            '{"category":"other","reason":"likely_purpose","needs_review":false}',
            200,
          );
        }),
      );
      await start(
        tester,
        android: FakeAndroid(),
        installed: const [phonePeApp, kotak, hdfc],
        assistant: assistant,
      );
      await openSettings(tester);
      await tap(tester, appSwitch('Kotak Bank'));
      await tap(tester, appSwitch('PhonePe'));
      await tap(tester, find.text(english.agree));
      await tap(tester, appSwitch(english.assistant));
      await tap(tester, find.byTooltip('Back'));
      await addExpense(tester, at: 'Mobile Repair Shop', paidVia: 'Kotak Bank');
      await tapText(tester, 'Transactions');
      await tapText(tester, 'Mobile Repair Shop');
      expect(find.text('Paid via Kotak Bank'), findsOneWidget);

      await tapText(tester, 'Ask Sarvam');
      await tapText(tester, 'books');
      await tapText(tester, 'Preview message (1)');
      expect(find.text('{"hints":["books"]}'), findsOneWidget);
      expect(requests, isEmpty, reason: 'nothing is sent before Send once');
      await tapText(tester, 'Send once');
      final sent = requests.single;
      expect(sent.body, '{"hints":["books"]}');
      final everything = '${sent.url} ${sent.headers} ${sent.body}'.toLowerCase();
      for (final private in ['kotak', 'hdfc', 'phonepe', 'com.', 'payment_app']) {
        expect(everything, isNot(contains(private)));
      }
    });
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
    await controller.chooseLanguage(AppLanguage.tamil);
    await tester.pumpAndSettle();
    final tamil = Strings.of(AppLanguage.tamil);
    expect(find.text(tamil.lastAlert('22 ${tamil.dates.short[10]}, 19:00')), findsOneWidget);
  });

  testWidgets('reports alerts that were not recorded', (tester) async {
    final android = reading()..missed = 3;
    await start(tester, android: android);
    await android.deliver('₹120 का भुगतान SRI PRINT POINT को किया गया।', at: now);
    await tester.pumpAndSettle();
    expect(find.textContaining('1 payment alert couldn’t be read'), findsOneWidget);
    expect(find.textContaining('3 alerts that may be payments were lost'), findsOneWidget);
    await openSettings(tester);
    expect(find.textContaining('1 payment alert couldn’t be read'), findsOneWidget);
    expect(find.textContaining('3 alerts that may be payments were lost'), findsOneWidget);
  });

  testWidgets('an older count is explained in Settings only, and can be cleared', (tester) async {
    final android = reading()..earlierMissed = 24;
    await start(tester, android: android);
    expect(find.textContaining('24'), findsNothing);
    await openSettings(tester);
    expect(find.textContaining('An earlier version counted 24 dropped alerts'), findsOneWidget);
    expect(find.textContaining('were lost'), findsNothing);
    await tap(tester, find.text('I’ve checked. Clear the count'));
    expect(android.calls, contains('forgetMissed'));
    expect(find.textContaining('An earlier version counted'), findsNothing);
    expect(find.text('I’ve checked. Clear the count'), findsNothing);
  });

  testWidgets('alerts that Android hid are told apart from lost ones, and can be cleared', (
    tester,
  ) async {
    final android = reading()..hidden = 2;
    await start(tester, android: android);
    await openSettings(tester);
    expect(find.textContaining('Android hid the text of 2 alerts'), findsOneWidget);
    expect(find.textContaining('were lost'), findsNothing);
    await tap(tester, find.text('I’ve checked. Clear the count'));
    expect(find.textContaining('Android hid the text'), findsNothing);
  });

  testWidgets('lost payments can be cleared once checked', (tester) async {
    final android = reading()..missed = 1;
    await start(tester, android: android);
    expect(find.textContaining('1 alert that may be a payment was lost'), findsOneWidget);
    await openSettings(tester);
    await tap(tester, find.text('I’ve checked. Clear the count'));
    expect(android.missed, 0);
    expect(find.textContaining('may be a payment was lost'), findsNothing);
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
    await tap(tester, find.text(english.agree));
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
