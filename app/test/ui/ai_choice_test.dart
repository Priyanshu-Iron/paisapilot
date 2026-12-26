import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/assistant/gateway.dart' show AiProblem;
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/ai_route.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/ui/device_app.dart';
import 'package:paisapilot/ui/strings.dart';

import '../ai_doubles.dart';
import '../connected.dart';
import '../shared.dart';

/// Free trial, own key or offline, as a person meets them in setup, Settings and Save.
void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  const s = Strings.english;
  const choices = '{"situation":"cafe_visits","obstacle":"habit","priority":"keep_enjoying"}';
  late FakeInternet internet;
  late FakeCodeStore pass;
  late FakeCodeStore key;
  late LedgerController controller;

  setUp(() {
    internet = FakeInternet();
    pass = FakeCodeStore();
    key = FakeCodeStore();
  });

  Future<void> open(
    WidgetTester tester, {
    LedgerData data = const LedgerData(setup: SetupStage.done),
    bool trial = true,
    bool ownKey = true,
    Size size = const Size(392, 1800),
    double text = 1,
    LedgerStore? store,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    controller = LedgerController(
      store: store ?? MemoryLedgerStore(data),
      hints: hints,
      strategies: strategies,
      clock: () => DateTime.parse('2026-12-26T12:00:00+05:30'),
      newId: () => 'typed',
      assistant: trial ? internet.gateway(pass) : null,
      ownKey: ownKey ? internet.ownKey(key) : null,
    );
    await tester.pumpWidget(DeviceApp(key: UniqueKey(), controller: controller));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    if (find.text(text).evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        find.text(text),
        120,
        scrollable: find.byType(Scrollable).first,
      );
    }
    final target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> openSettings(WidgetTester tester, [Strings s = s]) async {
    await tester.tap(find.byTooltip(s.settings));
    await tester.pumpAndSettle();
  }

  Future<void> openPlans(WidgetTester tester) async {
    await tap(tester, s.save);
    await tap(tester, 'Ways to spend less');
    for (final pick in ['Café visits', 'It’s a habit', 'Keep enjoying it']) {
      await tap(tester, pick);
    }
  }

  Future<void> toAiPage(WidgetTester tester) async {
    await tap(tester, s.getStarted);
    await tap(tester, s.useManual);
  }

  group('first setup', () {
    testWidgets('offers all three, picks offline and sends nothing by itself', (tester) async {
      await open(tester, data: const LedgerData());
      expect(find.text('1 of 4'), findsOneWidget);
      await toAiPage(tester);
      expect(find.text('3 of 4'), findsOneWidget);
      expect(find.text(s.aiTitle), findsOneWidget);
      for (final way in [s.trialTitle, s.keyTitle, s.offlineMode]) {
        expect(find.text(way), findsOneWidget);
      }
      final group = tester.widget<RadioGroup<AiRoute?>>(find.byType(RadioGroup<AiRoute?>));
      expect(group.groupValue, isNull, reason: 'offline until the person picks something else');
      await tap(tester, s.aiContinue);
      expect(find.text('4 of 4'), findsOneWidget);
      await tap(tester, s.skipGoal);
      expect(controller.activeRoute, isNull);
      expect(internet.sent, isEmpty);
    });

    testWidgets('starts a trial only after saying what is sent', (tester) async {
      await open(tester, data: const LedgerData());
      await toAiPage(tester);
      await tap(tester, s.trialTitle);
      expect(find.text(s.trialAsks('gateway.example')), findsOneWidget);
      expect(internet.sent, isEmpty);
      await tap(tester, s.trialGet);
      expect(internet.sent.single.url.path, '/v1/trial');
      expect(find.text(s.trialLeft(10)), findsOneWidget);
      expect(controller.activeRoute, AiRoute.gateway);
      await tap(tester, s.aiContinue);
      await tap(tester, s.skipGoal);
      expect(internet.sent, hasLength(1));
    });

    testWidgets('takes a person’s own key from day one, without trying it', (tester) async {
      await open(tester, data: const LedgerData());
      await toAiPage(tester);
      await tap(tester, s.keyTitle);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect((field.obscureText, field.autocorrect, field.enableSuggestions), (true, false, false));
      expect(field.enableIMEPersonalizedLearning, isFalse);
      expect(find.text(s.keyUntested), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'short');
      await tap(tester, s.keySave);
      expect(find.text(AiProblem.keyShape.text), findsOneWidget);
      await tester.enterText(find.byType(TextField), fakeKey);
      await tap(tester, s.keySave);
      expect((key.code, controller.activeRoute), (fakeKey, AiRoute.ownKey));
      expect(find.text(s.keySaved), findsOneWidget);
      expect(find.textContaining(fakeKey), findsNothing);
      expect(internet.sent, isEmpty);
    });

    testWidgets('going back and forth keeps the choice', (tester) async {
      await open(tester, data: const LedgerData());
      await toAiPage(tester);
      await tap(tester, s.keyTitle);
      await tap(tester, s.cancel);
      expect(controller.activeRoute, isNull, reason: 'cancelling picks nothing');
      await tap(tester, s.aiContinue);
      await tester.tap(find.byTooltip(s.back));
      await tester.pumpAndSettle();
      expect(find.text(s.aiTitle), findsOneWidget);
      await tester.tap(find.byTooltip(s.back));
      await tester.pumpAndSettle();
      expect(find.text(s.captureTitle), findsOneWidget);
    });

    testWidgets('a build with only one way shows only that', (tester) async {
      await open(tester, data: const LedgerData(), trial: false);
      await toAiPage(tester);
      expect(find.text(s.trialTitle), findsNothing);
      expect(find.text(s.keyTitle), findsOneWidget);
      await open(tester, data: const LedgerData(), ownKey: false);
      await toAiPage(tester);
      expect(find.text(s.trialTitle), findsOneWidget);
      expect(find.text(s.keyTitle), findsNothing);
    });

    testWidgets('a build with neither has no such page', (tester) async {
      await open(tester, data: const LedgerData(), trial: false, ownKey: false);
      expect(find.text('1 of 3'), findsOneWidget);
      await toAiPage(tester);
      expect(find.text(s.setGoal), findsOneWidget);
    });

    testWidgets('says so when no trials are left, and the other ways still work', (tester) async {
      internet.trialsLeft = 0;
      await open(tester, data: const LedgerData());
      await toAiPage(tester);
      await tap(tester, s.trialTitle);
      await tap(tester, s.trialGet);
      expect(find.text(AiProblem.trialClosed.text), findsOneWidget);
      await tap(tester, s.cancel);
      expect(controller.activeRoute, isNull);
      await tap(tester, s.keyTitle);
      expect(find.byType(TextField), findsOneWidget);
    });
  });

  testWidgets('Settings switches between all three without sending', (tester) async {
    pass.code = trialToken;
    key.code = fakeKey;
    await open(tester);
    await openSettings(tester);
    await tap(tester, s.trialTitle);
    expect(controller.activeRoute, AiRoute.gateway);
    expect(find.text(s.trialUnchecked), findsOneWidget);
    await tap(tester, s.keyTitle);
    expect(controller.activeRoute, AiRoute.ownKey);
    await tap(tester, s.offlineMode);
    expect(controller.activeRoute, isNull);
    expect(internet.sent, isEmpty);

    await tap(tester, s.trialTitle);
    internet.left = 3;
    await tap(tester, s.trialCheck);
    expect(find.text(s.trialLeft(3)), findsOneWidget);
    expect(internet.sent.single.url.path, '/v1/status');
  });

  group('closing the sheet', () {
    testWidgets('while the key is being stored keeps nothing', (tester) async {
      final slow = key = SlowCodeStore();
      await open(tester);
      await openSettings(tester);
      await tap(tester, s.keyTitle);
      await tester.enterText(find.byType(TextField), fakeKey);
      await tap(tester, s.keySave);
      expect(slow.waiting, isTrue);
      await tap(tester, s.cancel);
      slow.finish();
      await tester.pumpAndSettle();
      expect((key.code, controller.ownKey!.hasKey, controller.activeRoute), (null, false, null));
      expect(controller.data.aiEnabled, isFalse);
      expect(find.text(s.keyDetail), findsOneWidget);
    });

    testWidgets('while the pass is being stored keeps nothing', (tester) async {
      final slow = pass = SlowCodeStore();
      await open(tester);
      await openSettings(tester);
      await tap(tester, s.trialTitle);
      await tap(tester, s.trialGet);
      expect(slow.waiting, isTrue);
      await tap(tester, s.cancel);
      slow.finish();
      await tester.pumpAndSettle();
      expect((pass.code, controller.assistant!.hasCode), (null, false));
      expect(controller.data.aiEnabled, isFalse);
    });

    testWidgets('has already happened before the switch is saved', (tester) async {
      final ledger = _FussyLedger();
      await open(tester, store: ledger);
      await openSettings(tester);
      await tap(tester, s.trialTitle);
      ledger.hold = Completer<void>();
      await tap(tester, s.trialGet);
      expect(find.text(s.cancel), findsNothing);
      expect((pass.code, controller.activeRoute), (trialToken, null));
      ledger.hold!.complete();
      await tester.pumpAndSettle();
      expect(controller.activeRoute, AiRoute.gateway);
      expect(internet.sent, hasLength(1));
    });
  });

  testWidgets('a full phone never claims a stored key or pass was not kept', (tester) async {
    final ledger = _FussyLedger()..full = true;
    await open(tester, store: ledger);
    await openSettings(tester);
    await tap(tester, s.keyTitle);
    await tester.enterText(find.byType(TextField), fakeKey);
    await tap(tester, s.keySave);
    expect(find.text(s.savedNotSwitched), findsOneWidget);
    expect(find.text(s.keySaved), findsOneWidget);
    expect(find.text(s.keyErase), findsOneWidget);
    expect((key.code, controller.activeRoute), (fakeKey, null));

    await tap(tester, s.trialTitle);
    await tap(tester, s.trialGet);
    expect(find.text(s.savedNotSwitched), findsOneWidget);
    expect((pass.code, controller.activeRoute), (trialToken, null));
    ledger.full = false;
    await tap(tester, s.trialTitle);
    expect(controller.activeRoute, AiRoute.gateway);
    expect(internet.sent, hasLength(1), reason: 'the same pass is used, not a second one');
  });

  for (final (name, stored) in [('trial', trialToken), ('access code', accessCode)]) {
    testWidgets('$name the gateway no longer knows can be removed for a new trial', (tester) async {
      pass.code = stored;
      internet.instead = (_) async => http.Response('{"error":"unauthorised"}', 401);
      await open(tester, data: const LedgerData(aiEnabled: true, setup: SetupStage.done));
      await openSettings(tester);
      expect(find.text(s.disconnect), findsNothing);
      await tap(tester, s.trialCheck);
      await tap(tester, s.disconnect);
      expect((pass.code, controller.activeRoute), (null, null));
      expect(find.text(s.trialDetail('gateway.example')), findsOneWidget);
      await tap(tester, s.trialTitle);
      await tap(tester, s.trialGet);
      expect((pass.code, controller.activeRoute), (trialToken, AiRoute.gateway));
    });
  }

  testWidgets('a used-up trial can’t be swapped for another one', (tester) async {
    pass.code = trialToken;
    internet.left = 0;
    await open(tester, data: const LedgerData(aiEnabled: true, setup: SetupStage.done));
    await controller.assistant!.check();
    await openSettings(tester);
    expect(find.text(s.trialOver), findsOneWidget);
    expect(find.text(s.disconnect), findsNothing);
  });

  testWidgets('erasing the key asks first, then goes offline', (tester) async {
    key.code = fakeKey;
    await open(tester, data: const LedgerData(aiEnabled: true, aiRoute: AiRoute.ownKey));
    await openSettings(tester);
    await tap(tester, s.keyErase);
    await tap(tester, s.keyKeep);
    expect(key.code, fakeKey);
    await tap(tester, s.keyErase);
    await tap(tester, s.keyErase);
    expect((key.code, controller.activeRoute), (null, null));
    expect(find.text(s.keyDetail), findsOneWidget);
    expect(internet.sent, isEmpty);
  });

  testWidgets('with a key, the sheet shows where it goes and everything sent', (tester) async {
    key.code = fakeKey;
    await open(
      tester,
      data: const LedgerData(aiEnabled: true, aiRoute: AiRoute.ownKey, setup: SetupStage.done),
    );
    await openPlans(tester);
    await tap(tester, 'Ask Sarvam 105B');
    expect(find.text(choices), findsOneWidget);
    expect(find.textContaining('straight from this phone, not through PaisaPilot'), findsOneWidget);
    expect(find.textContaining('Sarvam charges your account'), findsOneWidget);
    await tap(tester, 'Fixed instructions sent with it');
    expect(find.text(prompts.instructions('/v1/strategy', choices)), findsOneWidget);
    expect(find.textContaining(fakeKey), findsNothing);
    await tap(tester, 'Don’t send');
    expect(internet.sent, isEmpty);
    await tap(tester, 'Ask Sarvam 105B');
    await tap(tester, 'Send once');
    expect(find.text('Sarvam’s plan'), findsOneWidget);
    expect(internet.sent.single.url.toString(), direct);
  });

  testWidgets('after the last free request it offers a key or offline, and sends nothing', (
    tester,
  ) async {
    await open(tester);
    await controller.startTrial();
    internet.left = 1;
    await controller.assistant!.check();
    internet.sent.clear();
    await openPlans(tester);
    await tap(tester, 'Ask Sarvam 105B');
    expect(find.textContaining('uses one of your free requests'), findsOneWidget);
    expect(find.textContaining('You have 1 left.'), findsOneWidget);
    final status = Completer<http.Response>();
    final old = internet.counted('{"assistant":"ready"}');
    internet.instead = (request) => request.method == 'GET'
        ? status.future
        : Future.value(http.Response(planJson, 200, headers: {'x-trial-left': '0'}));
    final checking = controller.assistant!.check();
    await tap(tester, 'Send once');
    expect(find.text('Sarvam’s plan'), findsOneWidget, reason: 'the last answer is still shown');
    expect(find.text(s.trialOver), findsOneWidget);
    expect(find.text('Ask again'), findsNothing);
    status.complete(old);
    await checking;
    await tester.pumpAndSettle();
    expect(find.text(s.trialOver), findsOneWidget);
    expect(find.text('Ask again'), findsNothing);
    expect(internet.sent.map((r) => r.method), ['GET', 'POST']);

    await tap(tester, s.keyTitle);
    await tester.enterText(find.byType(TextField), fakeKey);
    await tap(tester, s.keySave);
    expect(controller.activeRoute, AiRoute.ownKey);
    expect(find.text(s.trialOver), findsNothing);
    expect(internet.sent.map((r) => r.method), ['GET', 'POST']);
    await controller.useRoute(AiRoute.gateway);
    await tester.pumpAndSettle();
    await tap(tester, s.offlineMode);
    expect(controller.activeRoute, isNull);
    expect(find.textContaining('choose how in Settings'), findsOneWidget);
  });

  testWidgets('a used-up trial says the same on an uncategorised purchase', (tester) async {
    pass.code = trialToken;
    internet.left = 0;
    await open(tester, data: const LedgerData(aiEnabled: true, setup: SetupStage.done));
    await controller.addExpense(
      merchant: 'Sri Print Point',
      amountPaise: 12000,
      at: DateTime.parse('2026-12-26T10:00:00+05:30'),
    );
    await controller.assistant!.check();
    await tester.pumpAndSettle();
    await tap(tester, s.transactions);
    await tap(tester, 'Sri Print Point');
    expect(find.text(s.trialOver), findsOneWidget);
    expect(find.text('Ask Sarvam'), findsNothing);
    expect(find.text('Save category'), findsOneWidget, reason: 'the ledger works as before');
  });

  testWidgets('a problem with a key is shown where it can be fixed', (tester) async {
    key.code = fakeKey;
    internet.instead = (_) async => http.Response('{}', 403);
    await open(tester, data: const LedgerData(aiEnabled: true, aiRoute: AiRoute.ownKey));
    final question = strategies.question(
      situation: 'cafe_visits',
      obstacle: 'habit',
      priority: 'keep_enjoying',
    )!;
    await controller.sendStrategy(controller.previewStrategy(question)!);
    await openSettings(tester);
    expect(find.text(s.assistantTrouble(AiProblem.keyRefused)), findsOneWidget);
    expect(find.text(s.keyErase), findsOneWidget);
  });

  for (final language in AppLanguage.values) {
    testWidgets('fits a small phone with large text in ${language.name}', (tester) async {
      final semantics = tester.ensureSemantics();
      final s = Strings.of(language);
      pass.code = trialToken;
      key.code = fakeKey;
      await open(
        tester,
        data: LedgerData(aiEnabled: true, setup: SetupStage.done, language: language),
        size: const Size(320, 640),
        text: 2,
      );
      await openSettings(tester, s);
      for (final way in [s.keyTitle, s.offlineMode, s.trialTitle]) {
        await tap(tester, way);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }
      await controller.eraseOwnKey();
      await tester.pumpAndSettle();
      await tap(tester, s.keyTitle);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      expect(find.text(s.keyCaution), findsOneWidget);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }
}

/// A ledger that can be full or slow to save.
class _FussyLedger extends MemoryLedgerStore {
  _FussyLedger() : super(const LedgerData(setup: SetupStage.done));
  var full = false;
  Completer<void>? hold;

  @override
  Future<void> save(LedgerData data) async {
    if (full) throw Exception('full');
    await hold?.future;
    await super.save(data);
  }
}
