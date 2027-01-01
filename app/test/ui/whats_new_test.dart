import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/app_openings.dart';
import 'package:paisapilot/capture/device_capture.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/discovery/upi_discovery.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/privacy_policy.dart' show privacyVersion;
import 'package:paisapilot/ui/device_app.dart';
import 'package:paisapilot/ui/strings.dart';
import 'package:paisapilot/ui/whats_new.dart';

import '../fake_android.dart';
import '../fake_upi_apps.dart';
import '../shared.dart';

/// Keeps text, as the phone does, so a restart reads what was really saved.
class TextStore implements LedgerStore {
  TextStore(Map<String, dynamic> json) : saved = jsonEncode(json);
  String saved;
  bool full = false;

  Map<String, dynamic> get json => jsonDecode(saved) as Map<String, dynamic>;

  @override
  Future<LedgerData> load() async => LedgerData.fromJson(json);
  @override
  Future<void> save(LedgerData data) async {
    if (full) throw Exception('disk full');
    saved = jsonEncode(data.toJson());
  }

  @override
  Future<void> erase() async => saved = '{}';
}

/// What a new version says about itself, once.
void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  const s = Strings.english;
  final news = find.byType(WhatsNewScreen);
  final now = DateTime.parse('2026-12-29T18:00:00+05:30');

  /// What v0.5.1 leaves behind.
  Map<String, dynamic> oldLedger({AppLanguage language = AppLanguage.english}) => LedgerData(
    entries: [
      Entry(
        id: 'a',
        source: EntrySource.manual,
        at: now.subtract(const Duration(hours: 1)),
        merchant: 'Neem Cafe',
        amountPaise: 12000,
        kind: EntryKind.expense,
        status: EntryStatus.settled,
      ),
    ],
    setup: SetupStage.done,
    language: language,
    // The notice about privacy comes first, and has its own tests.
    privacySeen: privacyVersion,
  ).toJson()..remove('news_seen');

  late LedgerController controller;

  /// A cold start on [store].
  Future<void> open(
    WidgetTester tester,
    TextStore store, {
    int build = currentBuild,
    bool android = true,
    Map<String, Object?>? tapped,
    Size size = const Size(392, 850),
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
    if (android) {
      FakeUpiApps(const [phonePeApp]);
      FakeAndroid();
    }
    final discovery = UpiDiscovery(supported: android);
    addTearDown(discovery.dispose);
    controller = LedgerController(
      store: store,
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'typed',
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      DeviceApp(
        controller: controller,
        capture: android ? DeviceCapture(controller) : null,
        discovery: discovery,
        openings: android ? AppOpenings() : null,
        newsBuild: build,
      ),
    );
    await tester.pumpAndSettle();
  }

  test('is about the version that is being built', () {
    final version = RegExp(
      r'^version: (.+)$',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())![1];
    expect('$currentVersion+$currentBuild', version);
  });

  testWidgets('shows after an update from v0.5.1 until Got it, and never again', (tester) async {
    final store = TextStore(oldLedger());
    await open(tester, store);
    expect(news, findsOneWidget);
    expect(find.text(s.newIn(currentVersion)), findsOneWidget);

    // Closing the app isn't reading it.
    await open(tester, store);
    expect(news, findsOneWidget);
    expect(store.json, isNot(contains('news_seen')));

    await tester.tap(find.text(s.gotIt));
    await tester.pumpAndSettle();
    expect(news, findsNothing);
    expect(find.text('₹120'), findsWidgets, reason: 'the ledger is as it was');
    expect(store.json['news_seen'], currentBuild);

    await open(tester, store);
    expect(news, findsNothing);
    expect(controller.data.entries.single.merchant, 'Neem Cafe');
  });

  testWidgets('the next version has its own, and going back to an old one has none', (
    tester,
  ) async {
    final store = TextStore({...oldLedger(), 'news_seen': currentBuild});
    await open(tester, store, build: currentBuild + 1);
    expect(news, findsOneWidget);
    await tester.tap(find.text(s.gotIt));
    await tester.pumpAndSettle();
    await open(tester, store, build: currentBuild + 1);
    expect(news, findsNothing);
    await open(tester, store);
    expect(news, findsNothing);
  });

  // The page is a list that builds only what is near the screen, so these use a tall one.
  const tall = Size(392, 2600);

  testWidgets('says only what is new since the version that was read', (tester) async {
    await open(tester, TextStore({...oldLedger(), 'news_seen': 16}), size: tall);
    expect(find.text(s.newShops), findsOneWidget, reason: 'an earlier total can change');
    expect(find.text(s.newRefunds), findsOneWidget, reason: 'an earlier total can change');
    expect(find.text(s.newMissing), findsOneWidget);
    expect(find.text(s.newPlace), findsNothing);
    expect(find.text(s.newFood), findsNothing);

    await open(tester, TextStore({...oldLedger(), 'news_seen': 15}), size: tall);
    expect(find.text(s.newShops), findsOneWidget);
    expect(find.text(s.newPlace), findsOneWidget);
    expect(find.text(s.newFood), findsOneWidget, reason: 'an earlier total can change');
    expect(find.text(s.newPrivacy), findsNothing);

    await open(tester, TextStore({...oldLedger(), 'news_seen': 14}), size: tall);
    expect(find.text(s.newPrivacy), findsOneWidget);
    expect(find.text(s.newOpening), findsNothing);

    await open(tester, TextStore({...oldLedger(), 'news_seen': 13}), size: tall);
    expect(find.text(s.newOpening), findsOneWidget);
    expect(find.text(s.newAdverts), findsNothing);
    expect(find.text(s.newDiscard), findsNothing);

    // v0.5.1 had no such page, so v0.5.2 is new too.
    await open(tester, TextStore(oldLedger()), size: tall);
    for (final text in [
      s.newShops,
      s.newRefunds,
      s.newMissing,
      s.newPlace,
      s.newFood,
      s.newPrivacy,
      s.newOpening,
      s.newAdverts,
      s.newDiscard,
    ]) {
      expect(find.text(text), findsOneWidget);
    }
  });

  testWidgets('a new install goes through setup and never sees it', (tester) async {
    final store = TextStore({});
    await open(tester, store, android: false);
    expect(news, findsNothing);
    for (final next in [s.getStarted, s.useManual, s.skipGoal]) {
      await tester.ensureVisible(find.text(next));
      await tester.tap(find.text(next));
      await tester.pumpAndSettle();
      expect(news, findsNothing);
    }
    expect(store.json['setup'], 'done');
    await open(tester, store, android: false);
    expect(news, findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('erasing everything doesn’t bring it back', (tester) async {
    final store = TextStore(oldLedger());
    await open(tester, store, android: false);
    await controller.eraseAll();
    await tester.pumpAndSettle();
    expect(news, findsNothing);
    expect(find.text(s.getStarted), findsOneWidget);
    await controller.finishSetup(newsSeen: currentBuild);
    await open(tester, store, android: false);
    expect(news, findsNothing);
  });

  testWidgets('a tap on a widget or a question goes where it leads', (tester) async {
    final store = TextStore(oldLedger());
    await open(tester, store, tapped: {'to': 'save'});
    expect(news, findsNothing);
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 3);
    await open(tester, store);
    expect(news, findsOneWidget, reason: 'it still hasn’t been read');
  });

  testWidgets('a full phone doesn’t keep anyone out', (tester) async {
    final store = TextStore(oldLedger());
    await open(tester, store);
    store.full = true;
    await tester.tap(find.text(s.gotIt));
    await tester.pumpAndSettle();
    expect(news, findsNothing);
    expect(find.text('₹120'), findsWidgets);
  });

  testWidgets('Android’s back button leaves the app, and leaves it unread', (tester) async {
    final store = TextStore(oldLedger());
    await open(tester, store);
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (
      call,
    ) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(calls, contains('SystemNavigator.pop'));
    expect(store.json, isNot(contains('news_seen')));
  });

  testWidgets('an iPhone, which has no alerts, isn’t told about them', (tester) async {
    await open(tester, TextStore(oldLedger()), android: false, size: tall);
    expect(news, findsOneWidget);
    expect(find.text(s.newDiscard), findsNothing);
    expect(find.text(s.newOpening), findsOneWidget);
  });

  for (final language in AppLanguage.values) {
    testWidgets('fits a small phone with large text in ${language.name}', (tester) async {
      final handle = tester.ensureSemantics();
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final store = TextStore(oldLedger(language: language));
      await open(tester, store, size: const Size(320, 568));
      final words = Strings.of(language);
      expect(news, findsOneWidget);
      final done = find.text(words.gotIt);
      await tester.scrollUntilVisible(
        done,
        100,
        scrollable: find.descendant(of: news, matching: find.byType(Scrollable)).first,
        // Nine points at twice the text size are a long way down.
        maxScrolls: 200,
      );
      await tester.ensureVisible(done);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await tester.tap(done);
      await tester.pumpAndSettle();
      expect(news, findsNothing);
      expect(store.json['news_seen'], currentBuild);
      handle.dispose();
    });
  }
}
