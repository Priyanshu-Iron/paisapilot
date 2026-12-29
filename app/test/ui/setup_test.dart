import 'dart:async';
import 'dart:convert';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/capture/device_capture.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/discovery/upi_discovery.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/goal.dart';
import 'package:paisapilot/domain/payment_app.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/ui/brand.dart';
import 'package:paisapilot/ui/device_app.dart';
import 'package:paisapilot/ui/strings.dart';

import '../fake_android.dart';
import '../fake_upi_apps.dart';
import '../shared.dart';

/// Keeps saved data as text, as the encrypted store does, and can fail like a full or locked one.
class PhoneStore implements LedgerStore {
  PhoneStore([LedgerData? data]) : saved = data == null ? _new : jsonEncode(data.toJson());

  static const _new = '{"entries":[]}';
  String saved;
  bool full = false;
  bool locked = false;

  LedgerData get data => LedgerData.fromJson(jsonDecode(saved) as Map<String, dynamic>);

  @override
  Future<LedgerData> load() async => locked ? throw const LedgerLocked() : data;

  @override
  Future<void> save(LedgerData data) async {
    if (full) throw Exception('disk full');
    saved = jsonEncode(data.toJson());
  }

  @override
  Future<void> erase() async {
    locked = false;
    saved = _new;
  }
}

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  final now = DateTime.parse('2026-12-25T19:00:00+05:30');
  const english = Strings.english;
  const hindi = Strings.hindi;
  late LedgerController controller;
  late FakeUpiApps upi;

  /// Opens the phone app on [store], as a cold start does. Leaves out [android] for an iPhone.
  /// [installed] is what Android says can open a UPI link.
  Future<void> open(
    WidgetTester tester,
    PhoneStore store, {
    FakeAndroid? android,
    Object? installed = const [phonePeApp, kotak],
    Size size = const Size(392, 2600),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    upi = FakeUpiApps(installed);
    final discovery = UpiDiscovery(supported: android != null);
    addTearDown(discovery.dispose);
    controller = LedgerController(
      store: store,
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'typed',
      parser: android == null
          ? null
          : AlertParser(allowedSources: AlertParser.platforms.keys.toSet(), newId: () => 'unused'),
    );
    await tester.pumpWidget(
      DeviceApp(
        key: UniqueKey(),
        controller: controller,
        capture: android == null ? null : DeviceCapture(controller),
        discovery: discovery,
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Taps like a person would: scrolls the page first if the target is not on screen.
  Future<void> tap(WidgetTester tester, Finder target) async {
    for (final step in [200.0, -200.0]) {
      for (var i = 0; i < 40 && target.hitTestable().evaluate().isEmpty; i++) {
        await tester.dragFrom(
          tester.getRect(find.byType(ListView).last).topCenter + const Offset(0, 40),
          Offset(0, -step),
        );
        await tester.pumpAndSettle();
      }
    }
    await tester.tap(target.hitTestable().last);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) => tap(tester, find.text(text));

  Finder appSwitch(String name) => find.widgetWithText(SwitchListTile, name);

  Future<void> returnFromAndroidSettings(WidgetTester tester, FakeAndroid android) async {
    await android.sendLifecycle(AppLifecycleState.inactive);
    await android.sendLifecycle(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  }

  Future<void> addTea(WidgetTester tester) async {
    await tapText(tester, 'Add expense');
    await tester.enterText(find.byType(TextFormField).at(0), '40');
    await tester.enterText(find.byType(TextFormField).at(1), 'Tea Stall');
    await tapText(tester, 'Save expense');
  }

  group('first launch', () {
    testWidgets('welcomes, explains privacy and asks Android for nothing', (tester) async {
      final android = FakeAndroid();
      final store = PhoneStore();
      await open(tester, store, android: android);
      expect(find.text('1 of 3'), findsOneWidget);
      expect(find.text('Sample ledger'), findsOneWidget);
      expect(find.text(english.localTitle), findsOneWidget);
      expect(find.text(english.approvalTitle), findsOneWidget);
      expect(find.text('Get started'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(controller.data.entries, isEmpty, reason: 'the sample is only a picture');
      expect(android.calls, isNot(contains('openAccessSettings')));
      expect(android.calls, isNot(contains('setSource')));
      expect(upi.calls, isEmpty, reason: 'no page has a use for the list yet');
    });

    testWidgets('opens on the brand and its promise, with the way on in sight', (tester) async {
      await open(tester, PhoneStore(), size: const Size(392, 780));
      for (final seen in [
        find.byType(BrandHero),
        find.text('PaisaPilot'),
        find.text('Your spending stays yours.'),
        find.text('हिन्दी'),
        find.text('Get started'),
      ]) {
        expect(seen.hitTestable(), findsOneWidget, reason: '$seen');
      }
      await tapText(tester, 'Get started');
      await tapText(tester, 'Use manual entry');
      await tapText(tester, 'Skip for now');
      // The first page of the app itself has the name too.
      expect(find.text('PaisaPilot'), findsOneWidget);
      expect(find.text('Today, ${IstDay.of(now).shortDate}'), findsOneWidget);
    });

    testWidgets('the mark moves once, and not at all if the person turned motion off', (
      tester,
    ) async {
      Future<void> show({required bool still}) => tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: still),
          child: BrandHero(key: ValueKey(still)),
        ),
      );
      await show(still: false);
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();
      await show(still: true);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('the turning needle is never cut off by the space it rests in', (tester) async {
      const above = 60, height = 200, wide = 390;
      final page = GlobalKey();
      await tester.pumpWidget(
        Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: page,
            child: const SizedBox(
              width: wide + 0.0,
              height: height + 2.0 * above,
              child: Center(child: BrandHero(height: height + 0.0)),
            ),
          ),
        ),
      );
      // How many points are drawn in the first row above that space, as the needle goes by.
      var over = 0;
      for (var frame = 0; frame < 16; frame++) {
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(() async {
          final image = await (page.currentContext!.findRenderObject()! as RenderRepaintBoundary)
              .toImage();
          final bytes = (await image.toByteData())!;
          for (var x = 0; x < wide; x++) {
            if (bytes.getUint8(((above - 1) * wide + x) * 4 + 3) > 0) over++;
          }
          image.dispose();
        });
      }
      expect(over, isPositive);
      await tester.pumpAndSettle();
    });

    testWidgets('manual entry needs no permission and leads to an empty Today', (tester) async {
      final android = FakeAndroid();
      final store = PhoneStore();
      await open(tester, store, android: android);
      await tapText(tester, 'Get started');
      await tapText(tester, 'Use manual entry');
      await tapText(tester, 'Skip for now');

      expect(find.text('No expenses recorded yet'), findsOneWidget);
      expect(find.text('Set a savings goal'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(android.calls, isNot(contains('openAccessSettings')));
      expect(android.calls, isNot(contains('setSource')));
      expect(store.data.entries, isEmpty);

      await addTea(tester);
      expect(store.data.entries.single.source, EntrySource.manual);
      expect(find.text('No expenses recorded yet'), findsNothing);
    });

    testWidgets('is not shown again after a restart', (tester) async {
      final store = PhoneStore();
      await open(tester, store);
      await tapText(tester, 'Get started');
      await tapText(tester, 'Use manual entry');
      await tapText(tester, 'Skip for now');
      await open(tester, store);
      expect(find.text('Get started'), findsNothing);
      expect(find.text('No expenses recorded yet'), findsOneWidget);
    });

    testWidgets('waits until Android can say if payment apps were chosen', (tester) async {
      final android = FakeAndroid()..statusGate = Completer<void>().future;
      final store = PhoneStore();
      final before = store.saved;
      await open(tester, store, android: android);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Get started'), findsNothing);
      expect(find.text('No expenses recorded yet'), findsOneWidget);
      expect(find.textContaining(english.alertsUnavailable), findsOneWidget);
      expect(store.saved, before, reason: 'a guess is never saved');

      android.statusGate = null;
      await open(tester, store, android: android);
      expect(find.text('Get started'), findsOneWidget);
    });

    testWidgets('Back returns to the step before', (tester) async {
      await open(tester, PhoneStore());
      await tapText(tester, 'Get started');
      await tapText(tester, 'Use manual entry');
      expect(find.text('3 of 3'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('2 of 3'), findsOneWidget);
      await tap(tester, find.byTooltip('Back'));
      expect(find.text('1 of 3'), findsOneWidget);
    });
  });

  group('language', () {
    testWidgets('Hindi applies at once, says what is still English and is kept', (tester) async {
      final store = PhoneStore();
      await open(tester, store);
      expect(find.text(english.languageCoverage), findsOneWidget, reason: 'said before choosing');
      await tapText(tester, 'हिन्दी');
      expect(find.text(hindi.getStarted), findsOneWidget);
      expect(find.text(hindi.languageCoverage), findsOneWidget);
      expect(find.text('Get started'), findsNothing);
      expect(store.data.language, AppLanguage.hindi);

      await tapText(tester, hindi.getStarted);
      await tapText(tester, hindi.useManual);
      await tapText(tester, hindi.skipGoal);
      expect(find.text(hindi.emptyTitle), findsOneWidget);
      expect(find.text(hindi.transactions), findsOneWidget);
      await open(tester, store);
      expect(find.text(hindi.emptyTitle), findsOneWidget);
    });

    testWidgets('can be changed later in Settings', (tester) async {
      final store = PhoneStore(const LedgerData(setup: SetupStage.done));
      await open(tester, store);
      await tap(tester, find.byTooltip('Settings'));
      await tapText(tester, 'हिन्दी');
      expect(store.data.language, AppLanguage.hindi);
      expect(find.text(hindi.languageCoverage), findsOneWidget);
      await tapText(tester, 'English');
      expect(store.data.language, AppLanguage.english);
    });
  });

  group('payment alerts', () {
    testWidgets('need a chosen app and an explicit tap before Android is asked', (tester) async {
      final android = FakeAndroid();
      await open(tester, PhoneStore(), android: android);
      await tapText(tester, 'Get started');
      await tapText(tester, 'Set up payment alerts');
      final button = find.widgetWithText(FilledButton, 'Open notification access settings');
      expect(tester.widget<FilledButton>(button).onPressed, isNull, reason: 'no app is chosen');
      expect(find.textContaining('see notifications from every app'), findsOneWidget);
      expect(find.text('Continue with manual entry'), findsOneWidget);

      await tap(tester, appSwitch('PhonePe'));
      await tapText(tester, english.agree);
      expect(android.chosen, {phonePe});
      expect(android.calls, isNot(contains('openAccessSettings')));
      await tap(tester, button);
      expect(android.calls.where((c) => c == 'openAccessSettings'), hasLength(1));
    });

    testWidgets('denying access still finishes setup with manual entry', (tester) async {
      final android = FakeAndroid();
      final store = PhoneStore();
      await open(tester, store, android: android);
      await tapText(tester, 'Get started');
      await tapText(tester, 'Set up payment alerts');
      await tap(tester, appSwitch('PhonePe'));
      await tapText(tester, english.agree);
      await tapText(tester, 'Open notification access settings');
      await returnFromAndroidSettings(tester, android);

      expect(find.text('Off. PaisaPilot doesn’t have notification access.'), findsOneWidget);
      await tapText(tester, 'Continue with manual entry');
      await tapText(tester, 'Skip for now');
      expect(android.chosen, isEmpty);
      expect(android.calls, contains('forget'));
      await addTea(tester);
      expect(store.data.entries.single.source, EntrySource.manual);
    });

    testWidgets('are shown as on only once Android allows them', (tester) async {
      final android = FakeAndroid();
      await open(tester, PhoneStore(), android: android);
      await tapText(tester, 'Get started');
      await tapText(tester, 'Set up payment alerts');
      await tap(tester, appSwitch('PhonePe'));
      await tapText(tester, english.agree);
      android
        ..access = true
        ..connected = true;
      await returnFromAndroidSettings(tester, android);
      expect(find.text('On for PhonePe.'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
      expect(find.text('Continue with manual entry'), findsNothing);
    });

    testWidgets('that are unavailable never block setup', (tester) async {
      final android = FakeAndroid()..statusAvailable = false;
      await open(tester, PhoneStore(const LedgerData(setup: SetupStage.started)), android: android);
      await tapText(tester, 'Set up payment alerts');
      expect(find.text(english.alertsUnavailable), findsOneWidget);
      await tapText(tester, 'Continue with manual entry');
      await tapText(tester, 'Skip for now');
      expect(find.text('No expenses recorded yet'), findsOneWidget);
    });

    testWidgets('that can’t be confirmed off still allow manual entry', (tester) async {
      final android = FakeAndroid()..chosen = {phonePe};
      final store = PhoneStore(const LedgerData(setup: SetupStage.started));
      await open(tester, store, android: android);
      android
        ..forgetGate = Completer<void>().future
        ..statusAvailable = false;
      await tapText(tester, 'Continue with manual entry');
      expect(find.text(english.checking), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('2 of 3'), findsOneWidget, reason: 'the person decides what to do next');
      expect(find.text(english.manualFailed), findsOneWidget);

      await tapText(tester, english.keepAlerts);
      await tapText(tester, 'Skip for now');
      expect(find.textContaining(english.alertsUnavailable), findsOneWidget);
      await addTea(tester);
      expect(store.data.entries.single.source, EntrySource.manual);
    });

    testWidgets('are explained in Hindi before a Hindi reader gives access', (tester) async {
      final android = FakeAndroid();
      await open(
        tester,
        PhoneStore(const LedgerData(language: AppLanguage.hindi, setup: SetupStage.started)),
        android: android,
      );
      await tapText(tester, hindi.setUpAlerts);
      expect(find.text(hindi.broadAccess), findsOneWidget);
      expect(find.text(hindi.queueNote), findsOneWidget);
      expect(find.text(hindi.openAccess), findsOneWidget);
    });

    testWidgets('are not offered on iPhone', (tester) async {
      await open(tester, PhoneStore());
      await tapText(tester, 'Get started');
      expect(find.text('Set up payment alerts'), findsNothing);
      expect(find.text('Payment alerts'), findsNothing);
      expect(find.text(english.manualOnly), findsOneWidget);
      expect(find.text('Use manual entry'), findsOneWidget);
    });
  });

  group('UPI apps', () {
    Future<void> reachApps(WidgetTester tester, PhoneStore store, FakeAndroid android) async {
      await open(tester, store, android: android);
      await tapText(tester, 'Get started');
      await tapText(tester, 'Set up payment alerts');
    }

    testWidgets('a bank app alone finishes setup without asking for alert access', (tester) async {
      final android = FakeAndroid();
      final store = PhoneStore();
      await reachApps(tester, store, android);
      await tap(tester, appSwitch('Kotak Bank'));
      expect(store.data.paymentApps.single.name, 'Kotak Bank');
      final button = find.widgetWithText(FilledButton, english.openAccess);
      expect(tester.widget<FilledButton>(button).onPressed, isNull);

      await tapText(tester, english.continueManually);
      await tapText(tester, english.skipGoal);
      expect(find.text(english.emptyTitle), findsOneWidget);
      expect(store.data.paymentApps.single.name, 'Kotak Bank');
      expect(store.data.setup, SetupStage.done);
      for (final call in ['openAccessSettings', 'setSource', 'forget']) {
        expect(android.calls, isNot(contains(call)), reason: call);
      }
    });

    testWidgets('choosing manual entry turns alerts off and keeps a picked bank app', (
      tester,
    ) async {
      final android = FakeAndroid();
      final store = PhoneStore();
      await reachApps(tester, store, android);
      await tap(tester, appSwitch('PhonePe'));
      await tapText(tester, english.agree);
      await tap(tester, appSwitch('Kotak Bank'));
      expect(android.chosen, {phonePe});
      await tapText(tester, english.continueManually);
      expect(find.text('3 of 3'), findsOneWidget);
      expect(android.chosen, isEmpty);
      expect(store.data.paymentApps.single.name, 'Kotak Bank');
    });

    testWidgets('one picked before a restart is kept, and can be removed once it is gone', (
      tester,
    ) async {
      final store = PhoneStore(
        LedgerData(
          setup: SetupStage.started,
          paymentApps: [PaymentApp.of('com.example.kotak', 'Kotak Bank')!],
        ),
      );
      await open(tester, store, android: FakeAndroid(), installed: const [phonePeApp]);
      expect(find.text('2 of 3'), findsOneWidget);
      await tapText(tester, 'Set up payment alerts');
      expect(find.text(english.appMissing), findsOneWidget);
      await tap(tester, appSwitch('Kotak Bank'));
      expect(store.data.paymentApps, isEmpty);
      expect(appSwitch('Kotak Bank'), findsNothing);
    });

    testWidgets('that can’t be looked up never block setup', (tester) async {
      await open(tester, PhoneStore(), android: FakeAndroid());
      upi.fails = true;
      await tapText(tester, 'Get started');
      await tapText(tester, 'Set up payment alerts');
      expect(find.text(english.upiAppsUnavailable), findsOneWidget);
      await tapText(tester, english.continueManually);
      expect(find.text('3 of 3'), findsOneWidget);
    });

    testWidgets('a pick that was not saved says so and stays off', (tester) async {
      final store = PhoneStore();
      await reachApps(tester, store, FakeAndroid());
      store.full = true;
      await tap(tester, appSwitch('Kotak Bank'));
      expect(find.text(english.saveFailed), findsOneWidget);
      expect(tester.widget<SwitchListTile>(appSwitch('Kotak Bank')).value, isFalse);
    });

    testWidgets('are never asked for on iPhone, which still adds expenses by hand', (tester) async {
      final store = PhoneStore();
      await open(tester, store);
      await tapText(tester, 'Get started');
      expect(find.text(english.manualApps), findsNothing);
      await tapText(tester, 'Use manual entry');
      await tapText(tester, 'Skip for now');
      await addTea(tester);
      expect(store.data.entries.single.source, EntrySource.manual);
      expect(upi.calls, isEmpty);
    });
  });

  group('savings goal', () {
    Future<void> reachGoal(WidgetTester tester, PhoneStore store) async {
      await open(tester, store);
      await tapText(tester, 'Get started');
      await tapText(tester, 'Use manual entry');
    }

    testWidgets('is checked, saved and shown with nothing put aside', (tester) async {
      final store = PhoneStore();
      await reachGoal(tester, store);
      await tapText(tester, 'Save goal');
      expect(find.text(english.goalNameError), findsOneWidget);
      expect(find.text(english.goalAmountError), findsOneWidget);
      expect(store.data.setup, SetupStage.started);

      await tester.enterText(find.byType(TextFormField).at(0), '  Goa   trip ');
      await tester.enterText(find.byType(TextFormField).at(1), '12,000');
      await tapText(tester, 'Save goal');
      expect(store.data.goal!.name, 'Goa trip');
      expect(store.data.goal!.targetPaise, 1200000);
      expect(find.text('Goa trip'), findsOneWidget);
      expect(find.text('₹12,000 target. Nothing put aside yet.'), findsOneWidget);
    });

    testWidgets('can be changed or removed later, with undo', (tester) async {
      final store = PhoneStore();
      await reachGoal(tester, store);
      await tester.enterText(find.byType(TextFormField).at(0), 'Goa trip');
      await tester.enterText(find.byType(TextFormField).at(1), '12000');
      await tapText(tester, 'Save goal');

      await tapText(tester, 'Goa trip');
      expect(find.text('12,000'), findsOneWidget, reason: 'starts from the saved amount');
      await tester.enterText(find.widgetWithText(TextFormField, english.goalAmount), '15000');
      await tester.tap(find.text('Save goal'));
      await tester.pumpAndSettle();
      expect(store.data.goal!.targetPaise, 1500000);

      await tapText(tester, 'Goa trip');
      await tester.tap(find.text('Remove goal'));
      await tester.pumpAndSettle();
      expect(store.data.goal, isNull);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(store.data.goal!.name, 'Goa trip');
    });

    testWidgets('adds only what the person says, with undo and a way to take it back', (
      tester,
    ) async {
      final store = PhoneStore(
        const LedgerData(
          setup: SetupStage.done,
          goal: SavingsGoal(name: 'Goa trip', targetPaise: 1200000),
        ),
      );
      await open(tester, store);
      final amount = find.widgetWithText(TextFormField, english.asideAmount);
      Future<void> add(String rupees) async {
        await tapText(tester, 'Goa trip');
        await tester.enterText(amount, rupees);
        await tester.tap(find.text('Add to goal'));
        await tester.pumpAndSettle();
      }

      await add('');
      expect(find.text(english.goalAmountError), findsOneWidget);
      expect(store.data.goal!.aside, isEmpty);
      await tester.enterText(amount, '500');
      await tester.tap(find.text('Add to goal'));
      await tester.pumpAndSettle();
      expect(find.text('₹500 added to your goal.'), findsOneWidget);
      expect(find.text('₹500 of ₹12,000 put aside'), findsOneWidget);
      expect(store.data.entries, isEmpty, reason: 'it is not a payment');

      await add('250.50');
      expect(store.data.goal!.asidePaise, 75050);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(store.data.goal!.asidePaise, 50000);

      // Changing the goal itself keeps what was put aside.
      await tapText(tester, 'Goa trip');
      await tester.enterText(find.widgetWithText(TextFormField, english.goalAmount), '400');
      await tester.tap(find.text('Save goal'));
      await tester.pumpAndSettle();
      expect(find.text('Target reached: ₹500 of ₹400 put aside'), findsOneWidget);

      await tapText(tester, 'Goa trip');
      await tester.tap(find.text('Take back ₹500 from 25 Dec'));
      await tester.pumpAndSettle();
      expect(find.text('₹500 taken back.'), findsOneWidget);
      expect(store.data.goal!.aside, isEmpty);
    });

    testWidgets('an amount typed before Save goal is kept, or refused if it is unclear', (
      tester,
    ) async {
      final store = PhoneStore(
        const LedgerData(
          setup: SetupStage.done,
          goal: SavingsGoal(name: 'Goa trip', targetPaise: 1200000),
        ),
      );
      await open(tester, store);
      await tapText(tester, 'Goa trip');
      final amount = find.widgetWithText(TextFormField, english.asideAmount);
      await tester.enterText(amount, 'some');
      await tester.tap(find.text('Save goal'));
      await tester.pumpAndSettle();
      expect(find.text(english.goalAmountError), findsOneWidget);
      expect(store.data.goal!.aside, isEmpty);
      await tester.enterText(amount, '500');
      await tester.tap(find.text('Save goal'));
      await tester.pumpAndSettle();
      expect(find.text('₹500 of ₹12,000 put aside'), findsOneWidget);
      expect(store.data.goal!.asidePaise, 50000);
    });

    testWidgets('an amount that was not saved says so and stays typed', (tester) async {
      final store = PhoneStore(
        const LedgerData(
          setup: SetupStage.done,
          goal: SavingsGoal(name: 'Goa trip', targetPaise: 1200000),
        ),
      );
      await open(tester, store);
      await tapText(tester, 'Goa trip');
      store.full = true;
      await tester.enterText(find.widgetWithText(TextFormField, english.asideAmount), '500');
      await tester.tap(find.text('Add to goal'));
      await tester.pumpAndSettle();
      expect(find.text(english.saveFailed), findsOneWidget);
      expect(find.text('500'), findsOneWidget);
      expect(store.data.goal!.aside, isEmpty);
    });

    testWidgets('removed from a Today with entries still offers undo', (tester) async {
      final store = PhoneStore(
        LedgerData(
          entries: maps(canonicalWeek['entries']).map(Entry.fromJson).toList(),
          goal: const SavingsGoal(name: 'Goa trip', targetPaise: 1200000),
        ),
      );
      await open(tester, store);
      await tapText(tester, 'Goa trip');
      await tester.tap(find.text('Remove goal'));
      await tester.pumpAndSettle();
      expect(find.text('Set a savings goal'), findsNothing, reason: 'the whole panel is gone');
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('Goa trip'), findsOneWidget);
    });
  });

  group('when the phone can’t save', () {
    testWidgets('each step stays put, says so and can be tried again', (tester) async {
      final store = PhoneStore()..full = true;
      await open(tester, store);
      await tapText(tester, 'Get started');
      expect(find.text('1 of 3'), findsOneWidget);
      expect(find.text(english.saveFailed), findsOneWidget);
      store.full = false;
      await tapText(tester, 'Get started');
      expect(find.text(english.saveFailed), findsNothing);
      await tapText(tester, 'Use manual entry');

      store.full = true;
      await tester.enterText(find.byType(TextFormField).at(0), 'Goa trip');
      await tester.enterText(find.byType(TextFormField).at(1), '12000');
      await tapText(tester, 'Save goal');
      expect(find.text(english.saveFailed), findsOneWidget);
      expect(find.text('Goa trip'), findsOneWidget, reason: 'what they typed is kept');
      expect(store.data.goal, isNull);
      expect(store.data.needsSetup, isTrue);

      store.full = false;
      await tapText(tester, 'Save goal');
      expect(store.data.goal!.name, 'Goa trip');
      expect(find.text('No expenses recorded yet'), findsOneWidget);
    });

    testWidgets('a language that was not saved is not shown as chosen', (tester) async {
      final store = PhoneStore()..full = true;
      await open(tester, store);
      await tapText(tester, 'हिन्दी');
      expect(find.text(english.saveFailed), findsOneWidget);
      expect(find.text('Get started'), findsOneWidget);
      expect(store.data.language, AppLanguage.english);
    });
  });

  group('a restart during setup', () {
    testWidgets('before Get started shows the welcome again, in the chosen language', (
      tester,
    ) async {
      final store = PhoneStore();
      await open(tester, store);
      await tapText(tester, 'हिन्दी');
      await open(tester, store);
      expect(find.text(hindi.getStarted), findsOneWidget);
    });

    testWidgets('while Android’s settings were open returns to payment alerts', (tester) async {
      final android = FakeAndroid();
      final store = PhoneStore();
      await open(tester, store, android: android);
      await tapText(tester, 'Get started');
      await tapText(tester, 'Set up payment alerts');
      await tap(tester, appSwitch('PhonePe'));
      await tapText(tester, english.agree);
      android
        ..access = true
        ..connected = true;
      await open(tester, store, android: android);
      expect(find.text('2 of 3'), findsOneWidget);
      expect(find.text('On for PhonePe.'), findsOneWidget);
    });
  });

  group('someone already using PaisaPilot', () {
    /// What the app saved before setup existed.
    PhoneStore older(LedgerData data) => PhoneStore()
      ..saved = jsonEncode(
        data.toJson()
          ..remove('setup')
          ..remove('language')
          ..remove('goal'),
      );

    testWidgets('with entries goes straight to Today and keeps everything', (tester) async {
      final entries = maps(canonicalWeek['entries']).map(Entry.fromJson).toList();
      final store = older(LedgerData(entries: entries));
      final before = store.saved;
      await open(tester, store, android: FakeAndroid());
      expect(find.text('Get started'), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(store.saved, before, reason: 'opening changes nothing');
    });

    testWidgets('with only settings goes straight to Today', (tester) async {
      final store = older(const LedgerData(aiEnabled: true));
      await open(tester, store);
      expect(find.text('No expenses recorded yet'), findsOneWidget);
      expect(store.data.aiEnabled, isTrue);
    });

    testWidgets('with only payment apps chosen keeps them and skips setup', (tester) async {
      final android = FakeAndroid()
        ..access = true
        ..connected = true
        ..chosen = {phonePe};
      final store = PhoneStore();
      await open(tester, store, android: android);
      expect(find.text('No expenses recorded yet'), findsOneWidget);
      expect(android.chosen, {phonePe});
      expect(android.calls, isNot(contains('setSource')));
      expect(store.data.setup, SetupStage.done);
    });
  });

  group('a ledger that is locked or erased', () {
    testWidgets('never shows setup over a locked ledger, and starts over once erased', (
      tester,
    ) async {
      final store = PhoneStore()..locked = true;
      await open(tester, store);
      expect(find.text('We can’t open your ledger'), findsOneWidget);
      expect(find.text('Get started'), findsNothing);
      await tapText(tester, 'Erase and start again');
      await tester.tap(find.widgetWithText(TextButton, 'Erase everything'));
      await tester.pumpAndSettle();
      expect(find.text('Get started'), findsOneWidget);
      expect(find.text(english.startedOver(alerts: false)), findsOneWidget);
    });

    testWidgets('returns to the welcome after erasing in Settings', (tester) async {
      final android = FakeAndroid()
        ..access = true
        ..connected = true
        ..chosen = {phonePe};
      final store = PhoneStore(
        const LedgerData(language: AppLanguage.hindi, setup: SetupStage.done),
      );
      await open(tester, store, android: android);
      await tap(tester, find.byTooltip(hindi.settings));
      await tapText(tester, hindi.erase);
      expect(find.text(hindi.eraseTitle), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, hindi.erase).last);
      await tester.pumpAndSettle();
      expect(find.text('Get started'), findsOneWidget);
      expect(find.text(english.startedOver(alerts: true)), findsOneWidget);
      expect(android.chosen, isEmpty);
      expect(store.data.needsSetup, isTrue);
    });
  });

  testWidgets('Back from another tab returns to Today', (tester) async {
    await open(tester, PhoneStore(const LedgerData(setup: SetupStage.done)));
    await tapText(tester, 'Transactions');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('No expenses recorded yet'), findsOneWidget);
    expect(find.text('Set a savings goal'), findsOneWidget);
  });

  for (final language in AppLanguage.values) {
    for (final phone in ['Android', 'iPhone']) {
      testWidgets('fits 320 dp at 200% text in ${language.name} on $phone', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final android = phone == 'Android' ? FakeAndroid() : null;
        final s = Strings.of(language);
        final store = PhoneStore(LedgerData(language: language));
        await open(tester, store, android: android, size: const Size(320, 640));

        /// Lays out the whole page, not just what fits above the fold.
        Future<void> scrollThrough() async {
          for (var i = 0; i < 25; i++) {
            await tester.dragFrom(
              tester.getRect(find.byType(ListView).last).topCenter + const Offset(0, 40),
              const Offset(0, -200),
            );
            await tester.pumpAndSettle();
          }
          expect(tester.takeException(), isNull);
        }

        await scrollThrough();
        await tapText(tester, s.getStarted);
        await scrollThrough();
        if (android == null) {
          await tapText(tester, s.useManual);
        } else {
          await tapText(tester, s.setUpAlerts);
          await tap(tester, appSwitch('PhonePe'));
          await scrollThrough();
          await tapText(tester, s.agree);
          await scrollThrough();
          await tapText(tester, s.continueManually);
        }
        store.full = true;
        await tapText(tester, s.skipGoal);
        await scrollThrough();
        store.full = false;
        await tapText(tester, s.skipGoal);
        await scrollThrough();
        await tap(tester, find.text(s.setGoal));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('setup meets tap target, label and contrast guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    Future<void> check() async {
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    }

    await open(tester, PhoneStore(), android: FakeAndroid());
    await check();
    await tapText(tester, 'Get started');
    await check();
    await tapText(tester, 'Use manual entry');
    await check();
    await tapText(tester, 'Skip for now');
    await check();
    handle.dispose();
  });
}
