import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/assistant/classify_client.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/data/encrypted_ledger_store.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/payment_app.dart';

import '../shared.dart';

final now = DateTime.parse('2026-11-22T19:00:00+05:30');
final kotak = PaymentApp.of('com.example.kotak', 'Kotak Bank')!;
final hdfc = PaymentApp.of('com.example.hdfc', 'HDFC Bank')!;

void main() {
  late List<http.Request> requests;
  var ids = 0;

  LedgerController open(LedgerStore store) => LedgerController(
    store: store,
    hints: hints,
    strategies: strategies,
    clock: () => now,
    newId: () => 'id-${++ids}',
    parser: AlertParser(
      allowedSources: AlertParser.platforms.keys.toSet(),
      newId: () => 'alert-${++ids}',
    ),
    ai: ClassifyClient(
      Uri.parse('https://gateway.example'),
      catalog: hints,
      MockClient((request) async {
        requests.add(request);
        return http.Response(
          '{"category":"other","reason":"likely_purpose","needs_review":false}',
          200,
        );
      }),
    ),
  );

  late MemoryLedgerStore store;
  late LedgerController controller;
  setUp(() async {
    requests = [];
    ids = 0;
    store = MemoryLedgerStore();
    controller = open(store);
    await controller.load();
  });

  List<String> saved() => [for (final app in controller.data.paymentApps) app.name];

  Future<String> pay({
    PaymentPlatform platform = PaymentPlatform.otherUpi,
    String? paymentApp = 'Kotak Bank',
  }) async {
    await controller.addExpense(
      merchant: 'Example',
      amountPaise: 12000,
      at: now,
      paymentPlatform: platform,
      paymentApp: paymentApp,
    );
    return controller.data.entries.last.id;
  }

  group('picked apps', () {
    test('are added once, take a new name and can be removed', () async {
      await controller.usePaymentApp(kotak, on: true);
      await controller.usePaymentApp(hdfc, on: true);
      await controller.usePaymentApp(kotak, on: true);
      expect(saved(), ['HDFC Bank', 'Kotak Bank']);
      await controller.usePaymentApp(PaymentApp.of(kotak.package, 'Kotak')!, on: true);
      expect(saved(), ['HDFC Bank', 'Kotak']);
      await controller.usePaymentApp(kotak, on: false);
      await controller.usePaymentApp(kotak, on: false);
      expect(saved(), ['HDFC Bank']);
    });

    test('survive an encrypted close and reopen, and leave nothing readable', () async {
      final dir = Directory.systemTemp.createTempSync('paisapilot_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/ledger.db');
      final vault = FakeKeyVault();
      final encrypted = EncryptedLedgerStore(file: file, vault: vault);
      controller = open(encrypted);
      await controller.usePaymentApp(kotak, on: true);
      final id = await pay();
      await encrypted.close();

      final bytes = latin1.decode(file.readAsBytesSync());
      for (final word in ['Kotak', 'com.example.kotak', 'payment_app']) {
        expect(bytes, isNot(contains(word)));
      }

      final reopened = EncryptedLedgerStore(file: file, vault: vault);
      addTearDown(reopened.close);
      controller = open(reopened);
      await controller.load();
      expect(saved(), ['Kotak Bank']);
      expect(controller.data.paymentApps.single.package, kotak.package);
      expect(controller.ledger[id]!.entry.paidVia, 'Kotak Bank');
    });

    test('a ledger from before they existed opens with none', () {
      final older = const LedgerData().toJson()..remove('payment_apps');
      expect(LedgerData.fromJson(older).paymentApps, isEmpty);
    });

    test('damaged ones are skipped without losing the ledger', () {
      final opened = LedgerData.fromJson({
        'payment_apps': [
          null,
          'com.example.kotak',
          {'package': 'com.example.kotak'},
          {'package': 'nope', 'name': 'Nope'},
          kotak.toJson(),
        ],
        'ai_enabled': true,
      });
      expect(opened.paymentApps.single.name, 'Kotak Bank');
      expect(opened.aiEnabled, isTrue);
      expect(LedgerData.fromJson({'payment_apps': 'nope'}).paymentApps, isEmpty);
    });

    test('erasing everything removes them', () async {
      await controller.usePaymentApp(kotak, on: true);
      await controller.eraseAll();
      expect(controller.data.paymentApps, isEmpty);
      expect((await store.load()).paymentApps, isEmpty);
    });

    test('a pick that races with an erase never reaches the new ledger', () async {
      // Asked for just before the erase, and still waiting its turn when that starts.
      final before = expectLater(controller.usePaymentApp(kotak, on: true), throwsStateError);
      final androidAnswers = Completer<void>();
      final erased = controller.eraseAll(clearCapture: () => androidAnswers.future);
      final during = expectLater(controller.usePaymentApp(hdfc, on: true), throwsStateError);
      androidAnswers.complete();
      await erased;
      await before;
      await during;
      expect(controller.data.paymentApps, isEmpty);
      expect((await store.load()).paymentApps, isEmpty);

      await controller.usePaymentApp(hdfc, on: true);
      expect(saved(), ['HDFC Bank'], reason: 'the new ledger takes picks of its own');
    });

    test('picking one leaves an earlier decision undoable', () async {
      await pay();
      await controller.usePaymentApp(kotak, on: true);
      await controller.undo();
      expect(controller.data.entries, isEmpty);
      expect(saved(), ['Kotak Bank']);
    });

    test('picking a bank app does not let its alerts be read', () async {
      await controller.usePaymentApp(kotak, on: true);
      for (final text in [
        '₹120.00 paid to SRI PRINT POINT via UPI. UPI Ref 512345678901.',
        '482913 is your OTP to pay ₹120. Do not share it.',
        '₹120 का भुगतान SRI PRINT POINT को किया गया।',
      ]) {
        final read = await controller.captureAlert(
          source: kotak.package,
          texts: [text],
          receivedAt: now,
        );
        expect(read, isNull);
      }
      expect(controller.data.entries, isEmpty);
      expect(controller.data.unreadAlerts, 0);
    });
  });

  group('a payment made with one', () {
    test('keeps its name after the app is removed from the list', () async {
      await controller.usePaymentApp(kotak, on: true);
      final id = await pay();
      await controller.usePaymentApp(kotak, on: false);
      expect(controller.ledger[id]!.entry.paidVia, 'Kotak Bank');
    });

    test('keeps its name through a category, undo and a restart', () async {
      final id = await pay();
      await controller.chooseCategory(id, Category.food);
      expect(controller.ledger[id]!.entry.paidVia, 'Kotak Bank');
      await controller.undo();
      expect(controller.ledger[id]!.entry.paidVia, 'Kotak Bank');
      final again = open(store);
      await again.load();
      expect(again.ledger[id]!.entry.paidVia, 'Kotak Bank');
      expect(again.ledger[id]!.entry.source, EntrySource.manual);
    });

    test('has its name cleaned, and only keeps one for Other UPI', () async {
      final cleaned = await pay(paymentApp: ' Kotak\n\u202EBank ');
      expect(controller.ledger[cleaned]!.entry.paidVia, 'Kotak Bank');
      final blank = await pay(paymentApp: ' \n ');
      expect(controller.ledger[blank]!.entry.paidVia, 'Other UPI');
      final paytm = await pay(platform: PaymentPlatform.paytm);
      expect(controller.ledger[paytm]!.entry.paymentApp, isNull);
      expect(controller.ledger[paytm]!.entry.paidVia, 'Paytm');
    });
  });

  group('two records of one payment', () {
    Entry record(String id, PaymentPlatform platform, [String? paymentApp]) => Entry(
      id: id,
      source: EntrySource.import,
      at: now.add(Duration(minutes: id.length)),
      merchant: 'Example',
      amountPaise: 12000,
      kind: EntryKind.expense,
      status: EntryStatus.settled,
      reference: '512345678901',
      paymentPlatform: platform,
      paymentApp: paymentApp,
    );

    test('take the platform and the app name from the same record', () {
      Entry combined(Entry first, Entry second) =>
          Ledger.resolve([first, second], rules: const {}, hints: hints)[first.id]!.entry;

      final bank = record('bb', PaymentPlatform.otherUpi, 'Kotak Bank');
      expect(combined(record('a', PaymentPlatform.unknown), bank).paidVia, 'Kotak Bank');
      expect(combined(record('a', PaymentPlatform.paytm), bank).paidVia, 'Paytm');
      expect(combined(record('a', PaymentPlatform.otherUpi), bank).paidVia, 'Other UPI');
    });

    test('are reconciled the same way', () {
      final bank = record('a', PaymentPlatform.otherUpi, 'Kotak Bank');
      final unknown = record('a', PaymentPlatform.unknown);
      final paytm = record('a', PaymentPlatform.paytm);
      expect(reconcile(unknown, bank).paidVia, 'Kotak Bank');
      expect(reconcile(bank, unknown).paidVia, 'Kotak Bank');
      expect(reconcile(bank, paytm).paidVia, 'Kotak Bank');
      expect(reconcile(paytm, bank).paidVia, 'Paytm');
    });
  });

  test('app names and packages never reach Sarvam', () async {
    // One of the apps is named after a word that is on the list of things to send.
    final word = PaymentApp.of('com.example.print', 'print')!;
    await controller.setAiEnabled(true);
    for (final app in [kotak, hdfc, word]) {
      await controller.usePaymentApp(app, on: true);
    }
    final id = await pay();
    expect(requests, isEmpty);
    for (final app in [kotak, hdfc]) {
      expect(controller.previewFor(id, [app.name]), isNull);
      expect(controller.previewFor(id, [app.package]), isNull);
      expect(controller.previewFor(id, ['books', app.name]), isNull);
    }

    final preview = controller.previewFor(id, ['books'])!;
    await controller.usePaymentApp(hdfc, on: false);
    await controller.send(preview);
    final sent = requests.single;
    expect(sent.body, '{"hints":["books"]}');
    expect(sent.headers.keys.toSet(), {'content-type'});
    final everything = '${sent.url} ${sent.headers} ${sent.body}'.toLowerCase();
    for (final private in ['kotak', 'hdfc', 'com.example', 'print', 'payment_app']) {
      expect(everything, isNot(contains(private)));
    }
  });
}
