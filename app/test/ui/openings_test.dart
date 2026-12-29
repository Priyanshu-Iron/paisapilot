import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/app_openings.dart';
import 'package:paisapilot/capture/ask_what_for.dart';
import 'package:paisapilot/capture/home_widgets.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/ui/device_app.dart';

import '../fake_asker.dart';
import '../shared.dart';

/// Where a tap on a widget or a question about a payment leads, and their switches in Settings.
void main() {
  final now = DateTime.parse('2026-12-29T18:00:00+05:30');
  late LedgerController controller;
  late FakeAsker phone;
  late Map<String, Object?>? waiting;
  late bool allowed;
  late bool amounts;
  late bool canAdd;
  late List<String> added;

  Entry bought(String id, {EntryKind kind = EntryKind.expense}) => Entry(
    // Each its own amount, so no two look like one payment.
    id: id,
    source: EntrySource.alert,
    at: now.subtract(const Duration(hours: 1)),
    merchant: 'Mira Services',
    amountPaise: 41200 + id.codeUnitAt(0) * 100,
    kind: kind,
    status: EntryStatus.settled,
    direction: PaymentDirection.outgoing,
  );

  setUp(() => (waiting, allowed, amounts, canAdd, added) = (null, true, false, true, []));

  Future<void> open(
    WidgetTester tester, {
    List<Entry> entries = const [],
    SetupStage setup = SetupStage.done,
  }) async {
    tester.view
      ..physicalSize = const Size(392, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger
      ..setMockMethodCallHandler(AppOpenings.channel, (call) async {
        final was = waiting;
        waiting = null;
        return was;
      })
      ..setMockMethodCallHandler(HomeWidgets.channel, (call) async {
        switch (call.method) {
          case 'status':
            return {'amounts': amounts, 'canAdd': canAdd};
          case 'setAmounts':
            amounts = call.arguments as bool;
          case 'add':
            added.add(call.arguments as String);
            return true;
        }
        return null;
      });
    addTearDown(() {
      messenger
        ..setMockMethodCallHandler(AppOpenings.channel, null)
        ..setMockMethodCallHandler(HomeWidgets.channel, null);
    });
    phone = FakeAsker();
    controller = LedgerController(
      store: MemoryLedgerStore(LedgerData(setup: setup, entries: entries)),
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'typed',
    );
    await tester.pumpWidget(
      DeviceApp(
        controller: controller,
        ask: AskWhatFor(controller, allow: () async => allowed),
        widgets: HomeWidgets(controller),
        openings: AppOpenings(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Map<String, Object?> opening) async {
    waiting = opening;
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      AppOpenings.channel.name,
      const StandardMethodCodec().encodeMethodCall(const MethodCall('opened')),
      (_) {},
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a question opens the app at that entry', (tester) async {
    waiting = {'to': 'entry', 'id': 'a'};
    await open(tester, entries: [bought('a'), bought('b')]);
    expect(find.text('What was this for?'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('What was this for?'), findsNothing);
  });

  testWidgets('an answer given while the app was closed is saved, and can be undone', (
    tester,
  ) async {
    waiting = {'to': 'answer', 'id': 'a', 'code': 'choose', 'value': 'food'};
    await open(tester, entries: [bought('a', kind: EntryKind.unknown)]);
    expect(controller.ledger['a']!.category, Category.food);
    expect(find.text('Saved in Food.'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(controller.ledger['a']!.review, ReviewReason.unclearType);
  });

  testWidgets('an answer that doesn’t fit any more changes nothing and shows the entry', (
    tester,
  ) async {
    final sorted = bought('a').withDecision(category: Category.health);
    await open(tester, entries: [sorted, bought('b')]);
    await tap(tester, {'to': 'answer', 'id': 'a', 'code': 'choose', 'value': 'food'});
    expect(controller.ledger['a']!.category, Category.health);
    expect(find.text('Transaction'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    // Words that name no category.
    await tap(tester, {'to': 'answer', 'id': 'b', 'code': 'typed', 'value': 'for my cousin'});
    expect(controller.ledger['b']!.review, ReviewReason.uncategorised);
    expect(find.text('What was this for?'), findsOneWidget);
  });

  testWidgets('an entry that is gone, or a made-up place, opens Today', (tester) async {
    await open(tester);
    await tap(tester, {'to': 'entry', 'id': 'gone'});
    await tap(tester, {'to': 'answer', 'id': 'gone', 'code': 'choose', 'value': 'food'});
    await tap(tester, {'to': 'nowhere'});
    expect(tester.takeException(), isNull);
    expect(find.text('PaisaPilot'), findsOneWidget);
  });

  testWidgets('widgets open the form, Review, Save and Today', (tester) async {
    await open(tester, entries: [bought('a')]);
    await tap(tester, {'to': 'save'});
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 3);
    await tap(tester, {'to': 'today'});
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 0);
    await tap(tester, {'to': 'review'});
    expect(find.widgetWithText(AppBar, 'Review'), findsOneWidget);
    await tap(tester, {'to': 'add'});
    expect(find.text('Amount in rupees'), findsOneWidget);
    // A second tap doesn't put another form on top of what was typed.
    await tap(tester, {'to': 'add'});
    expect(find.text('Amount in rupees'), findsOneWidget);
  });

  testWidgets('a widget leaves pages that are only read, never something being typed', (
    tester,
  ) async {
    await open(tester, entries: [bought('a'), bought('b')]);
    int tab() => tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;
    await tap(tester, {'to': 'review'});
    await tap(tester, {'to': 'entry', 'id': 'a'});
    await tap(tester, {'to': 'save'});
    expect(find.text('Transaction'), findsNothing);
    expect(tab(), 3);
    // One Review, however often it is tapped.
    await tap(tester, {'to': 'review'});
    await tap(tester, {'to': 'review'});
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(tab(), 3);
    await tap(tester, {'to': 'add'});
    await tester.enterText(find.widgetWithText(TextFormField, 'Amount in rupees'), '250');
    for (final to in ['today', 'save']) {
      await tap(tester, {'to': to});
      expect(find.text('250'), findsOneWidget);
    }
    // Review opens over the form, which is still there after going back.
    await tap(tester, {'to': 'review'});
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('250'), findsOneWidget);
  });

  testWidgets('a tap waits until setup is done', (tester) async {
    waiting = {'to': 'review'};
    await open(tester, setup: SetupStage.started);
    expect(find.widgetWithText(AppBar, 'Review'), findsNothing);
    expect(waiting, isNotNull);
  });

  testWidgets('works right after setup, without leaving the app first', (tester) async {
    waiting = {'to': 'review'};
    await open(tester, setup: SetupStage.started);
    for (var i = 0; i < 5 && find.text('Skip for now').evaluate().isEmpty; i++) {
      final next = find.byType(FilledButton);
      await tester.tap(next.last);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Skip for now'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Review'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    expect(find.text('Add Today'), findsOneWidget);
  });

  testWidgets('asking is off until switched on, and says so when notifications are blocked', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    final ask = find.widgetWithText(SwitchListTile, 'Ask about new payments');
    expect(tester.widget<SwitchListTile>(ask).value, isFalse);
    allowed = false;
    await tester.tap(ask);
    await tester.pumpAndSettle();
    expect(find.textContaining('Allow notifications'), findsOneWidget);
    expect(phone.on, isFalse);
    allowed = true;
    await tester.tap(ask);
    await tester.pumpAndSettle();
    expect((tester.widget<SwitchListTile>(ask).value, phone.on), (true, true));
  });

  testWidgets('says that asking is blocked once permission was taken away', (tester) async {
    await open(tester);
    phone
      ..on = true
      ..allowed = false;
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    expect(find.textContaining('Allow notifications'), findsOneWidget);
  });

  testWidgets('amounts on widgets are off until switched on, and a widget can be added', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    final show = find.widgetWithText(SwitchListTile, 'Show amounts on widgets');
    expect(tester.widget<SwitchListTile>(show).value, isFalse);
    await tester.tap(show);
    await tester.pumpAndSettle();
    expect((tester.widget<SwitchListTile>(show).value, amounts), (true, true));
    for (final name in ['Add Today', 'Add Savings', 'Add Quick add']) {
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }
    expect(added, ['today', 'savings', 'quick']);
  });

  testWidgets('explains adding by hand where the launcher can’t be asked', (tester) async {
    canAdd = false;
    await open(tester);
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    expect(find.text('Add Today'), findsNothing);
    expect(find.textContaining('Press and hold an empty part'), findsOneWidget);
  });

  testWidgets('erasing takes the questions away and switches asking off', (tester) async {
    await open(tester, entries: [bought('a')]);
    await tester.runAsync(controller.eraseAll);
    await tester.pumpAndSettle();
    expect(phone.on, isFalse);
    expect(phone.shown, isEmpty);
  });
}
