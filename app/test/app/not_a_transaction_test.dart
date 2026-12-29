import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/capture/ask_what_for.dart';
import 'package:paisapilot/capture/home_widgets.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/candidate.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/matching.dart';

import '../fake_android.dart';
import '../fake_asker.dart';
import '../shared.dart';

/// An alert that was recorded but never was a transaction. All of it is made up.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final at = DateTime.parse('2026-12-28T11:05:00+05:30');
  late MemoryLedgerStore store;
  late LedgerController controller;

  LedgerController open() => LedgerController(
    store: store,
    hints: hints,
    strategies: strategies,
    clock: () => at.add(const Duration(hours: 1)),
    newId: () => 'new',
    parser: AlertParser(allowedSources: AlertParser.sources, newId: () => 'new'),
  );

  /// As v0.5.0 recorded one it couldn't make sense of.
  Entry unclear(
    String id, {
    int paise = 50000,
    EntryStatus status = EntryStatus.unknown,
    EntryKind kind = EntryKind.unknown,
    PaymentDirection direction = PaymentDirection.unknown,
    String? reference,
    Set<EntrySource> alsoFrom = const {},
    EntrySource source = EntrySource.alert,
  }) => Entry(
    id: id,
    source: source,
    at: at,
    merchant: unknownPayee,
    amountPaise: paise,
    kind: kind,
    status: status,
    direction: direction,
    reference: reference,
    alsoFrom: alsoFrom,
  );

  Future<void> begin(List<Entry> entries) async {
    store = MemoryLedgerStore(LedgerData(entries: entries));
    controller = open();
    await controller.load();
  }

  Future<Entry?> deliver(String text, {String id = 'slot', DateTime? posted}) =>
      controller.captureAlert(
        source: kotak811,
        texts: [text],
        receivedAt: posted ?? at,
        deliveryId: id,
        mayBeReused: true,
      );

  int total() => controller.ledger.summary(Period.week(at)).netPaise;

  test('leaves Review and every list, and never becomes spending, income or a transfer', () async {
    final bought = unclear(
      'shop',
      paise: 9900,
      kind: EntryKind.expense,
      status: EntryStatus.settled,
      direction: PaymentDirection.outgoing,
    );
    await begin([unclear('odd'), bought]);
    expect(controller.ledger['odd']!.review, ReviewReason.unclearType);
    expect(controller.canDismiss('odd'), isTrue);
    await controller.dismissAlert('odd');
    expect(controller.ledger['odd'], isNull);
    expect(controller.ledger.all.map((r) => r.entry.id), ['shop']);
    expect(total(), 9900);

    await controller.undo();
    expect(controller.ledger['odd']!.review, ReviewReason.unclearType);
    expect(total(), 9900);
  });

  test('stays away after a restart and when Android delivers the same alert again', () async {
    await begin([]);
    const text = 'Rs 500 debited from a/c XX1234 to ASHA REED';
    await deliver(text);
    final id = controller.ledger.needsReview.single.entry.id;
    await controller.dismissAlert(id);
    await deliver(text);
    expect(controller.ledger.all, isEmpty);
    controller = open();
    await controller.load();
    await deliver(text);
    expect(controller.ledger.all, isEmpty);
    expect(controller.data.entries, hasLength(1));
    expect(controller.data.unreadAlerts, 0);
  });

  test('comes back if the same alert later reports something else', () async {
    await begin([unclear('slot', reference: '512345678901', direction: PaymentDirection.outgoing)]);
    await controller.dismissAlert('slot');
    await deliver(
      'Rs 500 spent at NEEM CAFE. Ref 512345678901',
      posted: at.add(const Duration(minutes: 1)),
    );
    final back = controller.ledger['slot']!;
    expect((back.state, back.entry.merchant), (EntryState.counted, 'Neem Cafe'));
  });

  test('never swallows another payment, from an alert or a statement', () async {
    await begin([unclear('slot', reference: '512345678901')]);
    await controller.dismissAlert('slot');
    // The same place in the notification shade, and the same amount.
    await deliver(
      'Rs 500 spent at NEEM CAFE. Ref 512345678902',
      posted: at.add(const Duration(minutes: 1)),
    );
    expect(controller.ledger.all.single.state, EntryState.counted);
    final line = Candidate(
      amountPaise: 50000,
      direction: PaymentDirection.outgoing,
      at: at,
      timeKnown: false,
      payee: 'Fern Books',
      source: EntrySource.statement,
      status: EntryStatus.settled,
      shaky: false,
      batch: 's',
      reference: '512345678901',
    );
    expect(matchCandidates([line], controller.ledger).single.$2, isA<NewPayment>());
  });

  test('is only for one alert that nobody has confirmed', () async {
    await begin([
      unclear('manual', source: EntrySource.manual),
      unclear('both', alsoFrom: {EntrySource.statement}),
      unclear('bank', paise: 100, reference: '512345678901', status: EntryStatus.settled),
      unclear('app', paise: 100, reference: '512345678901', status: EntryStatus.settled),
      unclear('counted', paise: 200, kind: EntryKind.expense, status: EntryStatus.settled),
      unclear('income', paise: 300, kind: EntryKind.income, status: EntryStatus.settled),
      unclear('pending', paise: 400, status: EntryStatus.pending),
      unclear('failed', paise: 450, status: EntryStatus.failed),
      unclear('said', paise: 600, kind: EntryKind.expense).withDecision(kind: EntryKind.expense),
    ]);
    final before = controller.data.toJson().toString();
    for (final id in [
      'manual', 'both', 'bank', 'app', 'counted', 'income', 'pending', 'failed', 'said', 'none', //
    ]) {
      expect(controller.canDismiss(id), isFalse, reason: id);
      await expectLater(controller.dismissAlert(id), throwsStateError, reason: id);
    }
    expect(controller.data.toJson().toString(), before);
  });

  test('is kept as a mark of its own, which an older version ignores', () async {
    await begin([unclear('odd')]);
    await controller.dismissAlert('odd');
    final json = controller.data.entries.single.toJson();
    expect(Entry.fromJson(json).dismissed, isTrue);
    expect(json.remove('not_a_transaction'), isTrue);
    // Then it waits in Review again, and still isn't counted.
    expect(json, unclear('odd').toJson());
  });

  test('takes its question away, and what the widgets show', () async {
    await begin([]);
    final phone = FakeAsker();
    final sent = <Map<Object?, Object?>>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(HomeWidgets.channel, (call) async {
      if (call.method == 'status') return {'amounts': false, 'canAdd': false};
      if (call.arguments case final Map<Object?, Object?> lines) sent.add(lines);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(HomeWidgets.channel, null));
    final ask = AskWhatFor(controller, allow: () async => true, looking: () => false);
    final widgets = HomeWidgets(controller);
    addTearDown(ask.dispose);
    addTearDown(widgets.dispose);
    await ask.start();
    await ask.turnOn();
    await widgets.start();

    final before = controller.ledger;
    await ask.recorded((await deliver('Rs 500 debited from a/c XX1234 to ASHA REED'))!, before);
    await pumpEventQueue();
    expect(phone.shown.keys, ['slot']);
    final waiting = sent.last.toString();

    await controller.dismissAlert('slot');
    await pumpEventQueue();
    expect(phone.shown, isEmpty);
    expect(sent.last.toString(), isNot(waiting));

    final undone = controller.ledger;
    expect(undone['slot'], isNull);
    await ask.recorded((await deliver('Rs 500 debited from a/c XX1234 to ASHA REED'))!, undone);
    await pumpEventQueue();
    expect(phone.shown, isEmpty, reason: 'the same alert again asks nothing');

    await controller.undo();
    await pumpEventQueue();
    expect(sent.last.toString(), waiting);
  });
}
