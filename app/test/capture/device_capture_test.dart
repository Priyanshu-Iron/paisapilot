import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/capture/device_capture.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/goal.dart';
import 'package:paisapilot/domain/ledger.dart';

import '../fake_android.dart';
import '../shared.dart';

/// Fails the way a database can, with an error that quotes what was being saved.
class QuotingStore extends MemoryLedgerStore {
  var fail = false;
  Completer<void>? gate;
  final saving = Completer<void>();

  @override
  Future<void> save(LedgerData data) async {
    if (fail) throw Exception('disk full while saving ${data.toJson()}');
    if (!saving.isCompleted) saving.complete();
    await gate?.future;
    await super.save(data);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const paid = '₹120.00 paid to SRI PRINT POINT via UPI. UPI Ref 512345678901.';
  final at = DateTime.parse('2026-11-22T11:05:00+05:30');
  late FakeAndroid android;
  late QuotingStore store;
  late LedgerController controller;
  late DeviceCapture capture;

  setUp(() async {
    android = FakeAndroid();
    store = QuotingStore();
    controller = LedgerController(
      store: store,
      hints: hints,
      strategies: strategies,
      clock: () => at,
      newId: () => 'typed',
      parser: AlertParser(allowedSources: AlertParser.sources, newId: () => 'unused'),
    );
    await controller.load();
    capture = DeviceCapture(controller);
    await capture.start();
    android
      ..access = true
      ..connected = true
      ..chosen = {phonePe, paytm};
  });

  test('asks for waiting alerts, then for the status', () {
    expect(android.calls, ['ready', 'status']);
    expect(capture.status!.access, isFalse);
    expect(capture.status!.chosen, isEmpty);
  });

  test('records an alert with its time, app and opaque ID', () async {
    await android.deliver(paid, id: 'n7', source: paytm, title: 'Payment', at: at);
    final entry = controller.data.entries.single;
    expect((entry.id, entry.source), ('n7', EntrySource.alert));
    expect(entry.paymentPlatform, PaymentPlatform.paytm);
    expect(entry.amountPaise, 12000);
    expect(entry.at.isAtSameMomentAs(at), isTrue);
  });

  const bankReceipt = 'MIRA FERN has sent ₹73 to your bank account FICTIONAL BANK-9876';

  test('PhonePe title and body save one settled receipt with zero spending', () async {
    await android.deliver(bankReceipt, source: phonePe, title: 'Money received', at: at);
    await controller.load();
    final item = controller.ledger.all.single;
    final entry = item.entry;
    expect(entry.paymentPlatform, PaymentPlatform.phonePe);
    expect(entry.merchant, 'Mira Fern');
    expect(entry.amountPaise, 7300);
    expect(entry.direction, PaymentDirection.incoming);
    expect(entry.status, EntryStatus.settled);
    expect(entry.kind, EntryKind.income);
    expect(entry.reference, isNull);
    expect(entry.conflicting, isFalse);
    expect(item.state, EntryState.notSpending);
    expect(item.review, isNull);
    expect(item.contributionPaise, 0);
    expect(controller.data.unreadAlerts, 0);
    final saved = (await store.load()).toJson().toString().toLowerCase();
    for (final part in ['fictional', 'bank', '9876', 'has sent', 'money received']) {
      expect(saved, isNot(contains(part)));
    }
  });

  group('Kotak811', () {
    const title = '₹73.00 paid to MIRA FERN';
    const body = 'Amount debited from XX1234. Check out details.';
    Future<void> debit({String id = 'k1', DateTime? when}) =>
        android.deliver(body, title: title, id: id, source: kotak811, at: when ?? at);

    test('adds nothing until it is switched on, and then one payment', () async {
      await debit();
      expect(controller.data.entries, isEmpty);
      await capture.choose(kotak811, on: true);
      await debit();
      final item = controller.ledger.all.single;
      expect((item.entry.amountPaise, item.entry.merchant), (7300, 'Mira Fern'));
      expect(item.state, EntryState.held, reason: 'the person says what it was for');
      expect(controller.data.unreadAlerts, 0);
      final saved = (await store.load()).toJson().toString();
      for (final part in ['1234', 'debited', 'Check out']) {
        expect(saved, isNot(contains(part)));
      }
      expect((item.entry.alertSource, item.entry.paidVia), (kotak811, 'Unknown'));
      await controller.clarifyKind(item.entry.id, EntryKind.expense);
      expect(controller.ledger.all.single.contributionPaise, 7300);
    });

    test('delivered twice is one payment, and posted again later is asked about', () async {
      android.chosen.add(kotak811);
      await debit();
      await debit();
      expect(controller.data.entries, hasLength(1));
      await controller.clarifyKind('k1', EntryKind.expense);
      await debit(when: at.add(const Duration(seconds: 20)));
      final again = controller.ledger.all.singleWhere((r) => r.entry.id != 'k1');
      expect((again.review, again.relatedId), (ReviewReason.possibleDuplicate, 'k1'));
      expect(controller.ledger.all.fold(0, (sum, r) => sum + r.contributionPaise), 7300);
    });

    test('and the UPI app that paid are never both counted', () async {
      android.chosen.addAll([googlePay, kotak811]);
      await android.deliver('You paid ₹73.00 to FERN STALL', source: googlePay, id: 'g1', at: at);
      await debit(when: at.add(const Duration(seconds: 5)));
      int spent() => controller.ledger.all.fold(0, (sum, r) => sum + r.contributionPaise);
      ResolvedEntry fromBank() => controller.ledger.all.singleWhere((r) => r.entry.id == 'k1');
      expect(spent(), 7300);
      expect(fromBank().review, ReviewReason.possibleDuplicate);
      expect(fromBank().relatedId, 'g1');
      await controller.decideDuplicate('k1', DuplicateDecision.duplicate);
      expect((fromBank().state, spent()), (EntryState.duplicate, 7300));
      await controller.decideDuplicate('k1', DuplicateDecision.separate);
      await controller.clarifyKind('k1', EntryKind.expense);
      expect(spent(), 14600, reason: 'only once the person says they are two payments');
    });

    test('stays the reporter after a restart, an update, a correction and Undo', () async {
      android.chosen.add(kotak811);
      await android.deliver('₹73 payment to FERN STALL is pending', source: kotak811, at: at);
      await android.deliver(
        '₹73 paid to FERN STALL',
        source: kotak811,
        at: at.add(const Duration(minutes: 1)),
      );
      await controller.load();
      Entry entry() => controller.data.entries.single;
      expect((entry().status, entry().alertSource), (EntryStatus.settled, kotak811));
      await controller.editEntry('n1', paidVia: (platform: PaymentPlatform.bhim, app: null));
      await controller.load();
      expect((entry().paidVia, entry().alertSource), ('BHIM', kotak811));
      await controller.editEntry('n1', merchant: 'Chai');
      await controller.undo();
      expect((entry().merchant, entry().alertSource), ('Fern Stall', kotak811));
      expect(controller.ledger.reportersOf('n1'), {kotak811});
    });

    for (final bankFirst in [true, false]) {
      test('and a UPI app with one reference are one payment, bank first $bankFirst', () async {
        android.chosen.addAll([googlePay, kotak811]);
        Future<void> bank() => android.deliver(
          '₹73.00 paid to FERN STALL. UPI Ref 720000000009',
          source: kotak811,
          id: 'k1',
          at: at.add(Duration(seconds: bankFirst ? 0 : 5)),
        );
        Future<void> app() => android.deliver(
          'You paid ₹73.00 to FERN STALL. UPI Ref 720000000009',
          source: googlePay,
          id: 'g1',
          at: at.add(Duration(seconds: bankFirst ? 5 : 0)),
        );
        await (bankFirst ? bank() : app());
        await (bankFirst ? app() : bank());
        final counted = controller.ledger.all.singleWhere((r) => r.contributionPaise != 0);
        expect(counted.contributionPaise, 7300);
        expect(counted.entry.paidVia, 'Google Pay', reason: 'the app that paid said so itself');
        expect(controller.ledger.reportersOf(counted.entry.id), {kotak811, googlePay});
      });
    }

    test('adverts add neither a payment nor a miss', () async {
      android.chosen.add(kotak811);
      await android.deliver(
        'Get ₹5,00,000 credited to your account in minutes.',
        title: 'Pre-approved loan',
        source: kotak811,
        at: at,
      );
      expect(controller.data.entries, isEmpty);
      expect(controller.data.unreadAlerts, 0);
    });
  });

  test('a marketing alert with a price records neither a payment nor a miss', () async {
    await android.deliver(
      'Movie tickets starting at ₹73. Book today!',
      title: 'Weekend picks',
      at: at,
    );
    expect(controller.data.entries, isEmpty);
    expect(controller.data.unreadAlerts, 0);
    expect(store.saving.isCompleted, isFalse);
  });

  test('fuel paid for in one alert is spending, in Travel, with nothing left to ask', () async {
    await android.deliver('₹500.00 paid to FERN PETROLEUM via UPI. UPI Ref 512345678901.', at: at);
    await controller.load();
    final item = controller.ledger.all.single;
    expect((item.state, item.contributionPaise), (EntryState.counted, 50000));
    expect((item.category, item.categoryFrom), (Category.travel, CategorySource.wordList));
    expect(item.review, isNull);
    await controller.chooseCategory('n1', Category.other);
    expect(controller.ledger['n1']!.category, Category.other);
    await controller.clarifyKind('n1', EntryKind.transfer);
    expect(controller.ledger['n1']!.contributionPaise, 0);
  });

  test('uses the title when it says what happened', () async {
    await android.deliver('Payment of ₹120 to SRI PRINT POINT', title: 'Failed', at: at);
    expect(controller.data.entries.single.status, EntryStatus.failed);
  });

  test('the same alert delivered again is one entry', () async {
    await android.deliver(paid, at: at);
    await android.deliver(paid, at: at.add(const Duration(minutes: 2)));
    expect(controller.data.entries, hasLength(1));
  });

  test('a notification used for a second payment makes a second entry', () async {
    await android.deliver(paid, at: at);
    await android.deliver('₹80 paid to TEA STALL. UPI Ref 512345678999', at: at);
    expect(controller.data.entries, hasLength(2));
  });

  const received = 'You received ₹73 from Mira Fern. UTR: 720000000001';
  const returned = 'You sent ₹73 back to Mira Fern. UPI Ref No. 720000000002';

  test('a bank receipt and a separate referenced return still split', () async {
    await android.deliver('$bankReceipt. UTR 720000000001', expanded: returned, at: at);
    expect(controller.data.entries.map((e) => (e.reference, e.direction)), [
      ('720000000001', PaymentDirection.incoming),
      ('720000000002', PaymentDirection.outgoing),
    ]);
    expect(controller.ledger.all.map((item) => item.state), everyElement(EntryState.notSpending));
  });

  for (final incomingFirst in [true, false]) {
    final first = incomingFirst ? received : returned;
    final second = incomingFirst ? returned : received;
    for (final together in [true, false]) {
      test('same slot, incoming first $incomingFirst, expanded pair $together', () async {
        final later = at.add(const Duration(seconds: 8));
        if (together) {
          await android.deliver(first, expanded: '$first\n$second', at: at);
        } else {
          await android.deliver(first, at: at);
          await android.deliver(second, at: later);
        }
        void checkPair() {
          final entries = controller.data.entries;
          expect(entries, hasLength(2));
          final byRef = {for (final e in entries) e.reference: e.kind};
          expect(byRef, {'720000000001': EntryKind.income, '720000000002': EntryKind.transfer});
          for (final item in controller.ledger.all) {
            expect(item.entry.merchant, 'Mira Fern');
            expect(item.state, EntryState.notSpending);
            expect(item.contributionPaise, 0);
          }
        }

        checkPair();
        await controller.load();
        await android.deliver(second, at: later);
        await android.deliver(first, at: later);
        checkPair();
      });
    }
  }

  test('mixed wording without independent records stays one unresolved event', () async {
    await android.deliver('₹73 sent and received. UTR 720000000003', at: at);
    final item = controller.ledger.all.single;
    expect(item.review, ReviewReason.conflictingDetails);
    expect(item.entry.merchant, unknownPayee);
    await controller.clarifyStatus(item.entry.id, EntryStatus.settled);
    expect(controller.ledger.all.single.review, ReviewReason.unclearType);
    expect(controller.ledger.all.single.contributionPaise, 0);
  });

  test('an older slot and a new slot with the same UTR share a decision', () async {
    await android.deliver('UPI transaction ₹73. UTR 720000000001', at: at);
    await android.deliver(received, id: 'n2', at: at.add(const Duration(seconds: 5)));
    expect(controller.ledger['n1']!.nonSpendingKind, EntryKind.income);
    expect(controller.ledger['n2']!.state, EntryState.merged);
    await controller.clarifyKind('n1', EntryKind.transfer);
    await controller.load();
    expect(controller.ledger['n1']!.nonSpendingKind, EntryKind.transfer);
    expect(controller.ledger['n2']!.state, EntryState.merged);
  });

  test('a partial expanded line cannot supply a second transaction', () async {
    await android.deliver(received, expanded: 'You sent ₹73', at: at);
    expect(controller.ledger.all.single.review, ReviewReason.conflictingDetails);
    expect(controller.ledger.all.single.contributionPaise, 0);
  });

  test('a refused or failed part prevents a pair of successes', () async {
    for (final title in ['OTP', 'Fraud warning', 'Payment request']) {
      await android.deliver(received, title: title, expanded: returned, at: at);
    }
    expect(controller.ledger.all, isEmpty);
    await android.deliver(received, title: 'Payment failed', expanded: returned, at: at);
    expect(controller.ledger.all.single.review, ReviewReason.conflictingDetails);
  });

  test('an update with the same reference and opposite direction stays held', () async {
    await android.deliver(received, at: at);
    await android.deliver('Sent ₹73 to Mira Fern. UPI Ref 720000000001', at: at);
    expect(controller.ledger.all.single.review, ReviewReason.conflictingDetails);
    await controller.clarifyKind('n1', EntryKind.transfer, confirmSuccess: true);
    await android.deliver(received, at: at);
    expect(controller.ledger.all.single.entry.userKind, EntryKind.transfer);
    expect(controller.ledger.all.single.contributionPaise, 0);
  });

  test('a one-time password and an app outside the list add nothing', () async {
    await android.deliver('482913 is your OTP to pay ₹120. Do not share it.', at: at);
    await android.deliver(paid, source: 'com.android.shell', at: at);
    expect(controller.data.entries, isEmpty);
    expect(controller.data.unreadAlerts, 0);
  });

  test('an alert that can’t be saved is refused without repeating what it said', () async {
    store.fail = true;
    await expectLater(
      android.deliver(paid, at: at),
      throwsA(
        isA<PlatformException>()
            .having((e) => e.code, 'code', 'not_saved')
            .having((e) => '${e.message}${e.details}', 'text', 'nullnull'),
      ),
    );
    store.fail = false;
    await android.deliver(paid, at: at);
    expect(controller.data.entries, hasLength(1));
  });

  test('refused titles and expanded text override a settled body', () async {
    for (final title in ['Payment request', 'Scheduled debit', 'OTP', 'Upcoming autopay']) {
      await android.deliver(paid, title: title, at: at);
    }
    await android.deliver(paid, expanded: 'Collect request', at: at);
    expect(controller.data.entries, isEmpty);
    expect(controller.data.unreadAlerts, 0);
  });

  test('failed title or pending expanded text blocks settled accounting', () async {
    await android.deliver(paid, title: 'Payment failed', at: at);
    await android.deliver('₹40 paid to TEA STALL.', id: 'n2', expanded: 'Payment pending', at: at);
    expect(controller.ledger.all, hasLength(2));
    for (final item in controller.ledger.all) {
      expect(item.review, ReviewReason.conflictingDetails);
      expect(item.contributionPaise, 0);
    }
  });

  test('revocation while waiting behind another write prevents storage', () async {
    store.gate = Completer<void>();
    final manual = controller.addExpense(merchant: 'Tea Stall', amountPaise: 4000, at: at);
    await store.saving.future;
    final waiting = android.deliver(paid, at: at);
    await Future<void>.delayed(Duration.zero);
    expect(android.calls, isNot(contains('valid')));
    android.access = false;
    store.gate!.complete();
    await manual;
    await waiting;
    expect(android.calls.last, 'valid');
    expect((await store.load()).entries.single.source, EntrySource.manual);
  });

  test('erase waits for a save and rejects an old attempt even after re-enabling', () async {
    store.gate = Completer<void>();
    final saving = android.deliver(paid, at: at);
    await store.saving.future;
    final erase = capture.forget(eraseLedger: true);
    store.gate!.complete();
    await saving;
    await erase;
    await capture.choose(phonePe, on: true);
    await android.deliver(paid, at: at, staleAttempt: 1);
    expect((await store.load()).entries, isEmpty);
    await android.deliver(paid, at: at);
    expect((await store.load()).entries, hasLength(1));
  });

  test('failed preferences preserve ledger and retry works without status', () async {
    await android.deliver(paid, at: at);
    android.canForget = false;
    await expectLater(capture.forget(eraseLedger: true), throwsA(isA<CaptureEraseFailed>()));
    expect((await store.load()).entries, hasLength(1));
    android
      ..canForget = true
      ..statusAvailable = false;
    await capture.forget(eraseLedger: true);
    expect((await store.load()).entries, isEmpty);
    expect(capture.status, isNull);
  });

  test('writes queued before an erase, or made during it, are refused', () async {
    store.gate = Completer<void>();
    final running = controller.addExpense(merchant: 'Tea Stall', amountPaise: 4000, at: at);
    await store.saving.future;
    final typed = expectLater(
      controller.addExpense(merchant: 'Fruit Cart', amountPaise: 6000, at: at),
      throwsStateError,
    );
    final read = expectLater(
      android.deliver(paid, at: at),
      throwsA(isA<PlatformException>().having((e) => e.code, 'code', 'not_saved')),
    );
    await Future<void>.delayed(Duration.zero);

    final erase = capture.forget(eraseLedger: true);
    await expectLater(controller.setAiEnabled(true), throwsStateError);
    store.gate!.complete();
    await Future.wait([running, typed, read, erase]);
    expect((await store.load()).toJson(), const LedgerData().toJson());
  });

  test('an undo offered before an erase can’t bring the goal back', () async {
    await controller.setGoal(const SavingsGoal(name: 'Goa trip', targetPaise: 1200000));
    await controller.setGoal(null);
    final undo = controller.undo;
    final forgotten = Completer<void>();
    android.forgetGate = forgotten.future;
    final erase = capture.forget(eraseLedger: true);
    await expectLater(undo(), throwsStateError, reason: 'the erase has already begun');
    forgotten.complete();
    await erase;
    await undo();
    expect(controller.data.goal, isNull);
    expect((await store.load()).toJson(), const LedgerData().toJson());
  });

  test('a status from before forgetting is ignored when it arrives late', () async {
    final status = Completer<void>();
    final forgotten = Completer<void>();
    android
      ..statusGate = status.future
      ..forgetGate = forgotten.future;
    final slow = capture.refresh();
    final forget = capture.forget();
    status.complete();
    await slow;
    expect(capture.status, isNull, reason: 'the reply still lists the old apps');
    forgotten.complete();
    await forget;
    expect(capture.status!.chosen, isEmpty);
  });

  test('a choice from before forgetting is ignored when its reply arrives late', () async {
    final reply = Completer<void>();
    android.sourceGate = reply.future;
    final slow = capture.choose(phonePe, on: true);
    await capture.forget();
    // The fake builds its reply now, so like a stale one it lists PhonePe.
    reply.complete();
    await slow;
    expect(capture.status!.chosen, isEmpty);
  });

  test('choosing, pausing and forgetting update the status', () async {
    final changes = <CaptureStatus>[];
    capture.addListener(() {
      if (!capture.busy && capture.status != null) changes.add(capture.status!);
    });
    await capture.choose(phonePe, on: true);
    await capture.choose(paytm, on: true);
    await capture.choose(phonePe, on: false);
    expect(capture.status!.chosen, {paytm});
    await capture.setPaused(true);
    expect(capture.status!.paused, isTrue);
    await capture.forget();
    expect(capture.status!.chosen, isEmpty);
    expect(capture.status!.paused, isFalse);
    expect(changes, hasLength(5));
  });

  test('asks again when Android says something changed', () async {
    android
      ..access = true
      ..connected = true;
    await android.tellChanged();
    expect(capture.status!.connected, isTrue);
  });
}
