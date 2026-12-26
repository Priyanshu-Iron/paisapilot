import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/assistant/gateway.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/ui/device_app.dart';
import 'package:paisapilot/ui/strings.dart';

import '../connected.dart';
import '../shared.dart';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  const english = Strings.english;
  late LedgerController controller;
  late FakeCodeStore saved;
  late List<http.Request> sent;
  late Future<http.Response> Function() reply;

  setUp(() {
    sent = [];
    saved = FakeCodeStore();
    reply = () async => http.Response('{"assistant":"ready"}', 200);
  });

  /// Opens Settings in the phone app, as it is on Android and iOS alike.
  Future<void> open(
    WidgetTester tester, {
    bool gateway = true,
    AppLanguage language = AppLanguage.english,
    bool on = false,
    Size size = const Size(392, 1400),
    double text = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    controller = LedgerController(
      store: MemoryLedgerStore(
        LedgerData(setup: SetupStage.done, language: language, aiEnabled: on),
      ),
      hints: hints,
      strategies: strategies,
      clock: () => DateTime.parse('2026-12-26T12:00:00+05:30'),
      newId: () => 'typed',
      assistant: gateway
          ? connection(
              MockClient((request) {
                sent.add(request);
                return reply();
              }),
              store: saved,
            )
          : null,
    );
    await tester.pumpWidget(DeviceApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(Strings.of(language).settings));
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

  Future<void> type(WidgetTester tester, String code) async {
    await tap(tester, english.connect);
    await tester.enterText(find.byType(TextField), code);
    await tap(tester, english.checkAndConnect);
  }

  Finder toggle() => find.widgetWithText(SwitchListTile, english.assistant);

  testWidgets('a build without a gateway says it is offline and offers nothing', (tester) async {
    await open(tester, gateway: false);
    expect(find.text(english.assistantOff), findsOneWidget);
    expect(find.text(english.connect), findsNothing);
    expect(toggle(), findsNothing);
  });

  testWidgets('starts not set up, and sends nothing', (tester) async {
    await open(tester);
    expect(find.text(english.assistantNotSetUp('gateway.example')), findsOneWidget);
    expect(toggle(), findsNothing);
    expect(sent, isEmpty);
  });

  testWidgets('a person connects, switches it on, checks it and disconnects', (tester) async {
    await open(tester);
    await tap(tester, english.connect);
    expect(find.text(english.codeDetail('gateway.example')), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect((field.obscureText, field.autocorrect, field.enableSuggestions), (true, false, false));
    expect(sent, isEmpty);

    await tester.enterText(find.byType(TextField), accessCode);
    await tap(tester, english.checkAndConnect);
    expect(sent.single.url.path, '/v1/status');
    expect(saved.code, accessCode);
    expect(find.text(english.assistantSwitchedOff), findsOneWidget);
    expect(tester.widget<SwitchListTile>(toggle()).value, isFalse, reason: 'off by default');
    expect(find.text(english.checkConnection), findsNothing, reason: 'nothing is sent while off');

    await tester.tap(toggle());
    await tester.pumpAndSettle();
    expect(controller.data.aiEnabled, isTrue);
    expect(find.text(english.assistantWorking), findsOneWidget);
    expect(sent, hasLength(1));

    reply = () async => http.Response('{"error":"quota_unavailable"}', 503);
    await tap(tester, english.checkConnection);
    expect(find.text(english.assistantTrouble(AiProblem.paused)), findsOneWidget);
    expect(sent, hasLength(2));

    await tap(tester, english.disconnect);
    await tap(tester, english.disconnect);
    expect(find.text(english.assistantNotSetUp('gateway.example')), findsOneWidget);
    expect((saved.code, controller.data.aiEnabled), (null, false));
    expect(sent, hasLength(2), reason: 'disconnecting needs no network');
  });

  testWidgets('keeping the connection changes nothing', (tester) async {
    saved.code = accessCode;
    await open(tester, on: true);
    await tap(tester, english.disconnect);
    await tap(tester, english.keepConnected);
    expect((saved.code, controller.data.aiEnabled), (accessCode, true));
  });

  testWidgets('after a restart it doesn’t claim to be connected before checking', (tester) async {
    saved.code = accessCode;
    await open(tester, on: true);
    expect(find.text(english.assistantUnchecked), findsOneWidget);
    expect(find.text(english.assistantWorking), findsNothing);
    expect(sent, isEmpty);
  });

  testWidgets('a mistyped or refused code can be corrected in place', (tester) async {
    await open(tester);
    await type(tester, 'my upi pin');
    expect(find.text(english.assistantProblem(AiProblem.codeShape)), findsOneWidget);
    expect(sent, isEmpty);
    reply = () async => http.Response('{"error":"unauthorised"}', 401);
    await tester.enterText(find.byType(TextField), accessCode);
    await tap(tester, english.checkAndConnect);
    expect(find.text(english.assistantProblem(AiProblem.codeRefused)), findsOneWidget);
    expect((saved.code, controller.hasAssistant), (null, false));
  });

  testWidgets('leaving while it checks cancels the connection', (tester) async {
    final answer = Completer<http.Response>();
    reply = () => answer.future;
    await open(tester);
    await tap(tester, english.connect);
    await tester.enterText(find.byType(TextField), accessCode);
    await tester.tap(find.text(english.checkAndConnect));
    await tester.pump();
    expect(find.text(english.checkingGateway), findsOneWidget);
    await tester.tap(find.text(english.cancel));
    await tester.pump(const Duration(seconds: 1));
    answer.complete(http.Response('{"assistant":"ready"}', 200));
    await tester.pumpAndSettle();
    expect((saved.code, controller.hasAssistant), (null, false));
  });

  testWidgets('a code that can’t be read or removed can be removed again', (tester) async {
    saved
      ..code = accessCode
      ..failRead = true;
    await open(tester);
    expect(find.text(english.assistantTrouble(AiProblem.codeUnreadable)), findsOneWidget);
    saved.failDelete = true;
    await tap(tester, english.disconnect);
    await tap(tester, english.disconnect);
    expect(find.text(english.assistantTrouble(AiProblem.codeStuck)), findsOneWidget);
    saved.failDelete = false;
    await tap(tester, english.disconnect);
    await tap(tester, english.disconnect);
    expect(saved.code, isNull);
    expect(find.text(english.assistantNotSetUp('gateway.example')), findsOneWidget);
  });

  for (final language in AppLanguage.values) {
    testWidgets('fits a small phone with large text in ${language.name}', (tester) async {
      final semantics = tester.ensureSemantics();
      saved.code = accessCode;
      await open(tester, on: true, language: language, size: const Size(320, 640), text: 2);
      final s = Strings.of(language);
      expect(controller.hasAssistant, isTrue);
      await tap(tester, s.disconnect);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await tap(tester, s.disconnect);
      await tap(tester, s.connect);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }

  test('every problem is written in Hindi too', () {
    final hindi = {for (final p in AiProblem.values) Strings.hindi.assistantProblem(p)};
    expect(hindi, hasLength(AiProblem.values.length));
    expect(hindi.every((text) => text.contains(RegExp('[ऀ-ॿ]'))), isTrue);
  });
}
