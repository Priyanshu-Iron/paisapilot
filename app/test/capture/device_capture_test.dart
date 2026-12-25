import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/capture/device_capture.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/entry.dart';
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
      clock: () => at,
      newId: () => 'typed',
      parser: AlertParser(
        allowedSources: AlertParser.platforms.keys.toSet(),
        newId: () => 'unused',
      ),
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

  test('choosing, pausing and forgetting update the status', () async {
    var changes = 0;
    capture.addListener(() => changes++);
    await capture.choose(phonePe, on: true);
    await capture.choose(paytm, on: true);
    await capture.choose(phonePe, on: false);
    expect(capture.status!.chosen, {paytm});
    await capture.setPaused(true);
    expect(capture.status!.paused, isTrue);
    await capture.forget();
    expect(capture.status!.chosen, isEmpty);
    expect(capture.status!.paused, isFalse);
    expect(changes, 5);
  });

  test('asks again when Android says something changed', () async {
    android
      ..access = true
      ..connected = true;
    await android.tellChanged();
    expect(capture.status!.connected, isTrue);
  });
}
