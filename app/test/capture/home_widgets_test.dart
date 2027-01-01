import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/home_widgets.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/goal.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/domain/week_plan.dart';

import '../shared.dart';

class _StuckStore extends MemoryLedgerStore {
  _StuckStore(super.data);
  var stuck = false;

  @override
  Future<void> erase() async => stuck ? throw Exception('stuck') : super.erase();
}

/// What the widgets on the home screen are given, with Android's side played by the test.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // A Tuesday.
  final now = DateTime.parse('2026-12-29T18:00:00+05:30');
  late LedgerController controller;
  late _StuckStore store;
  late HomeWidgets widgets;
  late bool amounts;
  late List<Map<Object?, Object?>> sent;

  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  Future<void> begin([LedgerData data = const LedgerData(setup: SetupStage.done)]) async {
    sent = [];
    amounts = false;
    messenger.setMockMethodCallHandler(HomeWidgets.channel, (call) async {
      switch (call.method) {
        case 'status':
          return {'amounts': amounts, 'canAdd': true};
        case 'setAmounts':
          amounts = call.arguments as bool;
        case 'update':
          sent.add(call.arguments as Map<Object?, Object?>);
        case 'add':
          return true;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(HomeWidgets.channel, null));
    var id = 0;
    controller = LedgerController(
      store: store = _StuckStore(data),
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'e${id++}',
    );
    await controller.load();
    widgets = HomeWidgets(controller);
    addTearDown(widgets.dispose);
    await widgets.start();
  }

  Map<Object?, Object?> widget(String name) => sent.last[name]! as Map<Object?, Object?>;
  Map<Object?, Object?> line(String name, String part) =>
      widget(name)[part]! as Map<Object?, Object?>;

  Future<void> buy(int paise, {DateTime? at, Category? category = Category.food}) => controller
      .addExpense(merchant: 'Mira Services', amountPaise: paise, at: at ?? now, category: category);

  test('no amount leaves the app until the person says so, or after they stop', () async {
    await begin();
    await controller.setGoal(const SavingsGoal(name: 'Goa trip', targetPaise: 1000000));
    await controller.putAside(123400);
    await buy(41200);
    await pumpEventQueue();
    expect(widgets.amounts, isFalse);
    expect('$sent', isNot(contains('₹')));
    // The headline has to fit on a small widget, so it's the count.
    expect(line('today', 'main'), {
      'text': '1 payment',
      'until': '2026-12-30',
      'then': '0 payments',
    });
    expect(line('today', 'detail'), {'text': 'Amount hidden'});

    await widgets.showAmounts(true);
    expect(line('today', 'main'), {'text': '₹412', 'until': '2026-12-30', 'then': '₹0'});

    await widgets.showAmounts(false);
    expect('${sent.last}', isNot(contains('₹')));
  });

  test('names, shops, IDs and categories are never sent', () async {
    await begin();
    await widgets.showAmounts(true);
    await controller.setGoal(const SavingsGoal(name: 'Goa trip', targetPaise: 1000000));
    await buy(41200, category: null);
    await pumpEventQueue();
    expect('$sent', isNot(contains(RegExp('Goa|Mira|Services|e0|Uncategorised'))));
  });

  test('today is the same total the ledger has, after refunds, edits and deciding', () async {
    await begin();
    await widgets.showAmounts(true);
    int today() => controller.ledger.all
        .where((r) => r.entry.at.isAfter(now.subtract(const Duration(hours: 18))))
        .fold(0, (sum, r) => sum + r.contributionPaise);
    await buy(100000);
    await buy(50000, at: now.subtract(const Duration(days: 1)));
    await pumpEventQueue();
    expect(line('today', 'main')['text'], '₹1,000');
    await controller.editEntry('e0', amountPaise: 80050);
    await pumpEventQueue();
    expect(today(), 80050);
    expect(line('today', 'main')['text'], '₹800.50');
    await controller.undo();
    await pumpEventQueue();
    expect(line('today', 'main')['text'], '₹1,000');
  });

  test('refund-only day shows a negative net after opt-in and no payee', () async {
    await begin(
      LedgerData(
        setup: SetupStage.done,
        entries: [
          for (final refund in [false, true])
            Entry(
              id: refund ? 'b' : 'a',
              source: EntrySource.alert,
              at: refund ? now : now.subtract(const Duration(days: 1)),
              merchant: 'Sample Bike Service Centre',
              amountPaise: 2000,
              kind: refund ? EntryKind.refund : EntryKind.expense,
              status: EntryStatus.settled,
            ),
        ],
      ),
    );
    expect('$sent', isNot(contains('₹')));
    await widgets.showAmounts(true);
    expect(line('today', 'main')['text'], '−₹20');
    expect(line('today', 'detail')['text'], 'Refunds');
    expect('$sent', isNot(contains('Sample Bike')));
    await widgets.showAmounts(false);
    expect('${sent.last}', isNot(contains('₹')));
  });

  test('money back is taken off', () async {
    final entries = [
      for (final (id, kind, way, paise) in [
        ('a', EntryKind.expense, PaymentDirection.outgoing, 50000),
        ('b', EntryKind.refund, PaymentDirection.incoming, 20000),
      ])
        Entry(
          id: id,
          source: EntrySource.alert,
          at: now.subtract(Duration(minutes: id == 'a' ? 60 : 5)),
          merchant: 'Neem Cafe',
          amountPaise: paise,
          kind: kind,
          status: EntryStatus.settled,
          direction: way,
        ),
    ];
    await begin(LedgerData(setup: SetupStage.done, entries: entries));
    await widgets.showAmounts(true);
    expect(controller.ledger['b']!.state, EntryState.refunded);
    expect(line('today', 'main')['text'], '₹300');
    expect(line('today', 'detail')['text'], '1 payment');
  });

  test('says how many entries wait in Review', () async {
    await begin();
    expect(widget('quick'), {'add': 'Add expense', 'review': 'Nothing to check', 'count': 0});
    await buy(100, category: null);
    await pumpEventQueue();
    expect(widget('quick')['review'], 'Check 1 entry');
    expect(widget('quick')['count'], 1);
  });

  test('savings come only from what the person says they put aside', () async {
    await begin();
    expect(widget('savings')['percent'], isNull);
    expect(line('savings', 'main')['text'], 'Set a goal in PaisaPilot');
    await controller.setGoal(
      SavingsGoal(
        name: 'Goa',
        targetPaise: 1000000,
        aside: [SetAside(at: now.subtract(const Duration(days: 9)), paise: 200000)],
      ),
    );
    await controller.putAside(150000);
    await buy(99900);
    await pumpEventQueue();
    expect(widget('savings')['percent'], 35);
    expect(line('savings', 'main')['text'], '35%');
    expect(line('savings', 'detail'), {
      'text': '15% put aside this week',
      'until': '2027-01-04',
      'then': '0% put aside this week',
    });
    await widgets.showAmounts(true);
    expect(line('savings', 'main')['text'], '₹3,500');
    expect(line('savings', 'detail')['text'], '₹1,500 put aside this week');
    expect(line('savings', 'detail')['then'], '₹0 put aside this week');
  });

  test('shows how a one-week plan is going, without naming it, until the week is over', () async {
    final start = IstDay.of(now).addDays(-1);
    final plan = WeekPlan.tryParse({
      'place': 'Mira Services',
      'places': [merchantKeyOf('Mira Services')],
      'category': 'food',
      'kinds': ['food'],
      'start': '$start',
      'weeks_from': '${start.addDays(-28)}',
      'compared': [0, 1, 2, 3],
      'aim': 2,
      'usual': 4,
    })!;
    await begin(LedgerData(setup: SetupStage.done, weekPlan: plan));
    await buy(9900);
    await pumpEventQueue();
    expect(line('savings', 'plan'), {
      'text': 'Plan: 1 of at most 2 times, until 3 Jan',
      'until': '2027-01-04',
      'then': 'Your week is over. See how it went.',
    });
    expect('$sent', isNot(contains('Mira')));
  });

  test('sends nothing twice, and answers a widget that was just added', () async {
    await begin();
    final before = sent.length;
    await controller.chooseLanguage(AppLanguage.english);
    await pumpEventQueue();
    expect(sent, hasLength(before));
    await messenger.handlePlatformMessage(
      HomeWidgets.channel.name,
      const StandardMethodCodec().encodeMethodCall(const MethodCall('placed')),
      (_) {},
    );
    await pumpEventQueue();
    expect(sent, hasLength(before + 1));
  });

  test('amounts don’t come back if erasing fails after Android has cleared them', () async {
    await begin();
    await widgets.showAmounts(true);
    await buy(41200);
    await pumpEventQueue();
    store.stuck = true;
    await expectLater(controller.eraseAll(), throwsException);
    await pumpEventQueue();
    expect(widgets.amounts, isFalse);
    expect('${sent.last}', isNot(contains('₹')));
  });

  test('erasing leaves an empty widget, and forgets the choice', () async {
    await begin();
    await widgets.showAmounts(true);
    await buy(41200);
    await pumpEventQueue();
    await controller.eraseAll();
    // Kotlin clears both itself as part of erasing.
    amounts = false;
    await widgets.start();
    expect(widgets.amounts, isFalse);
    expect('${sent.last}', isNot(contains('₹')));
  });
}
