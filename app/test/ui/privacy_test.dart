import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/capture/app_openings.dart';
import 'package:paisapilot/capture/device_capture.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/discovery/upi_discovery.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/privacy_policy.dart';
import 'package:paisapilot/ui/device_app.dart';
import 'package:paisapilot/ui/privacy.dart';
import 'package:paisapilot/ui/strings.dart';
import 'package:paisapilot/ui/whats_new.dart';
import 'package:paisapilot/ui/widgets.dart' show Panel;

import '../connected.dart';
import '../fake_android.dart';
import '../fake_upi_apps.dart';
import '../shared.dart';
import 'whats_new_test.dart' show TextStore;

/// What a person is told before alerts are read, and what an older ledger's owner is told once.
void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  const s = Strings.english;
  const paid = '₹120.00 paid to SRI PRINT POINT via UPI. UPI Ref 512345678901.';
  final now = DateTime.parse('2026-12-29T18:00:00+05:30');
  final consent = find.byType(AlertsConsentScreen);
  final revised = find.byType(PrivacyNewsScreen);
  final policy = find.byType(PrivacyScreen);
  final phonePeSwitch = find.widgetWithText(SwitchListTile, 'PhonePe');

  late LedgerController controller;

  /// What v0.5.3 leaves behind: it has never heard of either mark.
  Map<String, dynamic> oldLedger({AppLanguage language = AppLanguage.english}) =>
      LedgerData(
          entries: [
            Entry(
              id: 'a',
              source: EntrySource.manual,
              at: now.subtract(const Duration(hours: 1)),
              merchant: 'Neem Cafe',
              amountPaise: 4000,
              kind: EntryKind.expense,
              status: EntryStatus.settled,
            ),
          ],
          setup: SetupStage.done,
          language: language,
          newsSeen: 14,
        ).toJson()
        ..remove('privacy_seen')
        ..remove('alerts_agreed');

  FakeAndroid reading() => FakeAndroid()
    ..access = true
    ..connected = true
    ..chosen = {phonePe};

  /// A cold start on [store].
  Future<void> open(
    WidgetTester tester,
    TextStore store, {
    FakeAndroid? android,
    Map<String, Object?>? tapped,
    int? build = currentBuild,
    Size size = const Size(392, 3000),
    http.Client? internet,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var waiting = tapped;
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(AppOpenings.channel, (call) async {
        final was = waiting;
        waiting = null;
        return was;
      });
    addTearDown(() => messenger.setMockMethodCallHandler(AppOpenings.channel, null));
    if (android != null) FakeUpiApps(const [phonePeApp, kotak]);
    final discovery = UpiDiscovery(supported: android != null);
    addTearDown(discovery.dispose);
    controller = LedgerController(
      store: store,
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'typed',
      assistant: internet == null ? null : connection(internet),
      parser: android == null
          ? null
          : AlertParser(allowedSources: AlertParser.sources, newId: () => 'unused'),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      DeviceApp(
        controller: controller,
        capture: android == null ? null : DeviceCapture(controller),
        discovery: discovery,
        openings: android == null ? null : AppOpenings(),
        newsBuild: build,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target.last);
    await tester.tap(target.hitTestable().last);
    await tester.pumpAndSettle();
  }

  /// A ledger whose owner has read this policy and has no alerts on.
  TextStore current() =>
      TextStore({...oldLedger(), 'news_seen': currentBuild, 'privacy_seen': privacyVersion});

  group('before any alert is read', () {
    testWidgets('a page says what is collected, why, in the background, and who may get it', (
      tester,
    ) async {
      final android = FakeAndroid()
        ..access = true
        ..connected = true;
      final store = current();
      await open(tester, store, android: android);
      await tap(tester, find.byTooltip('Settings'));
      await tap(tester, phonePeSwitch);
      expect(consent, findsOneWidget);
      for (final line in s.alertsDisclosure) {
        expect(find.text(line), findsOneWidget);
      }
      final all = s.alertsDisclosure.join(' ');
      for (final said in [
        'collects',
        'even when the app is closed',
        'every app',
        'shop or person, amount, time, reference',
        'never saved to storage or sent',
        'Sarvam',
        'Send once',
      ]) {
        expect(all, contains(said));
      }
      expect(android.chosen, isEmpty, reason: 'nobody has agreed yet');
      expect(android.calls, isNot(contains('setSource')));
      await android.deliver(paid, at: now);
      expect(controller.data.entries, hasLength(1));
    });

    testWidgets('Not now and Back both leave it off, and typing still works', (tester) async {
      final android = FakeAndroid();
      final store = current();
      await open(tester, store, android: android);
      await tap(tester, find.byTooltip('Settings'));
      await tap(tester, phonePeSwitch);
      await tap(tester, find.text(s.notNow));
      expect(consent, findsNothing);
      await tap(tester, phonePeSwitch);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(consent, findsNothing);
      expect(android.chosen, isEmpty);
      expect(android.calls, isNot(contains('openAccessSettings')));
      expect(store.json, isNot(contains('alerts_agreed')));
      expect(tester.widget<SwitchListTile>(phonePeSwitch).value, isFalse);

      await tap(tester, find.byTooltip('Back'));
      await tap(tester, find.text('Add expense'));
      await tester.enterText(find.byType(TextFormField).at(0), '40');
      await tester.enterText(find.byType(TextFormField).at(1), 'Tea Stall');
      await tap(tester, find.text('Save expense'));
      expect(controller.data.entries, hasLength(2));
    });

    testWidgets('Agree turns on the app that was picked, and only then', (tester) async {
      final android = FakeAndroid()
        ..access = true
        ..connected = true;
      final store = current();
      await open(tester, store, android: android);
      await tap(tester, find.byTooltip('Settings'));
      await tap(tester, phonePeSwitch);
      await tap(tester, find.text(s.agree));
      expect(android.chosen, {phonePe});
      expect(store.json['alerts_agreed'], privacyVersion);
      await android.deliver(paid, at: now);
      expect(controller.data.entries.map((e) => e.source), contains(EntrySource.alert));
    });

    testWidgets('an agreement that can’t be saved turns nothing on', (tester) async {
      final android = FakeAndroid();
      final store = current();
      await open(tester, store, android: android);
      await tap(tester, find.byTooltip('Settings'));
      store.full = true;
      await tap(tester, phonePeSwitch);
      await tap(tester, find.text(s.agree));
      expect(android.chosen, isEmpty);
      expect(find.text(s.saveFailed), findsOneWidget);
    });

    testWidgets('turning the last app off is taking it back, so it is asked again', (tester) async {
      final android = reading();
      final store = TextStore({
        ...oldLedger(),
        'news_seen': currentBuild,
        'privacy_seen': privacyVersion,
        'alerts_agreed': privacyVersion,
      });
      await open(tester, store, android: android);
      await tap(tester, find.byTooltip('Settings'));
      await tap(tester, phonePeSwitch);
      expect(android.chosen, isEmpty);
      await android.deliver(paid, at: now);
      expect(controller.data.entries, hasLength(1), reason: 'nothing more is read');
      await tap(tester, phonePeSwitch);
      expect(consent, findsOneWidget);
      expect(android.chosen, isEmpty);
    });

    testWidgets('so does going on after a pause', (tester) async {
      final android = reading()..paused = true;
      await open(tester, current(), android: android, tapped: {'to': 'save'});
      await tap(tester, find.text(s.today));
      await tap(tester, find.byTooltip('Settings'));
      await tap(tester, find.widgetWithText(SwitchListTile, s.pause));
      expect(consent, findsOneWidget);
      await tap(tester, find.text(s.notNow));
      expect(android.paused, isTrue);
      await tap(tester, find.widgetWithText(SwitchListTile, s.pause));
      await tap(tester, find.text(s.agree));
      expect(android.paused, isFalse);
    });

    testWidgets('the way to Android’s access settings asks too', (tester) async {
      final android = FakeAndroid()..chosen = {phonePe};
      final store = current();
      // As if the revised page was put off until the next start.
      await open(tester, store, android: android, tapped: {'to': 'save'});
      await tap(tester, find.text(s.today));
      await tap(tester, find.byTooltip('Settings'));
      await tap(tester, find.text(s.openAccess));
      expect(consent, findsOneWidget);
      expect(android.calls, isNot(contains('openAccessSettings')));
      await tap(tester, find.text(s.agree));
      expect(android.calls, contains('openAccessSettings'));
    });
  });

  group('an older ledger', () {
    testWidgets('with alerts on asks once, and keeps reading as it did until then', (tester) async {
      final android = reading();
      final store = TextStore(oldLedger());
      final before = store.json;
      await open(tester, store, android: android);
      expect(revised, findsOneWidget);
      for (final line in s.alertsDisclosure) {
        expect(find.text(line), findsOneWidget);
      }
      expect(find.text(s.alertsStillRead), findsOneWidget);
      expect(android.calls, isNot(contains('setSource')));
      expect(android.chosen, {phonePe});
      expect(store.json, before, reason: 'showing it changes nothing');

      await tap(tester, find.text(s.keepReading));
      expect(revised, findsNothing);
      expect(android.chosen, {phonePe}, reason: 'no app was added');
      expect(store.json['alerts_agreed'], privacyVersion);
      expect(store.json['ai_enabled'], isFalse);
      expect(controller.data.entries.single.merchant, 'Neem Cafe');

      await open(tester, store, android: android);
      expect(revised, findsNothing);
      expect(controller.data.entries.single.merchant, 'Neem Cafe');
    });

    testWidgets('is still asked about alerts if it read the notice without that question', (
      tester,
    ) async {
      final store = current();
      await open(tester, store, android: reading());
      expect(revised, findsOneWidget);
      expect(find.text(s.gotIt), findsNothing);
      await tap(tester, find.text(s.keepReading));
      expect(store.json['alerts_agreed'], privacyVersion);
    });

    testWidgets('can turn alerts off there, and keeps its entries', (tester) async {
      final android = reading()..chosen = {phonePe, kotak811};
      final store = TextStore(oldLedger());
      await open(tester, store, android: android);
      await tap(tester, find.text(s.turnAlertsOff));
      expect(revised, findsNothing);
      expect(android.chosen, isEmpty);
      expect(android.calls, isNot(contains('forget')), reason: 'widgets and questions stay');
      expect(store.json, isNot(contains('alerts_agreed')));
      expect(store.json['privacy_seen'], privacyVersion);
      expect(find.byType(WhatsNewScreen), findsOneWidget);
      expect(find.text(s.alertsNowOff), findsNothing, reason: 'it would cover Got it');
      await tap(tester, find.text(s.gotIt));
      expect(find.text(s.alertsNowOff), findsOneWidget);
      await android.deliver(paid, at: now);
      expect(controller.data.entries.single.merchant, 'Neem Cafe');
      await open(tester, store, android: android);
      expect(revised, findsNothing);
    });

    testWidgets('is told that alerts are off at once if there is no news', (tester) async {
      await open(tester, current(), android: reading());
      await tap(tester, find.text(s.turnAlertsOff));
      expect(find.byType(WhatsNewScreen), findsNothing);
      expect(find.text(s.alertsNowOff), findsOneWidget);
    });

    testWidgets('isn’t told that alerts are off if Android didn’t say so', (tester) async {
      final android = reading();
      final store = TextStore(oldLedger());
      await open(tester, store, android: android);
      android.statusAvailable = false;
      android.sourceFails = true;
      await tap(tester, find.text(s.turnAlertsOff));
      expect(revised, findsOneWidget);
      expect(find.text(s.alertsStillOn), findsOneWidget);
      expect(store.json, isNot(contains('privacy_seen')));
    });

    testWidgets('without alerts just reads it', (tester) async {
      final android = FakeAndroid();
      final store = TextStore(oldLedger());
      await open(tester, store, android: android);
      expect(revised, findsOneWidget);
      expect(find.text(s.keepReading), findsNothing);
      expect(find.text(s.alertsDisclosure.first), findsNothing);
      await tap(tester, find.text(s.gotIt));
      expect(store.json['privacy_seen'], privacyVersion);
      expect(store.json, isNot(contains('alerts_agreed')), reason: 'nobody agreed to alerts');
      expect(android.chosen, isEmpty);
    });

    testWidgets('reads it before the news, one after the other', (tester) async {
      final store = TextStore(oldLedger());
      await open(tester, store, android: FakeAndroid());
      expect(find.byType(WhatsNewScreen), findsNothing);
      await tap(tester, find.text(s.gotIt));
      expect(find.byType(WhatsNewScreen), findsOneWidget);
      await tap(tester, find.text(s.gotIt));
      expect(find.byType(NavigationBar), findsOneWidget);
    });

    testWidgets('a tap on a widget still goes where it leads, and it waits', (tester) async {
      final android = reading();
      final store = TextStore(oldLedger());
      await open(tester, store, android: android, tapped: {'to': 'save'});
      expect(revised, findsNothing);
      expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 3);
      expect(store.json, isNot(contains('alerts_agreed')));
      await open(tester, store, android: android);
      expect(revised, findsOneWidget);
    });

    testWidgets('the browser demo has no older ledger, so it never shows it', (tester) async {
      await open(tester, TextStore(oldLedger()), android: reading(), build: null);
      expect(revised, findsNothing);
    });

    testWidgets('a new ledger never sees it', (tester) async {
      final store = TextStore({});
      await open(tester, store);
      for (final next in [s.getStarted, s.useManual, s.skipGoal]) {
        await tap(tester, find.text(next));
        expect(revised, findsNothing);
      }
      expect(store.json['privacy_seen'], privacyVersion);
    });
  });

  testWidgets('reading, agreeing, refusing and turning off send nothing, and Sarvam stays off', (
    tester,
  ) async {
    final sent = <http.Request>[];
    final internet = MockClient((request) async {
      sent.add(request);
      return http.Response('{}', 200);
    });
    final android = reading();
    final store = TextStore(oldLedger());
    await open(tester, store, android: android, internet: internet);
    await tap(tester, link(s));
    await tap(tester, find.byTooltip('Back'));
    await tap(tester, find.text(s.keepReading));
    await tap(tester, find.text(s.gotIt));
    await android.deliver(paid, at: now);
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Settings'));
    await tap(tester, phonePeSwitch);
    await tap(tester, phonePeSwitch);
    await tap(tester, find.text(s.notNow));
    await tap(tester, phonePeSwitch);
    await tap(tester, find.text(s.agree));
    expect(android.chosen, {phonePe});
    expect(sent, isEmpty);
    expect(store.json['ai_enabled'], isFalse);
    expect(controller.data.entries, hasLength(2));
  });

  group('the policy', () {
    testWidgets('opens from Settings, the welcome page and the consent page', (tester) async {
      await open(tester, current(), android: FakeAndroid());
      await tap(tester, find.byTooltip('Settings'));
      await tap(tester, find.descendant(of: find.byType(Panel).last, matching: link(s)));
      expect(policy, findsOneWidget);
      expect(find.text(englishPolicy.first.title), findsOneWidget);
      await tap(tester, find.byTooltip('Back'));
      await tap(tester, phonePeSwitch);
      await tap(tester, find.descendant(of: consent, matching: link(s)));
      expect(policy, findsOneWidget);
      await tap(tester, find.byTooltip('Back'));
      expect(consent, findsOneWidget, reason: 'reading it isn’t an answer');

      await open(tester, TextStore({}), android: FakeAndroid());
      await tap(tester, link(s));
      expect(policy, findsOneWidget);
    });

    for (final language in AppLanguage.values) {
      testWidgets('can be read to the end on a small phone with large text in ${language.name}', (
        tester,
      ) async {
        tester.view
          ..physicalSize = const Size(320, 568)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final handle = tester.ensureSemantics();
        final own = Strings.of(language);
        await tester.pumpWidget(MaterialApp(home: PrivacyScreen(own)));
        final sections = language == AppLanguage.hindi ? hindiPolicy : englishPolicy;
        final labelled = language != AppLanguage.english && language != AppLanguage.hindi;
        expect(find.text(own.inEnglish), labelled ? findsOneWidget : findsNothing);
        await tester.scrollUntilVisible(
          find.text(sections.last.title),
          400,
          maxScrolls: 200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });

      testWidgets('both notices fit a small phone with large text in ${language.name}', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final handle = tester.ensureSemantics();
        final own = Strings.of(language);
        final android = reading();
        final store = TextStore(oldLedger(language: language));
        await open(tester, store, android: android, size: const Size(320, 568));
        expect(revised, findsOneWidget);
        final labelled = language != AppLanguage.english && language != AppLanguage.hindi;
        expect(find.text(own.inEnglish), labelled ? findsOneWidget : findsNothing);
        final keep = find.text(own.keepReading);
        await tester.scrollUntilVisible(
          keep,
          200,
          scrollable: find.descendant(of: revised, matching: find.byType(Scrollable)).first,
        );
        await tester.ensureVisible(keep);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await tester.tap(keep);
        await tester.pumpAndSettle();
        expect(store.json['alerts_agreed'], privacyVersion);

        await tester.pumpWidget(MaterialApp(home: AlertsConsentScreen(own)));
        expect(find.text(own.inEnglish), labelled ? findsOneWidget : findsNothing);
        await tester.scrollUntilVisible(
          find.text(own.agree),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull);
        handle.dispose();
      });
    }

    test('says the same in both languages, section by section', () {
      expect(hindiPolicy, hasLength(englishPolicy.length));
      for (final (i, section) in englishPolicy.indexed) {
        final hindi = hindiPolicy[i];
        expect(hindi.text, hasLength(section.text.length), reason: section.title);
        for (final (j, line) in section.text.indexed) {
          expect(hindi.text[j].startsWith('• '), line.startsWith('• '), reason: line);
          // A number, an address or a button that is in one has to be in the other.
          Set<String> facts(String text) => {
            for (final m in RegExp(
              r'\d+|[a-z]+(?:\.[a-z]+)+(?:/[\w-]+)*|Send once|Sarvam|Render|GitHub',
            ).allMatches(text))
              m[0]!,
          };
          expect(facts(hindi.text[j]), facts(line), reason: line);
        }
      }
    });

    test('covers what it has to', () {
      final all = [for (final s in englishPolicy) ...s.text].join('\n');
      for (final said in [
        'encrypted',
        'never sent',
        'up to 50',
        '24 hours',
        '7 days',
        'Render',
        'Singapore',
        'IP address',
        '45 days by default',
        'no end date until',
        'can’t promise',
        'train',
        'until you answer',
        'haven’t confirmed',
        'Erase everything',
        'no ads',
        'analytics',
        'UPI PIN',
        'SMS',
        'github.com/Priyanshu-Iron/paisapilot/issues',
      ]) {
        expect(all, contains(said));
      }
      expect(all, isNot(contains('@')), reason: 'no private address');
    });

    test('names only permissions the app has, and none that it says it doesn’t', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      for (final never in [
        'SMS',
        'CONTACTS',
        'LOCATION',
        'CAMERA',
        'ACCESSIBILITY',
        'PHONE_STATE',
      ]) {
        expect(manifest, isNot(contains(never)));
      }
    });
  });
}

Finder link(Strings s) => find.widgetWithText(TextButton, s.privacyPolicy);
