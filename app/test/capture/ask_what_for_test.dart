import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/capture/ask_what_for.dart';
import 'package:paisapilot/capture/device_capture.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/candidate.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/matching.dart';
import 'package:paisapilot/domain/setup.dart';

import '../fake_android.dart';
import '../fake_asker.dart';
import '../shared.dart';

class _FullDisk extends MemoryLedgerStore {
  _FullDisk(super.data);
  var full = false;

  @override
  Future<void> save(LedgerData data) async {
    if (full) throw Exception('disk full while saving ${data.toJson()}');
    await super.save(data);
  }
}

/// The notification that asks what a payment was for, with Android's side played by the test.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final at = DateTime.parse('2026-11-22T11:05:00+05:30');
  const unsorted = '₹412.00 paid to MIRA SERVICES via UPI. UPI Ref 512345678901.';
  late FakeAndroid android;
  late FakeAsker phone;
  late _FullDisk store;
  late LedgerController controller;
  late DeviceCapture capture;
  late AskWhatFor ask;
  late bool looking;
  late bool allowed;

  Future<void> begin({AppLanguage language = AppLanguage.english}) async {
    android = FakeAndroid();
    phone = FakeAsker();
    store = _FullDisk(LedgerData(setup: SetupStage.done, language: language));
    controller = LedgerController(
      store: store,
      hints: hints,
      strategies: strategies,
      clock: () => at,
      newId: () => 'typed',
      parser: AlertParser(allowedSources: AlertParser.sources, newId: () => 'unused'),
    );
    await controller.load();
    ask = AskWhatFor(controller, allow: () async => allowed, looking: () => looking);
    capture = DeviceCapture(controller, onRecorded: ask.recorded);
    await capture.start();
    android
      ..access = true
      ..connected = true
      ..chosen = {phonePe, paytm, kotak811};
    await ask.start();
  }

  setUp(() async {
    looking = false;
    allowed = true;
    await begin();
    await ask.turnOn();
  });

  ResolvedEntry item([String id = 'n1']) => controller.ledger[id]!;
  int total() => controller.ledger.all.fold(0, (sum, r) => sum + r.contributionPaise);

  test('is off until the person turns it on, and stays off without permission', () async {
    await begin();
    expect(ask.on, isFalse);
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    expect(phone.shown, isEmpty);
    allowed = false;
    expect(await ask.turnOn(), isFalse);
    expect((ask.on, phone.on), (false, false));
    allowed = true;
    expect(await ask.turnOn(), isTrue);
    expect((ask.on, phone.on), (true, true));
    await ask.turnOff();
    expect((ask.on, phone.on), (false, false));
  });

  test('asks once what an unsorted payment was for, and hides it on a locked phone', () async {
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    final asked = phone.shown['n1']!;
    expect(asked['title'], 'What was ₹412 for?');
    expect(asked['text'], contains('Mira Services'));
    expect(asked['private'], 'A payment needs your answer');
    expect(asked['private'], isNot(contains('412')));
    expect(phone.choices('n1'), hasLength(6));
    expect(phone.actions('n1'), ['typed', 'later']);
    // The same alert again, or updated.
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    expect(phone.shows, 1);
  });

  test('a Kotak811 merchant title and debit body need no question, even on replay', () async {
    for (var copy = 0; copy < 2; copy++) {
      await android.deliver(
        'Amount debited from XX1234. Check out details.',
        title: '₹20.00 paid to SAMPLE BIKE SERVICE CENTRE',
        source: kotak811,
        at: at,
      );
    }
    await controller.load();
    expect((total(), item().category, item().entry.actualApp), (2000, Category.travel, null));
    expect(controller.ledger.needsReview, isEmpty);
    expect(phone.shows, 0);
    expect(controller.data.unreadAlerts, 0);
  });

  test('a payment it could sort by itself is not asked about', () async {
    await android.deliver(
      '₹99.00 paid to NEEM CAFE via UPI. UPI Ref 512345678902.',
      id: 'n1',
      source: phonePe,
      at: at,
    );
    expect(item().review, isNull);
    expect(phone.shown, isEmpty);
  });

  test('nothing is asked while the person is looking at the app', () async {
    looking = true;
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    expect(item().review, ReviewReason.uncategorised);
    expect(phone.shown, isEmpty);
  });

  test('a choice is saved, confirmed, and can be taken back', () async {
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    await phone.answer('n1', 'choose', 'food');
    expect(item().category, Category.food);
    expect(total(), 41200);
    expect(phone.shown['n1']!['title'], 'Saved in Food.');
    expect(phone.shown['n1']!['quiet'], isTrue);
    expect(phone.choices('n1'), isEmpty);
    expect(phone.actions('n1'), ['undo', 'always']);
    expect(controller.data.rules, isEmpty, reason: 'nothing is learned by itself');

    await phone.answer('n1', 'undo');
    expect(item().review, ReviewReason.uncategorised);
    expect(phone.shown['n1']!['title'], 'What was ₹412 for?', reason: 'it is open again');
    expect(phone.shown['n1']!['quiet'], isTrue);
  });

  test('undo takes back its own answer, whatever was answered since', () async {
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    await android.deliver(
      '₹50.00 paid to ASHA SERVICES via UPI. UPI Ref 512345678903.',
      id: 'n2',
      source: phonePe,
      at: at.add(const Duration(hours: 1)),
    );
    await phone.answer('n1', 'choose', 'food');
    await phone.answer('n2', 'choose', 'health');
    await phone.answer('n1', 'undo');
    expect(item().review, ReviewReason.uncategorised);
    expect(phone.shown['n1']!['title'], 'What was ₹412 for?');
    expect(item('n2').category, Category.health);
    await phone.answer('n2', 'undo');
    expect(item('n2').review, ReviewReason.uncategorised);
  });

  test('undo leaves a later decision in the app alone', () async {
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    await phone.answer('n1', 'choose', 'food');
    await controller.chooseCategory('n1', Category.health);
    await phone.answer('n1', 'undo');
    expect(item().category, Category.health);
    expect(phone.shown, isEmpty);
  });

  test('says so when an answer can no longer be taken back there', () async {
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    await phone.answer('n1', 'choose', 'food');
    // The app was closed and opened again in between.
    final again = AskWhatFor(controller, allow: () async => true, looking: () => false);
    await again.start();
    await expectLater(phone.answer('n1', 'undo'), throwsA(isA<PlatformException>()));
    expect(item().category, Category.food);
  });

  test('a second tap on a category keeps the way to undo the first', () async {
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    await phone.answer('n1', 'choose', 'food');
    await phone.answer('n1', 'choose', 'food');
    expect(phone.shown['n1']!['title'], 'Saved in Food.');
    expect(phone.actions('n1'), contains('undo'));
  });

  test('an answer given while the app is still starting is saved', () async {
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    final again = AskWhatFor(controller, allow: () async => true, looking: () => false);
    final started = again.start();
    await phone.answer('n1', 'choose', 'food');
    await started;
    expect(item().category, Category.food);
    expect(phone.shown['n1']!['title'], 'Saved in Food.');
  });

  test('undoing an import doesn’t bring back an answer that was undone since', () async {
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    await phone.answer('n1', 'choose', 'food');
    final known = controller.ledger['n1']!.entry;
    final same = Candidate(
      amountPaise: known.amountPaise,
      direction: PaymentDirection.outgoing,
      at: known.at,
      timeKnown: false,
      payee: known.merchant,
      source: EntrySource.statement,
      status: EntryStatus.settled,
      shaky: false,
      batch: 's',
    );
    await controller.addFound([(found: same, match: SamePayment(known), add: false)]);
    final undoImport = controller.undo;
    await phone.answer('n1', 'undo');
    await undoImport();
    expect(item().review, ReviewReason.uncategorised);
  });

  test('a second tap on Undo leaves the question open', () async {
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    await phone.answer('n1', 'choose', 'food');
    await phone.answer('n1', 'undo');
    await phone.answer('n1', 'undo');
    expect(phone.shown['n1']!['title'], 'What was ₹412 for?');
  });

  test('from outside the app no shop is ever learned', () async {
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    await phone.answer('n1', 'choose', 'food');
    expect(await ask.finish('n1', 'always', null), isNull);
    expect(controller.data.rules, isEmpty);
  });

  test('learns the shop only when asked to', () async {
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    await phone.answer('n1', 'choose', 'food');
    await phone.answer('n1', 'always');
    expect(controller.data.rules.values.toSet(), {Category.food});
    await android.deliver(
      '₹50.00 paid to MIRA SERVICES via UPI. UPI Ref 512345678903.',
      id: 'n2',
      source: phonePe,
      at: at.add(const Duration(hours: 1)),
    );
    expect(item('n2').category, Category.food);
    expect(phone.shown.keys, ['n1']);
  });

  group('a bank debit that may not be a purchase', () {
    const debit = 'Rs 640.00 debited from A/c XX1234 to MIRA ENTERPRISES. UPI Ref 512345678904.';

    setUp(() => android.deliver(debit, id: 'n1', source: kotak811, at: at));

    test('counts nothing until the person answers, and then counts it once', () async {
      expect(item().review, ReviewReason.unclearType);
      expect(total(), 0);
      expect(phone.shown['n1']!['title'], 'What was ₹640 for?');
      await phone.answer('n1', 'choose', 'shopping');
      expect((item().state, item().category), (EntryState.counted, Category.shopping));
      expect(total(), 64000);
      // The payee may be a person, so one tap here doesn't settle every payment to them.
      expect(phone.actions('n1'), ['undo']);
      await phone.answer('n1', 'undo');
      expect((item().review, total()), (ReviewReason.unclearType, 0));
    });

    test('a matching app receipt resolves the bank question and cancels it', () async {
      await android.deliver(
        'Rs 99.00 debited from A/c XX1234. UPI Ref 512345678905.',
        id: 'n2',
        source: kotak811,
        at: at.add(const Duration(hours: 1)),
      );
      expect(phone.shown.keys, ['n1', 'n2']);
      await android.deliver(
        '₹99.00 paid to NEEM CAFE via UPI. UPI Ref 512345678905.',
        id: 'n3',
        source: phonePe,
        at: at.add(const Duration(hours: 1, minutes: 1)),
      );
      await pumpEventQueue();
      expect(item('n3').state, EntryState.merged);
      expect(phone.shown.keys, ['n1']);
      expect(phone.shows, 2);
      expect(item('n2').review, isNull);
      expect(item('n2').categoryFrom, CategorySource.wordList);
      expect(item('n2').entry.actualApp, 'PhonePe');
      // A tap already on its way cannot replace the settled reading.
      await phone.answer('n2', 'choose', 'shopping');
      expect(item('n2').category, Category.food);
      expect(total(), 9900, reason: 'one payment, counted once');
    });
  });

  test('a possible duplicate isn’t asked about twice', () async {
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    await android.deliver(
      'Rs 412.00 debited from A/c XX1234 to MIRA SERVICES.',
      id: 'n2',
      source: kotak811,
      at: at.add(const Duration(minutes: 1)),
    );
    expect(item('n2').review, ReviewReason.possibleDuplicate);
    expect(phone.shown.keys, ['n1']);
  });

  test('an unclear result can only be checked in the app', () async {
    await android.deliver(
      'Transaction of ₹700.00 to MIRA ENTERPRISES via UPI.',
      id: 'n1',
      source: phonePe,
      at: at,
    );
    expect(item().review, isNotNull);
    expect(phone.shown['n1']!['title'], 'A payment needs your answer');
    expect(phone.choices('n1'), isEmpty);
    expect(phone.actions('n1'), ['later']);
    await expectLater(phone.answer('n1', 'choose', 'food'), completes);
    expect(total(), 0, reason: 'a stale or forged choice counts nothing');
  });

  test('a few typed words are matched to a category on the phone', () async {
    for (final (words, category) in [
      ('petrol', Category.travel),
      ('FOOD', Category.food),
      (' groceries ', Category.groceries),
    ]) {
      await begin();
      await ask.turnOn();
      await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
      await phone.answer('n1', 'typed', words);
      expect(item().category, category, reason: words);
    }
  });

  test('words that match nothing are never guessed at', () async {
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    await phone.answer('n1', 'typed', 'for my cousin');
    expect(item().review, ReviewReason.uncategorised);
    expect(phone.shown['n1']!['text'], startsWith('That didn’t match a category'));
    expect(phone.choices('n1'), hasLength(6));
    expect('${phone.shown}', isNot(contains('cousin')));
  });

  test('answering in the app takes the question away', () async {
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    await controller.chooseCategory('n1', Category.health);
    await pumpEventQueue();
    expect(phone.shown, isEmpty);
    // A tap that was already on its way changes nothing.
    await phone.answer('n1', 'choose', 'food');
    expect(item().category, Category.health);
  });

  test('a question that outlived the app is taken away once it is answered', () async {
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    final again = AskWhatFor(controller, allow: () async => true, looking: () => false);
    phone.shown['gone'] = {'id': 'gone'};
    await again.start();
    expect(phone.shown.keys, ['n1']);
    await controller.chooseCategory('n1', Category.health);
    await pumpEventQueue();
    expect(phone.shown, isEmpty);
  });

  test('says it isn’t saved when it couldn’t be, without quoting the payment', () async {
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    store.full = true;
    await expectLater(
      phone.answer('n1', 'choose', 'food'),
      throwsA(
        isA<PlatformException>()
            .having((e) => e.code, 'code', 'not_saved')
            .having((e) => '$e', 'text', isNot(contains(RegExp('mira', caseSensitive: false)))),
      ),
    );
    expect(item().review, ReviewReason.uncategorised);
  });

  test('puts what this person uses most first', () async {
    await controller.addExpense(
      merchant: 'A',
      amountPaise: 100,
      at: at,
      category: Category.education,
    );
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    expect(phone.choices('n1').first, 'education');
  });

  test('is in the language of the ledger', () async {
    await begin(language: AppLanguage.hindi);
    await ask.turnOn();
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    expect(phone.shown['n1']!['title'], isNot(contains('What')));
    await phone.answer('n1', 'typed', 'खाना');
    expect(item().category, Category.food);
  });

  test('turning it off takes every question away', () async {
    await android.deliver(unsorted, id: 'n1', source: phonePe, at: at);
    await ask.turnOff();
    expect(phone.shown, isEmpty);
    expect(item().review, ReviewReason.uncategorised);
  });
}
