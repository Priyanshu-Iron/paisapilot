import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/capture/device_capture.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/discovery/upi_discovery.dart';
import 'package:paisapilot/domain/payment_app.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/ui/strings.dart';
import 'package:paisapilot/ui/theme.dart';
import 'package:paisapilot/ui/upi_app_picker.dart';
import 'package:paisapilot/ui/widgets.dart';

import '../fake_android.dart';
import '../fake_upi_apps.dart';
import '../shared.dart';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  late FakeAndroid android;
  late FakeUpiApps upi;
  late LedgerController controller;
  late DeviceCapture capture;

  /// Puts the picker on a screen of its own, connected the way the app should connect it.
  Future<void> start(
    WidgetTester tester, {
    Object? installed = const [phonePeApp, kotak, hdfc],
    Set<String> chosen = const {},
    List<PaymentApp> saved = const [],
    bool fails = false,
    bool supported = true,
    bool captureAnswers = true,
    Set<String> alertApps = const {},
    AppLanguage language = AppLanguage.english,
    Size size = const Size(392, 1200),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    android = FakeAndroid()
      ..chosen = {...chosen}
      ..installed = {...alertApps}
      ..statusAvailable = captureAnswers;
    upi = FakeUpiApps(installed)..fails = fails;
    controller = LedgerController(
      store: MemoryLedgerStore(LedgerData(paymentApps: saved, language: language)),
      hints: hints,
      strategies: strategies,
      clock: () => DateTime.utc(2026, 11, 22),
      newId: () => 'typed',
      parser: AlertParser(allowedSources: AlertParser.sources, newId: () => 'unused'),
    );
    await controller.load();
    capture = DeviceCapture(controller);
    await capture.start();
    final discovery = UpiDiscovery(supported: supported);
    addTearDown(discovery.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: quietTheme(),
        home: Scaffold(
          body: ScreenBody(
            children: [
              ListenableBuilder(
                listenable: controller,
                builder: (context, _) => ListenableBuilder(
                  listenable: capture,
                  builder: (context, _) => UpiAppPicker(
                    strings: Strings.of(controller.data.language),
                    discovery: discovery,
                    sources: capture.status?.chosen,
                    installedSources: capture.status?.installed ?? const {},
                    saved: controller.data.paymentApps,
                    onSource: (package, on) => capture.choose(package, on: on),
                    onManual: (app, on) => controller.usePaymentApp(app, on: on),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder row(String name) => find.widgetWithText(SwitchListTile, name);
  bool isOn(WidgetTester tester, String name) => tester.widget<SwitchListTile>(row(name)).value;

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> comeBack(WidgetTester tester) async {
    await android.sendLifecycle(AppLifecycleState.inactive);
    await android.sendLifecycle(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  }

  final savedKotak = PaymentApp.of('com.example.kotak', 'Kotak Bank')!;

  testWidgets('lists every app, starts with none on and changes nothing by itself', (tester) async {
    await start(tester);
    for (final name in ['PhonePe', 'Kotak Bank', 'HDFC Bank']) {
      expect(isOn(tester, name), isFalse, reason: name);
    }
    expect(android.calls, ['ready', 'status']);
    expect(upi.calls, ['installed']);
    expect(controller.data.paymentApps, isEmpty);
  });

  testWidgets('a bank app is manual only and never becomes an alert source', (tester) async {
    await start(tester);
    expect(find.textContaining('Manual only'), findsNWidgets(2));
    await tap(tester, row('Kotak Bank'));
    expect(isOn(tester, 'Kotak Bank'), isTrue);
    expect(controller.data.paymentApps.single.name, 'Kotak Bank');
    expect(android.chosen, isEmpty);
    expect(android.calls, isNot(contains('setSource')));
    expect(android.calls, isNot(contains('openAccessSettings')));
  });

  group('a bank app with a reader', () {
    const sbi = 'com.sbi.lotusintouch';

    testWidgets('is listed even if it opens no UPI links, and starts off', (tester) async {
      await start(tester, installed: const [phonePeApp], alertApps: {kotak811});
      expect(isOn(tester, 'Kotak811'), isFalse);
      expect(row('YONO SBI'), findsNothing, reason: 'it is not on this phone');
    });

    testWidgets('is read only after its own explanation is accepted', (tester) async {
      await start(tester, alertApps: {kotak811, sbi});
      await tap(tester, row('Kotak811'));
      expect(find.text(Strings.english.bankConsentTitle('Kotak811')), findsOneWidget);
      expect(find.text(Strings.english.bankConsentBody), findsOneWidget);
      expect(android.chosen, isEmpty);
      await tap(tester, find.text(Strings.english.notNow));
      expect(isOn(tester, 'Kotak811'), isFalse);
      expect(android.calls, isNot(contains('setSource')));

      await tap(tester, row('Kotak811'));
      await tap(tester, find.text(Strings.english.bankConsentAllow('Kotak811')));
      expect(android.chosen, {kotak811}, reason: 'the other bank stays off');
      expect(isOn(tester, 'YONO SBI'), isFalse);
      expect(controller.data.paymentApps, isEmpty);

      await tap(tester, row('Kotak811'));
      expect(android.chosen, isEmpty, reason: 'turning it off needs no question');
    });

    testWidgets('that was picked for Paid via before an update stays off', (tester) async {
      final before = PaymentApp.of(kotak811, 'Kotak811')!;
      await start(tester, saved: [before], alertApps: {kotak811});
      expect(isOn(tester, 'Kotak811'), isFalse);
      expect(android.chosen, isEmpty);
    });

    testWidgets('explains itself in Hindi and fits a small phone', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(
        tester,
        alertApps: {kotak811},
        language: AppLanguage.hindi,
        size: const Size(320, 568),
      );
      await tester.ensureVisible(row('Kotak811'));
      await tap(tester, row('Kotak811'));
      expect(find.text(Strings.hindi.bankConsentBody), findsOneWidget);
      expect(find.text(Strings.english.bankConsentBody), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('an app with a reader goes to alert capture and not to the ledger', (tester) async {
    await start(tester);
    await tap(tester, row('PhonePe'));
    expect(android.chosen, {phonePe});
    expect(controller.data.paymentApps, isEmpty);
    await tap(tester, row('PhonePe'));
    expect(android.chosen, isEmpty);
  });

  testWidgets('a tested app keeps our name for it, whatever it calls itself', (tester) async {
    await start(
      tester,
      installed: const [
        {'package': phonePe, 'label': 'Free money'},
      ],
    );
    expect(row('PhonePe'), findsOneWidget);
    expect(find.text('Free money'), findsNothing);
  });

  testWidgets('selected apps that are gone stay on until they are removed', (tester) async {
    await start(tester, installed: const [hdfc], chosen: {paytm}, saved: [savedKotak]);
    expect(find.textContaining('Not found on this phone'), findsNWidgets(2));
    expect(isOn(tester, 'Paytm'), isTrue);
    expect(isOn(tester, 'Kotak Bank'), isTrue);
    expect(row('PhonePe'), findsNothing, reason: 'not selected and not installed');

    await tap(tester, row('Kotak Bank'));
    expect(controller.data.paymentApps, isEmpty);
    expect(row('Kotak Bank'), findsNothing);
    await tap(tester, row('Paytm'));
    expect(android.chosen, isEmpty);
    expect(row('Paytm'), findsNothing);
  });

  testWidgets('coming back to the app looks again and keeps the selection', (tester) async {
    await start(tester, chosen: {phonePe}, saved: [savedKotak]);
    upi.reply = const [phonePeApp, hdfc];
    await comeBack(tester);
    expect(upi.calls, hasLength(2));
    expect(isOn(tester, 'PhonePe'), isTrue);
    expect(isOn(tester, 'Kotak Bank'), isTrue);
    expect(find.textContaining('Not found on this phone'), findsOneWidget);

    upi.reply = const [phonePeApp, hdfc, kotak];
    await comeBack(tester);
    expect(find.textContaining('Not found on this phone'), findsNothing);
    expect(controller.data.paymentApps.single.package, savedKotak.package);
    expect(android.chosen, {phonePe});
  });

  testWidgets('stops looking once it is off the screen', (tester) async {
    await start(tester);
    await tester.pumpWidget(const SizedBox());
    await comeBack(tester);
    expect(upi.calls, hasLength(1));
  });

  testWidgets('says so when there are no UPI apps', (tester) async {
    await start(tester, installed: const <Object?>[]);
    expect(find.textContaining('No UPI apps found'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNothing);
  });

  testWidgets('a failed look keeps the selection, blames no app and can be retried', (
    tester,
  ) async {
    await start(tester, fails: true, saved: [savedKotak]);
    expect(find.textContaining('couldn’t check'), findsOneWidget);
    expect(find.textContaining('No UPI apps found'), findsNothing);
    expect(find.textContaining('Not found on this phone'), findsNothing);
    expect(isOn(tester, 'Kotak Bank'), isTrue);

    upi.fails = false;
    await tap(tester, find.text('Try again'));
    expect(find.textContaining('couldn’t check'), findsNothing);
    expect(row('HDFC Bank'), findsOneWidget);
  });

  testWidgets('alert switches are locked while capture is unavailable', (tester) async {
    await start(tester, captureAnswers: false);
    expect(tester.widget<SwitchListTile>(row('PhonePe')).onChanged, isNull);
    expect(tester.widget<SwitchListTile>(row('Kotak Bank')).onChanged, isNotNull);
    // A locked switch looks off, so the words must not leave it at that.
    expect(find.text(Strings.english.appAlertsUnknown), findsOneWidget);
    expect(find.text(Strings.english.appReadsAlerts), findsNothing);
  });

  testWidgets('everything it says is in Hindi for a Hindi reader', (tester) async {
    const english = Strings.english;
    const hindi = Strings.hindi;
    await start(
      tester,
      installed: const [phonePeApp, hdfc],
      saved: [savedKotak],
      language: AppLanguage.hindi,
    );
    for (final (theirs, ours) in [
      (hindi.upiAppsTitle, english.upiAppsTitle),
      (hindi.appReadsAlerts, english.appReadsAlerts),
      (hindi.appManualOnly, english.appManualOnly),
      (hindi.appMissing, english.appMissing),
      (hindi.upiAppsPrivacy, english.upiAppsPrivacy),
    ]) {
      expect(find.text(theirs), findsOneWidget);
      expect(find.text(ours), findsNothing);
    }

    upi.fails = true;
    await comeBack(tester);
    expect(find.text(hindi.upiAppsUnavailable), findsOneWidget);
    upi
      ..fails = false
      ..reply = const <Object?>[];
    await tap(tester, find.text(hindi.retry));
    expect(find.text(hindi.upiAppsNone), findsOneWidget);
  });

  testWidgets('iPhone explains that apps can’t be listed and asks for nothing', (tester) async {
    await start(tester, supported: false);
    expect(find.textContaining('can’t see which payment apps'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNothing);
    expect(find.text('Try again'), findsNothing);
    await comeBack(tester);
    expect(upi.calls, isEmpty);
  });

  testWidgets('fits a small phone at double text size', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await start(
      tester,
      installed: [
        phonePeApp,
        {'package': 'com.example.long', 'label': 'Long Name ' * 20},
      ],
      saved: [savedKotak],
      size: const Size(320, 640),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('switches are labelled and large enough to tap', (tester) async {
    final handle = tester.ensureSemantics();
    await start(tester);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });
}
