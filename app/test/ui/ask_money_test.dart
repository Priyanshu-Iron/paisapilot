import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/goal.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/ui/app.dart';
import 'package:paisapilot/ui/strings.dart';

import '../ai_doubles.dart';
import '../connected.dart';
import '../domain/coach_test.dart' show goalWith, month;
import '../domain/insights_test.dart' show now, paid, rules;
import '../shared.dart';

/// From the app's first screen, as a person would.
void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  late List<http.Request> requests;
  late Future<http.Response> Function() answer;
  late LedgerController controller;
  late MemoryLedgerStore store;

  http.Response json(Object body, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status);
  const good = {
    'focus': 'food',
    'finding': 'rising',
    'evidence': ['food', 'fixed'],
    'steps': ['set_cap', 'share_cost'],
  };

  LedgerController open({bool connected = true}) => LedgerController(
    store: store,
    hints: hints,
    strategies: strategies,
    clock: () => now,
    newId: () => 'typed',
    assistant: connection(
      MockClient((request) {
        requests.add(request);
        return answer();
      }),
    ),
  );

  Future<void> tap(WidgetTester tester, Object target) async {
    final found = target is Finder ? target : find.text(target as String);
    if (found.evaluate().isEmpty) {
      await tester.drag(find.byType(ListView).first, const Offset(0, 9000));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(found, 200, scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(found);
    await tester.pumpAndSettle();
    await tester.tap(found);
    await tester.pumpAndSettle();
  }

  Future<void> start(
    WidgetTester tester, {
    List<Entry>? entries,
    SavingsGoal? goal,
    bool connected = true,
    Size size = const Size(392, 2600),
    double text = 1,
    AppLanguage language = AppLanguage.english,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.reset);
    requests = [];
    answer = () async => json(good);
    store = MemoryLedgerStore(
      LedgerData(
        entries: entries ?? month(),
        rules: {...rules, 'fern kitchen': Category.food},
        goal: goal,
        aiEnabled: connected,
        language: language,
      ),
    );
    controller = open();
    await controller.load();
    await tester.pumpWidget(PaisaPilotApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.insights_outlined));
    await tester.pumpAndSettle();
    await tap(tester, Strings.of(language).askMoney);
  }

  Future<void> send(WidgetTester tester) async {
    await tap(tester, 'Ask Sarvam 105B');
    await tester.ensureVisible(find.text('Send once'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send once'));
    await tester.pumpAndSettle();
  }

  testWidgets('answers on the phone first, with exact amounts and nothing sent', (tester) async {
    await start(tester, connected: false);
    expect(find.text('Worked out on this device'), findsOneWidget);
    expect(find.text('Start with Food'), findsOneWidget);
    expect(
      find.text('₹600 of ₹600 went to Neem Cafe, on 3 or more days in the last 30.'),
      findsOneWidget,
    );
    expect(find.textContaining('An estimate'), findsNothing, reason: 'nothing repeats weekly');
    expect(find.text('Ask Sarvam 105B'), findsNothing);
    expect(find.textContaining('Turn on the Sarvam assistant'), findsOneWidget);

    await tap(tester, 'What went up?');
    expect(
      find.text('₹600, which is ₹500 more than in the same days of November 2026.'),
      findsOneWidget,
    );
    await tap(tester, 'How is my total worked out?');
    expect(find.text('₹1,000 in purchases, less ₹0 that came back.'), findsOneWidget);
    expect(find.textContaining('if you ask it'), findsNothing, reason: 'it is only answered here');
    expect(requests, isEmpty);
  });

  testWidgets('one approval sends exactly what was shown, once', (tester) async {
    await start(tester);
    await tap(tester, 'Ask Sarvam 105B');
    const sent =
        '{"question":"start","spending":[{"category":"food","share":60,"trend":"up",'
        '"repeats":"most","one_off":"none"},{"category":"shopping","share":10,"trend":"new",'
        '"repeats":"none","one_off":"none"}],"facts":[{"fact":"fixed","share":30}]}';
    expect(find.text(sent), findsOneWidget);
    expect(requests, isEmpty);
    await tester.tap(find.text('Don’t send'));
    await tester.pumpAndSettle();
    expect(requests, isEmpty, reason: 'nothing goes without Send once');

    await send(tester);
    expect((requests.single.url.path, requests.single.body), ('/v1/coach', sent));
    expect(find.text('Picked by Sarvam 105B'), findsOneWidget);
    expect(find.text('Look at Food'), findsOneWidget);
    expect(find.text('It takes more than it did before.'), findsOneWidget);
    expect(find.text('Not up for change, ₹300'), findsOneWidget, reason: 'amounts are local');
    // The phone's own answer stays beside it.
    expect(find.text('Worked out on this device'), findsOneWidget);
    expect(find.text('Start with Food'), findsOneWidget);
  });

  testWidgets('a refusal is said plainly, and suggests nothing', (tester) async {
    await start(tester);
    answer = () async => json({
      'focus': null,
      'finding': 'not_enough',
      'evidence': ['fixed'],
      'steps': <String>[],
    });
    await send(tester);
    expect(find.text('Not enough to say'), findsOneWidget);
    expect(find.textContaining('Look at'), findsNothing);
    expect(find.text('Start with Food'), findsOneWidget, reason: 'the local answer still stands');
  });

  testWidgets('an answer that isn’t true of what was sent is thrown away', (tester) async {
    await start(tester);
    for (final bad in [
      {
        ...good,
        'focus': 'shopping',
        'evidence': ['shopping'],
      },
      {
        ...good,
        'evidence': ['food', 'waiting'],
      },
      {
        ...good,
        'steps': ['set_cap', 'buy_gold'],
      },
      {...good, 'note': 'You will save ₹5,000'},
    ]) {
      answer = () async => json(bad);
      await send(tester);
      expect(find.textContaining('didn’t pass our checks'), findsOneWidget, reason: '$bad');
      expect(find.text('Picked by Sarvam 105B'), findsNothing);
      expect(find.textContaining('5,000'), findsNothing);
    }
    expect(requests, hasLength(4), reason: 'none was tried again');
  });

  testWidgets('without a connection the local answer still works', (tester) async {
    await start(tester);
    answer = () => throw http.ClientException('no network');
    await send(tester);
    expect(find.textContaining('doesn’t need Sarvam'), findsOneWidget);
    expect(find.text('Start with Food'), findsOneWidget);
  });

  testWidgets('leaving a category alone changes the answer and what is sent', (tester) async {
    await start(tester);
    await send(tester);
    await tap(tester, 'Leave Food alone');
    expect(find.text('Start with Shopping'), findsOneWidget);
    expect(find.text('Picked by Sarvam 105B'), findsNothing, reason: 'it was about Food');
    expect(find.textContaining('the last answer was put away'), findsOneWidget);
    await tap(tester, 'Ask Sarvam 105B');
    expect(find.textContaining('"food"'), findsNothing);
    expect(find.textContaining('{"fact":"fixed","share":90}'), findsOneWidget);
    await tester.tap(find.text('Don’t send'));
    await tester.pumpAndSettle();

    // It is remembered, and can be taken back.
    final again = open();
    await again.load();
    expect(again.data.leaveAlone, {Category.food});
    expect(again.ledger.all, hasLength(6));
    await tap(tester, find.byTooltip('Include Food again'));
    expect(find.text('Start with Food'), findsOneWidget);
  });

  testWidgets('correcting a payment changes the answer', (tester) async {
    await start(tester);
    await send(tester);
    await tap(tester, find.text('Food, ₹600').first);
    expect(find.text('Neem Cafe'), findsNWidgets(3));
    for (final r in controller.ledger.all.where((r) => r.category == Category.food).toList()) {
      await controller.clarifyKind(r.entry.id, EntryKind.transfer);
    }
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Start with Shopping'), findsOneWidget);
    expect(find.text('Picked by Sarvam 105B'), findsNothing);
    expect(find.text('Transfers and money received, not counted, ₹600'), findsOneWidget);
  });

  testWidgets('a late answer can’t land on another question', (tester) async {
    await start(tester);
    final late = Completer<http.Response>();
    answer = () => late.future;
    await tap(tester, 'Ask Sarvam 105B');
    await tester.tap(find.text('Send once'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('What went up?'));
    await tester.pump(const Duration(seconds: 1));
    late.complete(json(good));
    await tester.pumpAndSettle();
    expect(find.text('Picked by Sarvam 105B'), findsNothing);
  });

  testWidgets('an estimate is the one on Save, and leads there', (tester) async {
    final habit = [
      for (final day in ['18', '20', '24', '25', '27']) paid('11-$day', 'Neem Cafe', 200),
      for (final day in ['01', '02', '04', '08', '09', '11', '15'])
        paid('12-$day', 'Neem Cafe', 200),
    ];
    await start(tester, entries: habit, goal: goalWith(3000));
    await tap(tester, 'What could help my goal?');
    expect(
      find.text(
        'An estimate, not a promise: Neem Cafe is usually 3 times a week. One fewer would be '
        'about ₹200 less a week.',
      ),
      findsOneWidget,
    );
    expect(find.text('It only helps Fern Fund once you put it aside yourself.'), findsOneWidget);
    await tap(tester, 'Ask Sarvam 105B');
    expect(find.textContaining('Fern Fund'), findsWidgets);
    expect(find.textContaining(RegExp(r'\{"question".*Fern')), findsNothing);
    await tester.tap(find.text('Don’t send'));
    await tester.pumpAndSettle();
    await tap(tester, 'Try it for a week on Save');
    expect(find.text('One fewer a week: about ₹200 less'), findsOneWidget);
  });

  testWidgets('says so when there is nothing to answer with', (tester) async {
    await start(tester, entries: [paid('12-10', 'Gulmohar Books', 300)]);
    expect(find.text('Nothing here to change'), findsOneWidget);
    await tap(tester, 'What went up?');
    expect(find.text('Nothing here to change'), findsOneWidget);
    await tap(tester, 'What could help my goal?');
    expect(find.text('You haven’t set a goal'), findsOneWidget);
    expect(find.text('Ask Sarvam 105B'), findsNothing, reason: 'nothing could be answered');
  });

  testWidgets('a small repeat is shown as small, not hidden', (tester) async {
    await start(tester, entries: [...month(), paid('12-13', 'Fern Kitchen', 3000)]);
    await tap(tester, 'What keeps coming back?');
    expect(find.text('Only a small part of Food'), findsOneWidget);
    expect(find.textContaining('₹600 of ₹3,600 went to Neem Cafe'), findsOneWidget);
    expect(find.text('Ask Sarvam 105B'), findsNothing, reason: 'no listed finding would be true');
  });

  testWidgets('says there is nothing to compare with yet', (tester) async {
    await start(tester, entries: [paid('12-10', 'Neem Cafe', 300)]);
    await tap(tester, 'What went up?');
    expect(find.text('Nothing to compare with yet'), findsOneWidget);
  });

  testWidgets('shows what waits, and it isn’t in the total', (tester) async {
    await start(
      tester,
      entries: [
        ...month(),
        paid('12-15', 'Rowan', 400, kind: EntryKind.unknown),
      ],
    );
    expect(find.text('December 2026, so far · ₹1,000'), findsOneWidget);
    expect(find.text('Waiting in Review, not counted, ₹400'), findsOneWidget);
  });

  testWidgets('their own key gets the same facts, with the whole instructions shown', (
    tester,
  ) async {
    await start(tester);
    final internet = FakeInternet()
      ..instead = (_) async => FakeInternet.completion(jsonEncode(good));
    controller = LedgerController(
      store: store,
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'typed',
      assistant: internet.gateway(FakeCodeStore()),
      ownKey: internet.ownKey(FakeCodeStore()),
    );
    await controller.load();
    await controller.saveOwnKey(fakeKey);
    await tester.pumpWidget(PaisaPilotApp(key: UniqueKey(), controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.insights_outlined));
    await tester.pumpAndSettle();
    await tap(tester, 'Ask your money');
    await tap(tester, 'Ask Sarvam 105B');
    expect(internet.sent, isEmpty);
    expect(find.textContaining('Sarvam charges your account'), findsOneWidget);
    await tester.tap(find.text('Send once'));
    await tester.pumpAndSettle();
    expect(internet.sent.single.url.toString(), direct);
    expect(internet.toGateway, isEmpty);
    for (final private in ['Neem', '₹', '600', 'PhonePe', fakeKey]) {
      expect(internet.sent.single.body, isNot(contains(private)));
    }
    expect(find.text('Picked by Sarvam 105B'), findsOneWidget);
  });

  testWidgets('an empty trial isn’t used, and other ways are offered', (tester) async {
    await start(tester);
    final internet = FakeInternet()..left = 0;
    controller = LedgerController(
      store: store,
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'typed',
      assistant: internet.gateway(FakeCodeStore(trialToken)),
      ownKey: internet.ownKey(FakeCodeStore()),
    );
    await controller.load();
    await tester.pumpWidget(PaisaPilotApp(key: UniqueKey(), controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.insights_outlined));
    await tester.pumpAndSettle();
    await tap(tester, 'Ask your money');
    await send(tester);
    expect(find.text('Start with Food'), findsOneWidget);
    expect(find.textContaining('free trial is over'), findsOneWidget);
    expect(find.text('Ask Sarvam 105B'), findsNothing);
    expect(internet.sent, hasLength(1));
  });

  for (final (size, text) in [(const Size(320, 640), 1.0), (const Size(360, 780), 2.0)]) {
    testWidgets('fits $size with text at $text', (tester) async {
      await start(
        tester,
        size: size,
        text: text,
        goal: goalWith(3000),
        entries: [
          ...month(),
          paid('12-15', 'Rowan', 400, kind: EntryKind.unknown),
        ],
      );
      for (final question in [
        'What went up?',
        'What could help my goal?',
        'Where should I start?',
      ]) {
        await tap(tester, question);
        await tester.drag(find.byType(ListView).first, const Offset(0, -4000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: question);
        await tester.drag(find.byType(ListView).first, const Offset(0, 6000));
        await tester.pumpAndSettle();
      }
      await send(tester);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('opens from Insights in every language', (tester) async {
    for (final language in AppLanguage.values) {
      await start(tester, language: language);
      expect(find.text('Start with Food'), findsOneWidget, reason: language.name);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
