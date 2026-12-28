import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/demo/demo.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/savings.dart';
import 'package:paisapilot/ui/app.dart';

import '../domain/ledger_test.dart' show entry;
import '../connected.dart';
import '../sample_week.dart';
import '../shared.dart';

const question = '{"situation":"cafe_visits","obstacle":"habit","priority":"keep_enjoying"}';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  final now = DateTime.parse(canonicalWeek['now'] as String);
  late List<http.Request> requests;
  late Future<http.Response> Function() reply;
  late LedgerController controller;

  final answer = jsonEncode(maps(strategyContract['valid_results']).first['body']);

  /// Opens the app on Save with [data], or on the sample week if there is none.
  Future<void> start(
    WidgetTester tester, {
    LedgerData? data,
    bool connected = true,
    Size size = const Size(392, 904),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    requests = [];
    reply = () async => http.Response(answer, 200);
    final client = MockClient((r) {
      requests.add(r);
      return reply();
    });
    final assistant = connected ? connection(client) : null;
    final demo = Demo.fromJson(canonicalWeek);
    controller = data == null
        ? demo.controller(assistant: assistant)
        : LedgerController(
            store: MemoryLedgerStore(data),
            hints: hints,
            strategies: strategies,
            clock: () => now,
            newId: () => 'typed',
            assistant: assistant,
          );
    await controller.load();
    await tester.pumpWidget(PaisaPilotApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    if (target.hitTestable().evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        200,
        scrollable: find.byType(Scrollable).last,
        maxScrolls: 30,
      );
      await tester.ensureVisible(target.last);
      await tester.pumpAndSettle();
    }
    await tester.tap(target.hitTestable().last);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) => tap(tester, find.text(text));

  Finder onPage(Object text) => find.textContaining(text as Pattern, skipOffstage: false);

  /// Scrolls down until [text] is built, since long lists only build what is near the screen.
  Future<void> expectBelow(WidgetTester tester, String text) async {
    await tester.scrollUntilVisible(
      find.textContaining(text),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.textContaining(text), findsOneWidget);
  }

  final oneCafe = LedgerData(entries: [entry('cafe', paise: 25000)]);

  group('one-offs', () {
    testWidgets('an automatic price exclusion is visible and can be overridden', (tester) async {
      final visits = [
        for (final day in [16, 17, 18, 20])
          entry('v$day', at: '2026-11-${day}T10:00:00+05:30', paise: day == 20 ? 30001 : 10000),
      ];
      await start(tester, data: LedgerData(entries: visits));
      Set<String> costly() => costlyOneOffs(controller.ledger, now: now);
      expect(costly(), {'v20'});
      await tapText(tester, 'Transactions');
      await tap(tester, find.text('Neem Café').first);
      expect(find.textContaining('Automatically left out'), findsOneWidget);
      expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isTrue);
      await tapText(tester, 'One-off purchase');
      expect(controller.ledger['v20']!.entry.userOneOff, isFalse);
      expect(find.textContaining('Automatically left out'), findsNothing);
      expect(costly(), isEmpty);
      expect(controller.ledger.summary(Period.month(now)).netPaise, 60001);
      await tapText(tester, 'Undo');
      expect(costly(), {'v20'});
    });
  });

  group('strategies', () {
    Future<void> choose(WidgetTester tester) async {
      await tapText(tester, 'Ways to spend less');
      await tapText(tester, 'Café visits');
      await tapText(tester, 'It’s a habit');
      await tapText(tester, 'Keep enjoying it');
    }

    testWidgets('nothing is picked in advance, whatever the ledger says', (tester) async {
      await start(tester);
      await controller.setAiEnabled(true);
      await tapText(tester, 'Ways to spend less');
      final chips = tester.widgetList<ChoiceChip>(find.byType(ChoiceChip, skipOffstage: false));
      expect(chips, isNotEmpty);
      expect(chips.where((c) => c.selected), isEmpty);
      expect(find.text('Ask Sarvam 105B', skipOffstage: false), findsNothing);
      expect(find.textContaining('Neem', skipOffstage: false).hitTestable(), findsNothing);
    });

    testWidgets('without a gateway the built-in guide still gives a plan', (tester) async {
      await start(tester, connected: false);
      await choose(tester);
      expect(find.text('Built-in guide', skipOffstage: false), findsOneWidget);
      expect(onPage('Pick fixed days for it'), findsOneWidget);
      expect(find.text('Ask Sarvam 105B', skipOffstage: false), findsNothing);
      await expectBelow(tester, 'isn’t connected in this version');
    });

    testWidgets('while the assistant is off nothing can be sent', (tester) async {
      await start(tester);
      await choose(tester);
      expect(onPage('Pick fixed days for it'), findsOneWidget);
      expect(find.text('Ask Sarvam 105B', skipOffstage: false), findsNothing);
      await expectBelow(tester, 'Turn on the Sarvam assistant in Settings');
      expect(requests, isEmpty);
    });

    testWidgets('the exact message is shown first, and declining sends nothing', (tester) async {
      await start(tester);
      await controller.setAiEnabled(true);
      await choose(tester);
      expect(requests, isEmpty);
      await tapText(tester, 'Ask Sarvam 105B');
      expect(find.text(question), findsOneWidget);
      await tapText(tester, 'Don’t send');
      expect(requests, isEmpty);
    });

    testWidgets('one approval sends exactly that message once', (tester) async {
      await start(tester);
      await controller.setAiEnabled(true);
      final before = jsonEncode(controller.data.toJson());
      await choose(tester);
      await tapText(tester, 'Ask Sarvam 105B');
      await tapText(tester, 'Send once');
      expect(requests.single.url.path, '/v1/strategy');
      expect(requests.single.body, question);
      expect(find.text('Sarvam’s plan', skipOffstage: false), findsOneWidget);
      expect(onPage('Share it'), findsOneWidget);
      expect(jsonEncode(controller.data.toJson()), before, reason: 'an answer changes nothing');
    });

    testWidgets('a failure keeps the guide on screen', (tester) async {
      await start(tester);
      await controller.setAiEnabled(true);
      reply = () async => throw http.ClientException('offline');
      await choose(tester);
      await tapText(tester, 'Ask Sarvam 105B');
      await tapText(tester, 'Send once');
      expect(onPage('You appear to be offline'), findsOneWidget);
      expect(onPage('Pick fixed days for it'), findsOneWidget);
      expect(requests, hasLength(1));
    });

    testWidgets('changing a choice drops an answer that is still on its way', (tester) async {
      await start(tester);
      await controller.setAiEnabled(true);
      final late = Completer<http.Response>();
      reply = () => late.future;
      await choose(tester);
      await tap(tester, find.text('Ask Sarvam 105B'));
      await tester.tap(find.text('Send once'));
      // The spinner never settles, so step past the closing sheet instead.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(requests, hasLength(1));
      await tester.scrollUntilVisible(
        find.text('Food delivery'),
        -200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Food delivery'));
      late.complete(http.Response(answer, 200));
      await tester.pumpAndSettle();
      expect(find.text('Sarvam’s plan', skipOffstage: false), findsNothing);
    });

    testWidgets('turning the assistant off and on while previewing blocks the send', (
      tester,
    ) async {
      await start(tester);
      await controller.setAiEnabled(true);
      await choose(tester);
      await tapText(tester, 'Ask Sarvam 105B');
      await controller.setAiEnabled(false);
      await controller.setAiEnabled(true);
      await tester.pumpAndSettle();
      await tapText(tester, 'Send once');
      expect(requests, isEmpty);
    });
  });

  for (final (name, size, scale) in [
    ('a small phone at double text size', const Size(320, 640), 2.0),
    ('a tablet', const Size(900, 1200), 1.0),
  ]) {
    testWidgets('the new screens fit $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester, data: oneCafe, size: size);
      await controller.setAiEnabled(true);
      await tapText(tester, 'Ways to spend less');
      await tapText(tester, 'Café visits');
      await tapText(tester, 'It’s a habit');
      await tapText(tester, 'Keep enjoying it');
      await tapText(tester, 'Ask Sarvam 105B');
      await tapText(tester, 'Send once');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the strategy screen meets tap target, label and contrast guidelines', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await start(tester, data: oneCafe);
    await tapText(tester, 'Ways to spend less');
    await tapText(tester, 'Café visits');
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });
}
