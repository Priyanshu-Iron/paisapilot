import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/assistant/classify_client.dart';
import 'package:paisapilot/assistant/strategy_client.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/capture/table_reader.dart';
import 'package:paisapilot/data/encrypted_ledger_store.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/matching.dart';

import '../connected.dart';
import '../shared.dart';

const source = 'com.example.pay';
const printAlert = '₹120.00 paid to SRI PRINT POINT via UPI. UPI Ref 512345678901.';
const pendingAlert = '₹120 payment to SRI PRINT POINT is pending.';
const failedAlert = 'Payment of ₹120 to SRI PRINT POINT failed.';
const hindiAlert = '₹120 का भुगतान SRI PRINT POINT को किया गया। Ref 512345678901';
final now = DateTime.parse(canonicalWeek['now'] as String);

class Harness {
  Harness({this.reply, LedgerStore? store}) : store = store ?? MemoryLedgerStore(canonical());

  static LedgerData canonical() =>
      LedgerData(entries: maps(canonicalWeek['entries']).map(Entry.fromJson).toList());

  final LedgerStore store;
  Future<http.Response> Function(http.Request)? reply;
  final requests = <http.Request>[];
  var _ids = 0;

  late final _client = MockClient((request) {
    // Checking a code has its own tests.
    if (request.url.path == '/v1/status') {
      return Future.value(http.Response('{"assistant":"ready"}', 200));
    }
    requests.add(request);
    return (reply ?? answer('education'))(request);
  });

  late final controller = LedgerController(
    store: store,
    hints: hints,
    strategies: strategies,
    clock: () => now,
    newId: () => 'new-${++_ids}',
    parser: AlertParser(
      allowedSources: const {source, 'net.one97.paytm'},
      newId: () => 'alert-${++_ids}',
    ),
    assistant: connection(_client),
  );

  static Future<http.Response> strategy(http.Request _) async =>
      http.Response(jsonEncode(maps(strategyContract['valid_results']).first['body']), 200);

  static Future<http.Response> Function(http.Request) answer(
    String category, {
    bool review = false,
  }) =>
      (_) async => http.Response(
        jsonEncode({
          'category': category,
          'reason': review ? 'ambiguous' : 'likely_purpose',
          'needs_review': review,
        }),
        200,
      );

  Summary get week => controller.ledger.summary(Period.week(now));

  Future<Entry?> capture(String text, {String? id, DateTime? at}) =>
      controller.captureAlert(source: source, texts: [text], receivedAt: at ?? now, deliveryId: id);

  Future<String> addPrintShop() async => (await capture(printAlert))!.id;
}

void main() {
  late Harness h;
  setUp(() async {
    h = Harness();
    await h.controller.load();
  });

  group('statement reconciliation', () {
    final at = DateTime.parse('2026-11-21T10:00:00+05:30');
    const header = 'Date,Description,Debit,Credit,UTR\n';
    const debit = '21/11/2026,SRI PRINT POINT,120,,512345678901\n';
    const credit = '22/11/2026,SRI PRINT POINT,,120,512345678901\n';
    Future<List<FoundRow>> rows(String lines) async {
      final table =
          await readTable(utf8.encode('$header$lines'), now: now, batch: 'test') as TableRead;
      return [
        for (final (c, match) in matchCandidates(table.payments, h.controller.ledger))
          (found: c, match: match, add: match is NewPayment),
      ];
    }

    test('a late alert invalidates a statement preview even while the writes are queued', () async {
      final before = h.week.netPaise;
      final snapshot = h.controller.ledger;
      final found = await rows(debit);
      final alert = h.capture(printAlert, id: 'slot', at: at);
      final save = h.controller.addFound(found, comparedWith: snapshot);
      await expectLater(save, throwsStateError);
      await alert;
      await h.controller.chooseCategory('slot', Category.other);
      final retry = await rows(debit);
      expect(retry.single.add, isFalse);
      await h.controller.addFound(retry, comparedWith: h.controller.ledger);
      await h.controller.load();
      expect(h.controller.ledger['slot']!.category, Category.other);
      expect(h.week.netPaise, before + 12000);
      expect(h.controller.ledger.all.where((r) => r.entry.batch == 'test'), isEmpty);
    });

    test('card bill debits and payment acknowledgments in a statement are transfers', () async {
      final before = h.week.netPaise;
      final found = await rows(
        '21/11/2026,CREDIT CARD BILL PAYMENT,500,,512345678902\n'
        '22/11/2026,CARD REPAYMENT,,500,512345678903\n',
      );
      await h.controller.addFound(found);
      expect(h.week.netPaise, before);
      expect(found.map((r) => r.found.kind), everyElement(EntryKind.transfer));
      expect(directionOf(found.last.found.toEntry('ack')), PaymentDirection.incoming);
    });

    test('a debit and credit with one reference survive import and reimport', () async {
      final before = h.week.netPaise;
      for (var i = 0; i < 2; i++) {
        final found = await rows('$credit$debit');
        expect(found.map((r) => r.add), [i == 0, i == 0]);
        await h.controller.addFound(found);
        await h.controller.load();
        expect(h.controller.ledger.all.where((r) => r.entry.batch == 'test').map((r) => r.state), [
          EntryState.counted,
          // Asks whether it's a refund, and changes no total until then.
          EntryState.held,
        ]);
        expect(h.week.netPaise, before + 12000);
      }
    });

    test('a statement credit keeps the earlier alert debit counted', () async {
      final before = h.week.netPaise;
      await h.capture(printAlert, id: 'slot', at: at);
      await h.controller.addFound(await rows('$debit$credit'));
      expect(h.week.netPaise, before + 12000);
      expect(h.controller.ledger['slot']!.state, EntryState.counted);
    });

    test('undo removes the import but keeps the subsequent payment alert', () async {
      final before = h.week.netPaise;
      await h.capture('$pendingAlert UPI Ref 512345678901', id: 'slot', at: at);
      await h.controller.addFound(await rows('$debit$credit'));
      final undo = h.controller.undo;
      final updated = at.add(const Duration(seconds: 3));
      await h.controller.captureAlert(
        source: source,
        texts: [printAlert],
        receivedAt: updated,
        deliveryId: 'slot',
        mayBeReused: true,
      );
      expect(h.controller.ledger['slot']!.entry.alsoFrom, {EntrySource.statement});
      await undo();
      await h.controller.load();
      final entry = h.controller.ledger['slot']!.entry;
      expect(entry.status, EntryStatus.settled);
      expect(entry.updatedAt, updated);
      expect(entry.alsoFrom, isEmpty);
      expect(h.controller.data.entries.where((e) => e.batch == 'test'), isEmpty);
      expect(h.week.netPaise, before + 12000);
    });

    test('undo without independent confirmation restores the pending alert', () async {
      await h.capture('$pendingAlert UPI Ref 512345678901', id: 'slot', at: at);
      await h.controller.addFound(await rows(debit));
      expect(h.controller.ledger['slot']!.state, EntryState.counted);
      await h.controller.undo();
      expect(h.controller.ledger['slot']!.state, EntryState.pending);
    });

    test('a failed alert write leaves the import undo snapshot unchanged', () async {
      final store = FailingStore();
      h = Harness(store: store);
      await h.capture('$pendingAlert UPI Ref 512345678901', id: 'slot', at: at);
      await h.controller.addFound(await rows(debit));
      final undo = h.controller.undo;
      store.fail = true;
      await expectLater(
        h.capture(printAlert, id: 'slot', at: at.add(const Duration(seconds: 1))),
        throwsException,
      );
      store.fail = false;
      await undo();
      expect(h.controller.ledger['slot']!.state, EntryState.pending);
    });

    test('reimport keeps a corrected amount on the same statement line', () async {
      await h.controller.addFound(await rows(debit));
      final id = h.controller.data.entries.last.id;
      await h.controller.editEntry(id, amountPaise: 16000);
      await h.controller.addFound(await rows(debit));
      expect(h.controller.ledger[id]!.contributionPaise, 16000);
      expect(h.controller.data.entries.where((e) => e.batch == 'test'), hasLength(1));
    });

    test('conflicting amounts on one reference wait for review, also after reimport', () async {
      final before = h.week.netPaise;
      await h.capture(printAlert, id: 'slot', at: at);
      final statement = debit.replaceFirst('120,', '1200,');
      for (var i = 0; i < 2; i++) {
        final found = await rows(statement);
        expect(found.single.match, isA<SamePayment>());
        await h.controller.addFound(found);
        await h.controller.load();
        expect(h.controller.ledger['slot']!.review, ReviewReason.conflictingDetails);
        expect(
          h.controller.data.entries.where((e) => e.batch == 'test').single.amountPaise,
          120000,
        );
        expect(h.week.netPaise, before);
      }
      await expectLater(
        h.controller.clarifyKind(
          'slot',
          EntryKind.expense,
          confirmSuccess: true,
          confirmedAmount: 1,
        ),
        throwsStateError,
      );
      Future<void> confirm() => h.controller.clarifyKind(
        'slot',
        EntryKind.expense,
        confirmSuccess: true,
        confirmedAmount: 120000,
      );
      await confirm();
      expect(h.week.netPaise, before + 120000);
      await h.controller.undo();
      expect(h.controller.ledger['slot']!.review, ReviewReason.conflictingDetails);
      await confirm();
      await h.capture(printAlert, id: 'slot', at: at.add(const Duration(seconds: 30)));
      await h.controller.addFound(await rows(statement));
      final saved = LedgerData.fromJson(
        jsonDecode(jsonEncode(h.controller.data.toJson())) as Map<String, dynamic>,
      );
      final again = Harness(store: MemoryLedgerStore(saved));
      await again.controller.load();
      expect(again.week.netPaise, before + 120000);
      expect(again.controller.ledger['slot']!.entry.recordedAmountPaise, 12000);
      expect(again.controller.ledger.recordedAmounts('slot').keys, [12000, 120000]);
    });
  });

  group('capture, clarify, recompute', () {
    test('an unknown purchase counts once, then moves when confirmed, then undoes', () async {
      final id = await h.addPrintShop();
      expect(h.week.netPaise, 190800);
      expect(h.week.byCategory[Category.uncategorised], 12000);
      expect(h.controller.ledger[id]!.review, ReviewReason.uncategorised);

      await h.controller.chooseCategory(id, Category.education);
      expect(h.week.netPaise, 190800);
      expect(h.week.byCategory[Category.education], 12000);
      expect(h.week.byCategory, isNot(contains(Category.uncategorised)));
      expect(h.controller.ledger[id]!.review, isNull);

      await h.controller.undo();
      expect(h.week.byCategory[Category.uncategorised], 12000);
      expect(h.controller.ledger[id]!.review, ReviewReason.uncategorised);
      expect(h.controller.canUndo, isFalse);
    });

    test('remembering a merchant is optional, stays local and is undone with the choice', () async {
      final id = await h.addPrintShop();
      await h.controller.chooseCategory(id, Category.education);
      expect(h.controller.data.rules, isEmpty);

      await h.controller.chooseCategory(id, Category.education, remember: true);
      expect(h.controller.data.rules, {'sri print point': Category.education});
      await h.capture(
        '₹30 paid to SRI PRINT POINT. UPI Ref 512345678999',
        at: now.subtract(const Duration(hours: 2)),
      );
      expect(h.week.byCategory[Category.education], 15000);
      expect(h.requests, isEmpty);
    });

    test('undoing a remembered choice restores the earlier rule', () async {
      final id = await h.addPrintShop();
      await h.controller.chooseCategory(id, Category.education, remember: true);
      await h.controller.chooseCategory(id, Category.other, remember: true);
      await h.controller.undo();
      expect(h.controller.data.rules, {'sri print point': Category.education});
    });

    test('duplicate decisions change the total and can be undone', () async {
      await h.controller.decideDuplicate('N1', DuplicateDecision.separate);
      expect(h.week.netPaise, 203800);
      await h.controller.undo();
      expect(h.week.netPaise, 178800);
      await h.controller.decideDuplicate('N1', DuplicateDecision.duplicate);
      expect(h.week.netPaise, 178800);
      expect(h.controller.ledger.needsReview, isEmpty);
    });

    test('undo keeps entries that arrived after the decision', () async {
      await h.controller.decideDuplicate('N1', DuplicateDecision.separate);
      final id = await h.addPrintShop();
      await h.controller.undo();
      expect(h.controller.ledger[id], isNotNull);
      expect(h.week.netPaise, 190800);
    });

    test('an unclear payment counts only after the person says it was a purchase', () async {
      final sent = await h.capture('You sent ₹400 to ASHA. UPI Ref 512345678907');
      expect(h.week.netPaise, 178800);
      await h.controller.clarifyKind(sent!.id, EntryKind.expense);
      expect(h.week.netPaise, 218800);
    });

    test(
      'correcting a return changes only that payment, survives storage and can be undone',
      () async {
        const sent = 'You paid ₹73 to Mira Fern. UTR 720000000010';
        const received = 'Received ₹73 from Mira Fern. UTR 720000000011';
        final a = (await h.capture(sent, id: 'same'))!;
        final b = (await h.capture(received, id: 'same'))!;
        expect(a.id, isNot(b.id));
        expect(h.controller.ledger[a.id]!.review, ReviewReason.unclearType);
        await h.controller.clarifyKind(a.id, EntryKind.transfer);
        expect(h.week.netPaise, 178800);
        await h.controller.clarifyKind(a.id, EntryKind.expense);
        expect(h.week.netPaise, 186100);
        await h.capture(sent, id: 'same');
        await h.controller.undo();
        expect(h.week.netPaise, 178800);
        await h.controller.clarifyKind(a.id, EntryKind.income);
        final json = jsonDecode(jsonEncode(h.controller.data.toJson())) as Map<String, dynamic>;
        final again = Harness(store: MemoryLedgerStore(LedgerData.fromJson(json)));
        await again.controller.load();
        expect(again.controller.ledger[a.id]!.entry.userKind, EntryKind.income);
        expect(again.controller.ledger[a.id]!.entry.direction, PaymentDirection.outgoing);
        expect(again.controller.ledger[b.id]!.entry.userKind, isNull);
        expect(again.week.netPaise, 178800);
        expect(h.requests, isEmpty);
      },
    );

    test('an expense typed by hand is added and can be undone', () async {
      await h.controller.addExpense(merchant: ' Tea  Stall ', amountPaise: 2000, at: now);
      expect(h.week.byCategory[Category.food], 92000);
      await h.controller.undo();
      expect(h.week.netPaise, 178800);
    });

    test('ignored alerts leave the ledger alone', () async {
      final before = jsonEncode(h.controller.data.toJson());
      expect(await h.capture('482913 is your OTP to pay ₹120'), isNull);
      expect(
        await h.controller.captureAlert(source: 'com.chat', texts: [printAlert], receivedAt: now),
        isNull,
      );
      expect(jsonEncode(h.controller.data.toJson()), before);
    });
  });

  group('before the ledger is open', () {
    test('an alert before load keeps the stored ledger', () async {
      final early = Harness();
      final captured = early.capture(printAlert);
      await early.controller.load();
      await captured;
      expect(early.controller.data.entries, hasLength(12));
      expect((await early.store.load()).entries, hasLength(12));
      expect(early.week.netPaise, 190800);
    });

    test('a setting changed before load keeps the stored ledger', () async {
      final early = Harness();
      final changed = early.controller.setAiEnabled(true);
      await early.controller.load();
      await changed;
      final stored = await early.store.load();
      expect(stored.entries, hasLength(11));
      expect(stored.aiEnabled, isTrue);
    });

    test('a locked ledger refuses alerts', () async {
      final dir = Directory.systemTemp.createTempSync('paisapilot_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/ledger.db');
      final vault = FakeKeyVault();
      final first = EncryptedLedgerStore(file: file, vault: vault);
      await first.save(Harness.canonical());
      await first.close();
      final before = file.readAsBytesSync();
      vault.key = null;

      final locked = Harness(
        store: EncryptedLedgerStore(file: file, vault: vault),
      );
      final isLocked = throwsA(isA<LedgerLocked>());
      await expectLater(locked.capture(printAlert, id: 'd1'), isLocked);
      await expectLater(locked.controller.load(), isLocked);
      await expectLater(locked.capture(printAlert, id: 'd1'), isLocked);
      await expectLater(locked.capture(hindiAlert, id: 'd2'), isLocked);
      await expectLater(locked.controller.setAiEnabled(true), isLocked);
      expect(file.readAsBytesSync(), before);
      expect(vault.key, isNull);
      expect(locked.controller.data.entries, isEmpty);

      await locked.controller.eraseAll();
      await locked.capture(printAlert, id: 'd1');
      expect(locked.controller.data.entries, hasLength(1), reason: 'erasing starts a new ledger');
    });

    test('an alert that failed to save can be delivered again', () async {
      final store = FailingStore()..failLoad = true;
      final retried = Harness(store: store);
      await expectLater(retried.capture(printAlert, id: 'd1'), throwsException);
      store.failLoad = false;
      store.fail = true;
      await expectLater(retried.capture(printAlert, id: 'd1'), throwsException);
      store.fail = false;
      await retried.capture(printAlert, id: 'd1');
      expect(retried.controller.data.entries, hasLength(12));
    });
  });

  group('one alert delivered more than once', () {
    test('one notification updated from pending to paid is one entry', () async {
      final start = now.subtract(const Duration(minutes: 5));
      await h.capture(pendingAlert, id: 'd1', at: start);
      expect(h.week.netPaise, 178800);
      final paid = await h.capture(printAlert, id: 'd1');
      expect(h.controller.data.entries, hasLength(12));
      final resolved = h.controller.ledger[paid!.id]!;
      expect(resolved.contributionPaise, 12000);
      expect(resolved.entry.reference, '512345678901', reason: 'the update filled the gap');
      expect(resolved.entry.at, start, reason: 'the payment keeps its time');
    });

    test('an update fills in a payee, type and status that were missing', () async {
      await h.capture('UPI transaction of ₹120', id: 'd1');
      final paid = await h.capture(printAlert, id: 'd1');
      expect(paid!.merchant, 'Sri Print Point');
      expect(h.controller.ledger[paid.id]!.contributionPaise, 12000);
    });

    test('a late pending update does not undo a payment', () async {
      await h.capture(printAlert, id: 'd1');
      final late = await h.capture(pendingAlert, id: 'd1');
      expect(late!.status, EntryStatus.settled);
      expect(h.controller.ledger[late.id]!.contributionPaise, 12000);
    });

    test('a late pending update does not reopen a failed payment', () async {
      await h.capture(failedAlert, id: 'd1');
      final late = await h.capture(pendingAlert, id: 'd1');
      expect(late!.status, EntryStatus.failed);
      expect(h.controller.ledger[late.id]!.state, EntryState.failed);
    });

    test('an update keeps the chosen category', () async {
      final first = await h.capture(pendingAlert, id: 'd1');
      await h.controller.chooseCategory(first!.id, Category.education);
      final paid = await h.capture(printAlert, id: 'd1');
      expect(h.controller.ledger[paid!.id]!.category, Category.education);
      expect(h.week.byCategory[Category.education], 12000);
    });

    test('undoing a choice keeps what a later update said', () async {
      final first = await h.capture(pendingAlert, id: 'd1');
      await h.controller.chooseCategory(first!.id, Category.education);
      await h.capture(printAlert, id: 'd1');
      await h.controller.undo();
      final entry = h.controller.ledger[first.id]!.entry;
      expect(entry.userCategory, isNull);
      expect(entry.status, EntryStatus.settled);
      expect(h.week.byCategory[Category.uncategorised], 12000);
    });

    test('the same alert again changes nothing and writes nothing', () async {
      final store = FailingStore();
      final repeated = Harness(store: store);
      final first = await repeated.capture(printAlert, id: 'd1');
      await repeated.capture(hindiAlert, id: 'd2');
      final before = jsonEncode(repeated.controller.data.toJson());
      store.fail = true;
      final again = await repeated.capture(printAlert, id: 'd1');
      expect(again!.id, first!.id);
      await repeated.capture(hindiAlert, id: 'd2');
      expect(jsonEncode(repeated.controller.data.toJson()), before);
    });

    test('copies that arrive together make one entry', () async {
      await Future.wait([
        h.capture(printAlert, id: 'd1'),
        h.capture(pendingAlert, id: 'd1'),
        h.capture(printAlert, id: 'd1'),
      ]);
      expect(h.controller.data.entries, hasLength(12));
      expect(h.week.netPaise, 190800);
    });

    test('a copy delivered after a restart is still recognised', () async {
      await h.capture(printAlert, id: 'd1');
      final again = Harness(store: h.store);
      await again.capture(printAlert, id: 'd1');
      expect(again.controller.data.entries, hasLength(12));
    });

    test('different deliveries stay separate payments', () async {
      await h.capture(printAlert, id: 'd1');
      await h.capture('₹120 paid to SRI PRINT POINT. UPI Ref 512345678999', id: 'd2');
      expect(h.week.netPaise, 202800);
    });

    test('the final amount replaces a pending one, once the person agrees', () async {
      await h.capture('₹500 payment to GULMOHAR METRO is pending.', id: 'd1');
      final paid = await h.capture('₹450 paid to GULMOHAR METRO.', id: 'd1');
      expect(paid!.amountPaise, 45000);
      expect(h.controller.ledger[paid.id]!.review, ReviewReason.conflictingDetails);
      await h.controller.clarifyStatus(paid.id, EntryStatus.settled);
      expect(h.week.netPaise, 178800);
      await h.controller.clarifyKind(paid.id, EntryKind.expense);
      expect(h.week.netPaise, 178800 + 45000);
    });

    const disagreements = {
      'outcome': failedAlert,
      'amount': '₹80 paid to SRI PRINT POINT. UPI Ref 512345678901',
      'reference': '₹120 paid to SRI PRINT POINT. UPI Ref 512345678999',
      'type': 'Refund of ₹120 from SRI PRINT POINT credited. UPI Ref 512345678901',
    };
    disagreements.forEach((detail, update) {
      test('an update with a different $detail waits for the person', () async {
        final id = (await h.capture(printAlert, id: 'd1'))!.id;
        await h.capture(update, id: 'd1');
        await h.capture(printAlert, id: 'd1');
        final again = Harness(store: h.store);
        await again.controller.load();
        for (final c in [h.controller, again.controller]) {
          expect(c.data.entries, hasLength(12));
          expect(c.ledger[id]!.review, ReviewReason.conflictingDetails);
          expect(c.ledger[id]!.contributionPaise, 0);
        }

        await h.controller.clarifyStatus(id, EntryStatus.settled);
        expect(h.controller.ledger[id]!.review, ReviewReason.unclearType);
        expect(h.controller.ledger[id]!.contributionPaise, 0);
        await h.controller.clarifyKind(id, EntryKind.expense);
        await h.capture(update, id: 'd1');
        expect(h.controller.ledger[id]!.contributionPaise, 12000, reason: 'the person decided');
      });
    });
  });

  group('alerts that can’t be read', () {
    test('an unreadable Hindi payment alert is counted, not guessed', () async {
      expect(await h.capture(hindiAlert, id: 'd1'), isNull);
      expect(h.controller.data.unreadAlerts, 1);
      expect(h.controller.data.entries, hasLength(11));
      expect(h.week.netPaise, 178800);
    });

    test('are counted once each, however often they are delivered', () async {
      await h.capture(hindiAlert, id: 'd1');
      await h.capture(hindiAlert, id: 'd1');
      final again = Harness(store: h.store);
      await again.capture(hindiAlert, id: 'd1');
      expect(again.controller.data.unreadAlerts, 1);
      await again.capture(hindiAlert, id: 'd2');
      await again.capture(hindiAlert);
      await again.capture(hindiAlert);
      expect(again.controller.data.unreadAlerts, 4, reason: 'no ID means no way to match them');
    });

    test('leave none of their text behind', () async {
      await h.capture(hindiAlert, id: 'd1');
      final stored = jsonEncode((await h.store.load()).toJson());
      for (final part in ['भुगतान', 'SRI PRINT', 'Sri Print', '512345678901', '12000']) {
        expect(stored, isNot(contains(part)));
      }
    });

    test('a one-time password is not counted as unread', () async {
      await h.capture('482913 is your OTP to pay ₹120. Do not share it.', id: 'd1');
      await h.controller.captureAlert(
        source: source,
        texts: ['₹120 के भुगतान के लिए 482913', 'OTP ₹120 के भुगतान के लिए 482913'],
        receivedAt: now,
        deliveryId: 'd2',
      );
      expect(h.controller.data.unreadAlerts, 0);
      expect(h.controller.data.entries, hasLength(11));
    });

    test('an app that was not chosen is never counted', () async {
      await h.controller.captureAlert(source: 'com.chat', texts: [hindiAlert], receivedAt: now);
      expect(h.controller.data.unreadAlerts, 0);
    });

    test('an alert that becomes readable is no longer counted', () async {
      await h.capture(hindiAlert, id: 'd1');
      await h.capture(printAlert, id: 'd1');
      expect(h.controller.data.unreadAlerts, 0);
      expect(h.week.netPaise, 190800);
    });

    test('an unreadable update to a recorded payment is not a missed payment', () async {
      await h.capture(printAlert, id: 'd1');
      await h.capture(hindiAlert, id: 'd1');
      expect(h.controller.data.unreadAlerts, 0);
      expect(h.week.netPaise, 190800);
    });

    test('an unreadable update to a pending payment is counted until it can be read', () async {
      await h.capture(pendingAlert, id: 'd1');
      await h.capture('₹120 paid to SRI PRINT POINT: ₹20 wallet, ₹100 bank', id: 'd1');
      expect(h.controller.data.unreadAlerts, 1);
      await h.capture('$pendingAlert UPI Ref 512345678901', id: 'd1');
      expect(h.controller.data.unreadAlerts, 1, reason: 'still not known to be paid');
      await h.capture(printAlert, id: 'd1');
      expect(h.controller.data.unreadAlerts, 0);
      expect(h.week.netPaise, 190800);
    });

    test('do not stop an earlier decision from being undone', () async {
      await h.controller.decideDuplicate('N1', DuplicateDecision.separate);
      await h.capture(hindiAlert, id: 'd1');
      await h.controller.undo();
      expect(h.week.netPaise, 178800);
      expect(h.controller.data.unreadAlerts, 1);
    });
  });

  group('alerts with a title and a body', () {
    Future<Entry?> captureAll(List<String> texts) =>
        h.controller.captureAlert(source: source, texts: texts, receivedAt: now);

    test('disagreeing amounts cannot settle', () async {
      final e = await captureAll(['₹120 paid to SRI PRINT POINT', '₹80 paid to TEA STALL']);
      expect(e, isNull);
      expect(h.controller.data.unreadAlerts, 1);
      expect(h.week.netPaise, 178800);
    });

    test('the title is used when the body has no amount', () async {
      final e = await captureAll(['to SRI PRINT POINT', '₹120 paid to SRI PRINT POINT']);
      expect(e!.amountPaise, 12000);
      expect(h.controller.data.unreadAlerts, 0);
    });

    test('a refund named only in the title is a refund, not income', () async {
      final e = await captureAll([
        '₹20 credited to your account',
        'Refund from BANYAN BASKET ₹20 credited to your account',
      ]);
      expect(e!.kind, EntryKind.refund);
      expect(e.status, EntryStatus.settled);
      // Both Banyan Basket purchases could cover this amount.
      expect(h.controller.ledger[e.id]!.review, ReviewReason.unmatchedRefund);
      expect(h.week.netPaise, 178800);
    });

    test('a refund named only in the title credits a unique purchase', () async {
      final e = await captureAll([
        '₹20 credited to your account',
        'Refund from KADAM CANTEEN ₹20 credited to your account',
      ]);
      expect(e!.kind, EntryKind.refund);
      expect(h.week.netPaise, 176800);
    });

    test('a failure named only in the title is a failure', () async {
      final e = await captureAll([
        'Payment of ₹120 to SRI PRINT POINT',
        'Failed Payment of ₹120 to SRI PRINT POINT',
      ]);
      expect(e!.status, EntryStatus.failed);
    });

    test('another amount in the body does not replace the one that was paid', () async {
      final e = await captureAll([
        'You have ₹192 left in your wallet',
        '₹1,808 paid to BANYAN BASKET You have ₹192 left in your wallet',
      ]);
      expect(e, isNull);
      expect(h.controller.data.entries, hasLength(11));
      expect(h.controller.data.unreadAlerts, 1);
    });

    test('a one-time password named only in the title is ignored', () async {
      final e = await captureAll([
        '482913 to pay ₹120 to SRI PRINT POINT',
        'OTP 482913 to pay ₹120 to SRI PRINT POINT',
      ]);
      expect(e, isNull);
      expect(h.controller.data.entries, hasLength(11));
      expect(h.controller.data.unreadAlerts, 0);
    });

    test('one unreadable alert is counted once, not once per text', () async {
      expect(await captureAll([hindiAlert, 'भुगतान $hindiAlert']), isNull);
      expect(h.controller.data.unreadAlerts, 1);
    });
  });

  group('a notification that an app may use again', () {
    const paid = '₹120 paid to SRI PRINT POINT.';

    Future<Entry?> notify(String text, {Harness? on, int minute = 0}) =>
        (on ?? h).controller.captureAlert(
          source: source,
          texts: [text],
          receivedAt: now.subtract(Duration(minutes: 60 - minute)),
          deliveryId: 'n1',
          mayBeReused: true,
        );

    const nextPayments = {
      'its own reference': (
        '$paid UPI Ref 512345678901',
        '₹80 paid to SRI PRINT POINT. UPI Ref 512345678999',
      ),
      'another shop and amount': (paid, '₹80 paid to TEA STALL.'),
    };
    nextPayments.forEach((detail, alerts) {
      test('counts a next payment with $detail on its own', () async {
        final first = await notify(alerts.$1);
        final second = await notify(alerts.$2, minute: 1);
        expect(second!.id, isNot(first!.id));
        expect(h.controller.data.entries, hasLength(13));
        expect(h.week.netPaise, 178800 + 12000 + 8000);
      });
    });

    const unclear = {
      'only the amount is different': ('₹80 paid to SRI PRINT POINT.', 1),
      'only the shop is different': ('₹120 paid to TEA STALL.', 1),
      'the same details come back later': (paid, 50),
    };
    unclear.forEach((when, next) {
      test('keeps the first payment and asks if there were two when $when', () async {
        final first = await notify(paid);
        final second = await notify(next.$1, minute: next.$2);
        expect(h.controller.data.entries, hasLength(13));
        final held = h.controller.ledger[second!.id]!;
        expect((held.review, held.relatedId), (ReviewReason.possibleDuplicate, first!.id));
        expect(h.week.netPaise, 178800 + 12000);

        await h.controller.decideDuplicate(second.id, DuplicateDecision.duplicate);
        expect(h.week.netPaise, 178800 + 12000);
        await h.controller.decideDuplicate(second.id, DuplicateDecision.separate);
        expect(h.week.netPaise, 178800 + 12000 + second.amountPaise);
      });
    });

    test('keeps each independent close payment for review without a sliding window', () async {
      final first = await notify(paid);
      for (final minute in [5, 13]) {
        final candidate = await notify(paid, minute: minute);
        final held = h.controller.ledger[candidate!.id]!;
        expect(held.review, ReviewReason.possibleDuplicate);
        expect(held.contributionPaise, 0);
      }
      expect(h.controller.data.entries, hasLength(14));
      expect(h.week.netPaise, 178800 + 12000);
      expect(isSoonAfter(first!, first.at.subtract(const Duration(seconds: 1))), isFalse);
      final again = Harness(store: h.store);
      await notify(paid, on: again);
      await notify(paid, on: again, minute: 5);
      expect(again.controller.data.entries, hasLength(14));
      expect(again.week.netPaise, h.week.netPaise);
    });

    test('a replay of the original pending post cannot reopen the settled slot', () async {
      await notify(pendingAlert);
      await notify(printAlert, minute: 2);
      final again = Harness(store: h.store);
      await notify(pendingAlert, on: again);
      expect(again.controller.data.entries, hasLength(12));
      expect(again.week.netPaise, 190800);
    });

    test('a delayed final without a reference cannot consume a pending entry', () async {
      final pending = await notify(pendingAlert);
      final later = await notify(paid, minute: 30);
      expect(later!.id, isNot(pending!.id));
      expect(h.controller.ledger[later.id]!.review, ReviewReason.possibleDuplicate);
      expect(h.week.netPaise, 178800);
    });

    test('a repeated partial refund cannot spend the remaining refundable balance', () async {
      const refund = 'Refund of ₹20 from SRI PRINT POINT credited.';
      await h.capture(paid, id: 'buy', at: now.subtract(const Duration(hours: 2)));
      await notify(refund);
      final later = await notify(refund, minute: 45);
      expect(h.controller.ledger[later!.id]!.review, ReviewReason.possibleDuplicate);
      expect(h.week.netPaise, 178800 + 10000);
    });

    test('asks about every later copy, and counts only the first until told', () async {
      for (final minute in [0, 20, 40]) {
        await notify(paid, minute: minute);
      }
      expect(h.controller.data.entries, hasLength(14));
      expect(h.week.netPaise, 178800 + 12000);
    });

    test('reads an alert again without adding to it', () async {
      await notify('₹120 payment to SRI PRINT POINT is pending.');
      for (final minute in [30, 30, 55, 55]) {
        await notify(paid, minute: minute);
      }
      expect(
        h.controller.data.entries,
        hasLength(14),
        reason: 'pending and two distinct later posts',
      );
    });

    test('still asks after the ledger is saved and opened again', () async {
      await notify(paid);
      final later = await notify(paid, minute: 50);
      final saved = jsonDecode(jsonEncode(h.controller.data.toJson())) as Map<String, dynamic>;
      final again = Harness(store: MemoryLedgerStore(LedgerData.fromJson(saved)));
      await again.controller.load();
      expect(again.controller.ledger[later!.id]!.review, ReviewReason.possibleDuplicate);
      await notify(paid, on: again, minute: 50);
      expect(again.controller.data.entries, hasLength(13));
    });

    for (final rupees in [20, 100]) {
      test('a ₹100 purchase and ₹$rupees refund can share a slot and reference', () async {
        const purchase = '₹100 paid to TEST CAFE. Ref 123456789';
        final refund = 'Refund of ₹$rupees from TEST CAFE credited. Ref 123456789';
        await h.controller.load();
        final before = h.week.netPaise;
        final buy = (await notify(purchase))!;
        final credit = (await notify(refund, minute: 1))!;
        expect(credit.id, isNot(buy.id));
        expect(h.controller.ledger[credit.id]!.relatedId, buy.id);
        expect(h.week.netPaise - before, (100 - rupees) * 100);

        final again = Harness(store: h.store);
        await notify(purchase, on: again);
        expect((await notify(refund, minute: 10, on: again))!.id, credit.id);
        expect(again.week.netPaise, h.week.netPaise);
        expect(again.controller.data.entries, hasLength(13));
      });
    }

    test('negative payments and initiated refunds do not move totals', () async {
      await h.controller.load();
      final before = h.week.netPaise;
      final failed = await notify('₹100 could not be paid to TEST CAFE');
      expect(h.controller.ledger[failed!.id]!.state, EntryState.failed);
      await notify('₹100 paid to TEST CAFE. Ref 123456789', minute: 15);
      final refund = await notify('Refund initiated ₹40 from TEST CAFE. Ref 123456789', minute: 16);
      expect(h.controller.ledger[refund!.id]!.review, ReviewReason.unclearStatus);
      expect(h.week.netPaise - before, 10000);
      await notify('Refund of ₹40 from TEST CAFE credited. Ref 123456789', minute: 17);
      expect(h.week.netPaise - before, 6000);
    });

    const contradictions = {
      'outcome': failedAlert,
      'merchant': '₹120 paid to TEA STALL. UPI Ref 512345678901',
      'type': '₹120 received from SRI PRINT POINT. UPI Ref 512345678901',
    };
    contradictions.forEach((detail, update) {
      test('asks about one payment whose $detail changed', () async {
        final id = (await notify(printAlert))!.id;
        await notify(update, minute: 1);
        expect(h.controller.data.entries, hasLength(12));
        expect(h.controller.ledger[id]!.review, ReviewReason.conflictingDetails);
      });
    });

    test('asks when a pending amount changes at the same shop', () async {
      final id = (await notify('₹500 payment to GULMOHAR METRO is pending.'))!.id;
      final other = await notify('₹450 paid to GULMOHAR METRO.', minute: 1);
      expect(h.controller.data.entries, hasLength(13));
      expect(h.controller.ledger[id]!.state, EntryState.pending);
      expect(h.controller.ledger[other!.id]!.review, ReviewReason.possibleDuplicate);
    });

    test('sends an update to the newest payment, not the first', () async {
      await notify(paid);
      final pending = await notify('₹80 payment to TEA STALL is pending.', minute: 1);
      final settled = await notify('₹80 paid to TEA STALL. UPI Ref 512345678999', minute: 2);
      expect(settled!.id, pending!.id);
      expect(h.controller.data.entries, hasLength(13));
      expect(h.week.netPaise, 178800 + 12000 + 8000);
    });

    test('counts a payment like the first again once another came between them', () async {
      await notify(paid);
      await notify('₹80 paid to TEA STALL.', minute: 5);
      await notify(paid, minute: 30);
      expect(h.controller.data.entries, hasLength(14));
      expect(h.week.netPaise, 178800 + 12000 + 8000 + 12000);
    });

    test('recognises its newest payment after a restart', () async {
      await notify(paid);
      await notify('₹80 paid to TEA STALL.', minute: 1);
      final again = Harness(store: h.store);
      await notify('₹80 paid to TEA STALL.', on: again, minute: 1);
      expect(again.controller.data.entries, hasLength(13));
    });

    test('counts an unreadable update to its newest payment while that is pending', () async {
      await notify(paid);
      await notify('₹80 payment to TEA STALL is pending.', minute: 1);
      await notify(hindiAlert, minute: 2);
      expect(h.controller.data.unreadAlerts, 1);
      await notify('₹80 paid to TEA STALL.', minute: 3);
      expect(h.controller.data.unreadAlerts, 1, reason: 'a separate post does not explain it');
    });

    test('counts distinct unreadable posts even just after a finished payment', () async {
      await notify(paid);
      await notify(hindiAlert, minute: 1);
      expect(h.controller.data.unreadAlerts, 1);
      await notify(hindiAlert, minute: 50);
      await notify(hindiAlert, minute: 50);
      expect(h.controller.data.unreadAlerts, 2);
    });
  });

  group('asking Sarvam', () {
    test('is off until the person turns it on', () async {
      final id = await h.addPrintShop();
      expect(h.controller.previewFor(id, ['print']), isNull);
      await h.controller.setAiEnabled(true);
      expect(h.controller.previewFor(id, ['print'])!.body, '{"hints":["print"]}');
    });

    test('nothing is sent by capturing, previewing, deciding or declining', () async {
      await h.controller.setAiEnabled(true);
      final id = await h.addPrintShop();
      h.controller.previewFor(id, ['print']);
      await h.controller.chooseCategory(id, Category.education, remember: true);
      await h.controller.undo();
      await h.controller.decideDuplicate('N1', DuplicateDecision.separate);
      expect(h.requests, isEmpty);
    });

    test('merchant words never seed a preview and only explicit selections can leave', () async {
      await h.controller.setAiEnabled(true);
      await h.controller.addExpense(
        merchant: 'Mobile Repair Shop',
        amountPaise: 12345,
        at: now,
        paymentPlatform: PaymentPlatform.phonePe,
      );
      final id = h.controller.data.entries.last.id;
      expect(h.controller.ledger[id]!.review, ReviewReason.uncategorised);
      expect(h.controller.previewFor(id, []), isNull);
      expect(h.controller.previewFor(id, ['Mobile Repair Shop']), isNull);
      expect(h.controller.previewFor(id, ['shop', 'shop']), isNull);
      expect(h.requests, isEmpty);
      final chosen = ['print', 'xerox'];
      final preview = h.controller.previewFor(id, chosen)!;
      chosen.clear();
      expect(() => preview.hints.add('shop'), throwsUnsupportedError);
      expect(preview.body, '{"hints":["print","xerox"]}');
      await h.controller.send(preview);
      expect(h.requests.single.body, preview.body);
    });

    test('an approval sends the previewed text once and only suggests', () async {
      await h.controller.setAiEnabled(true);
      final id = await h.addPrintShop();
      final preview = h.controller.previewFor(id, ['print'])!;
      final outcome = await h.controller.send(preview);
      expect(h.requests.single.body, preview.body);
      expect((outcome as AiSuggestion).category, Category.education);
      expect(h.week.byCategory[Category.uncategorised], 12000, reason: 'not applied yet');
      expect(h.controller.ledger[id]!.review, ReviewReason.uncategorised);
    });

    test('one approval cannot be reused', () async {
      await h.controller.setAiEnabled(true);
      final preview = h.controller.previewFor(await h.addPrintShop(), ['print'])!;
      await h.controller.send(preview);
      await expectLater(h.controller.send(preview), throwsStateError);
      expect(h.requests, hasLength(1));
    });

    test('an approval lapses when AI is turned off or the entry is settled', () async {
      await h.controller.setAiEnabled(true);
      final id = await h.addPrintShop();
      final beforeOff = h.controller.previewFor(id, ['print'])!;
      await h.controller.setAiEnabled(false);
      await expectLater(h.controller.send(beforeOff), throwsStateError);

      await h.controller.setAiEnabled(true);
      final beforeChoice = h.controller.previewFor(id, ['print'])!;
      await h.controller.chooseCategory(id, Category.other);
      await expectLater(h.controller.send(beforeChoice), throwsStateError);
      expect(h.requests, isEmpty);
    });

    for (final change in [
      'off and on',
      'categorise and undo',
      'replace same ID',
      'reload',
      'erase and reuse ID',
    ]) {
      test('stale preview and pending reply expire permanently after $change', () async {
        final started = Completer<void>();
        final gate = Completer<http.Response>();
        h.reply = (_) {
          started.complete();
          return gate.future;
        };
        final c = h.controller;
        await c.setAiEnabled(true);
        final id = (await h.capture('Purchase: ₹120 paid to EXAMPLE.', id: 'same'))!.id;
        final before = c.previewFor(id, ['print'])!;
        final pending = c.send(c.previewFor(id, ['repair'])!);
        await started.future;
        switch (change) {
          case 'off and on':
            await c.setAiEnabled(false);
            await c.setAiEnabled(true);
          case 'categorise and undo':
            await c.chooseCategory(id, Category.other);
            await c.undo();
          case 'replace same ID':
            await h.capture('Purchase: ₹120 paid to EXAMPLE. Ref 123456789', id: id);
          case 'reload':
            await c.load();
          case 'erase and reuse ID':
            await c.eraseAll();
            expect(await c.connectAssistant(accessCode), isNull, reason: 'erasing disconnects');
            await c.setAiEnabled(true);
            await h.capture('Purchase: ₹120 paid to EXAMPLE.', id: id);
        }
        expect(c.previewFor(id, ['print']), isNotNull);
        await expectLater(c.send(before), throwsStateError);
        gate.complete(await Harness.answer('education')(h.requests.single));
        expect(await pending, isA<AiStale>());
        expect(c.ledger[id]!.review, ReviewReason.uncategorised);
        expect(c.ledger[id]!.entry.userCategory, isNull);
        expect(h.requests, hasLength(1));
      });
    }

    test('merging a known platform revises the payment without counting twice', () async {
      final c = h.controller;
      await c.setAiEnabled(true);
      final id = await h.addPrintShop();
      final preview = c.previewFor(id, ['print'])!;
      await c.captureAlert(
        source: 'net.one97.paytm',
        texts: [printAlert],
        receivedAt: now.add(const Duration(minutes: 1)),
        deliveryId: 'extra',
      );
      expect(c.ledger['extra']!.state, EntryState.merged);
      expect(c.ledger[id]!.entry.paymentPlatform, PaymentPlatform.paytm);
      expect(h.week.netPaise, 190800);
      await expectLater(c.send(preview), throwsStateError);
      expect(h.requests, isEmpty);
      await c.chooseCategory(id, Category.other);
      await c.undo();
      expect(c.ledger[id]!.entry.paymentPlatform, PaymentPlatform.paytm);
    });

    test('a queued opt-out blocks dispatch and another controller cannot reuse approval', () async {
      await h.controller.setAiEnabled(true);
      final id = await h.addPrintShop();
      final preview = h.controller.previewFor(id, ['repair'])!;
      final other = Harness(store: h.store);
      await other.controller.load();
      await expectLater(other.controller.send(preview), throwsStateError);
      final off = h.controller.setAiEnabled(false);
      await expectLater(h.controller.send(preview), throwsStateError);
      await off;
      expect(h.requests, isEmpty);
      expect(other.requests, isEmpty);
    });

    test('unrelated changes leave an approval valid', () async {
      await h.controller.setAiEnabled(true);
      final preview = h.controller.previewFor(await h.addPrintShop(), ['repair'])!;
      await h.controller.addExpense(merchant: 'Example', amountPaise: 1000, at: now);
      expect(await h.controller.send(preview), isA<AiSuggestion>());
    });

    test('a late answer is dropped if the person decided meanwhile', () async {
      final gate = Completer<http.Response>();
      h.reply = (_) => gate.future;
      await h.controller.setAiEnabled(true);
      final id = await h.addPrintShop();
      final pending = h.controller.send(h.controller.previewFor(id, ['print'])!);
      await h.controller.chooseCategory(id, Category.other);
      gate.complete(await Harness.answer('education')(http.Request('POST', Uri())));
      expect(await pending, isA<AiStale>());
      expect(h.week.byCategory[Category.other], 12000);
    });

    test('unsure and failed answers leave the entry waiting for the person', () async {
      await h.controller.setAiEnabled(true);
      final id = await h.addPrintShop();
      h.reply = Harness.answer('shopping', review: true);
      expect(await h.controller.send(h.controller.previewFor(id, ['print'])!), isA<AiUnsure>());
      h.reply = (_) async => throw http.ClientException('offline');
      expect(await h.controller.send(h.controller.previewFor(id, ['print'])!), isA<AiFailed>());
      expect(h.controller.ledger[id]!.review, ReviewReason.uncategorised);
      expect(h.week.netPaise, 190800);
    });

    test('only a counted uncategorised purchase can be previewed', () async {
      await h.controller.setAiEnabled(true);
      final named = await h.capture('₹90 paid to ASHA RAO. UPI Ref 512345678920');
      expect(h.controller.previewFor(named!.id, ['repair']), isNull);
      await h.controller.clarifyKind(named.id, EntryKind.expense);
      expect(h.controller.previewFor(named.id, ['repair']), isNotNull);
      expect(
        h.controller.previewFor('N1', ['repair']),
        isNull,
        reason: 'a duplicate check is a local matter',
      );
      expect(h.controller.previewFor('M1', ['repair']), isNull);
    });
  });

  group('asking for a strategy', () {
    final question = strategies.question(
      situation: 'cafe_visits',
      obstacle: 'habit',
      priority: 'keep_enjoying',
    )!;

    test('is impossible until the assistant is turned on', () {
      expect(h.controller.canAskStrategy, isFalse);
      expect(h.controller.previewStrategy(question), isNull);
    });

    test('sends the previewed codes once, whatever is in the ledger', () async {
      h.reply = Harness.strategy;
      final c = h.controller;
      await c.setAiEnabled(true);
      await c.addExpense(merchant: 'Private Café 9876', amountPaise: 98765, at: now);
      await c.keepPlace('Private Café 9876', on: true);
      expect(h.requests, isEmpty, reason: 'nothing is sent on its own');
      final before = jsonEncode(c.data.toJson());
      final preview = c.previewStrategy(question)!;
      expect(h.requests, isEmpty);
      expect(await c.sendStrategy(preview), isA<StrategyAnswer>());
      expect(h.requests.single.body, preview.body);
      expect(preview.body, jsonEncode(strategyContract['question']));
      expect(h.requests.single.url.query, isEmpty);
      expect(jsonEncode(c.data.toJson()), before);
      await expectLater(c.sendStrategy(preview), throwsStateError);
      expect(h.requests, hasLength(1));
    });

    test('an approval dies with the consent it was given under', () async {
      final c = h.controller;
      await c.setAiEnabled(true);
      final early = c.previewStrategy(question)!;
      await c.setAiEnabled(false);
      await expectLater(c.sendStrategy(early), throwsStateError);
      await c.setAiEnabled(true);
      await expectLater(c.sendStrategy(early), throwsStateError);
      final beforeErase = c.previewStrategy(question)!;
      await c.eraseAll();
      expect(c.canAskStrategy, isFalse);
      await expectLater(c.sendStrategy(beforeErase), throwsStateError);
      expect(h.requests, isEmpty);
    });

    test('an answer that arrives after opting out is dropped', () async {
      final slow = Completer<http.Response>();
      h.reply = (_) => slow.future;
      final c = h.controller;
      await c.setAiEnabled(true);
      final outcome = c.sendStrategy(c.previewStrategy(question)!);
      await pumpEventQueue();
      await c.setAiEnabled(false);
      slow.complete(await Harness.strategy(h.requests.single));
      expect(await outcome, isA<StrategyStale>());
    });
  });

  group('saving', () {
    test('Paid via survives a decision and undo without changing manual origin', () async {
      final c = h.controller;
      await c.addExpense(
        merchant: 'Example',
        amountPaise: 2200,
        at: now,
        paymentPlatform: PaymentPlatform.googlePay,
      );
      final id = c.data.entries.last.id;
      await c.chooseCategory(id, Category.other);
      expect(c.ledger[id]!.entry.paymentPlatform, PaymentPlatform.googlePay);
      await c.undo();
      final entry = c.ledger[id]!.entry;
      expect(entry.paymentPlatform, PaymentPlatform.googlePay);
      expect(entry.source, EntrySource.manual);
      expect(entry.userCategory, isNull);
    });

    test('decisions, rules and settings survive a restart', () async {
      final id = await h.addPrintShop();
      await h.controller.chooseCategory(id, Category.education, remember: true);
      await h.controller.markOneOff('F1', true);
      await h.controller.keepPlace('Neem Café', on: true);
      await h.controller.setAiEnabled(true);

      final again = Harness(store: h.store);
      await again.controller.load();
      expect(jsonEncode(again.controller.data.toJson()), jsonEncode(h.controller.data.toJson()));
      expect(again.controller.data.keepPlaces, {'Neem Café'});
      expect(again.controller.ledger['F1']!.oneOff, isTrue);
    });

    test('marking a one-off leaves every total alone and can be undone', () async {
      final c = h.controller;
      await c.markOneOff('M1', true);
      expect(c.ledger['M1']!.oneOff, isTrue);
      expect(h.week.netPaise, 178800);
      await c.undo();
      expect(c.ledger['M1']!.oneOff, isFalse);
      expect(c.ledger['M1']!.entry.userOneOff, isNull);
    });

    test('a failed save changes nothing on screen', () async {
      final store = FailingStore();
      final failing = Harness(store: store);
      await failing.controller.load();
      store.fail = true;
      await expectLater(
        failing.controller.decideDuplicate('N1', DuplicateDecision.separate),
        throwsA(isA<Exception>()),
      );
      expect(failing.week.netPaise, 178800);
      expect(failing.controller.canUndo, isFalse);
      store.fail = false;
      await failing.controller.decideDuplicate('N1', DuplicateDecision.separate);
      expect(failing.week.netPaise, 203800);
    });

    test('quick taps are applied one after another', () async {
      await Future.wait([
        h.controller.decideDuplicate('N1', DuplicateDecision.separate),
        h.controller.addExpense(merchant: 'Tea Stall', amountPaise: 2000, at: now),
      ]);
      expect(h.week.netPaise, 205800);
    });

    test('erase clears everything', () async {
      await h.controller.setAiEnabled(true);
      await h.controller.eraseAll();
      expect(h.controller.data.toJson(), const LedgerData().toJson());
      expect((await h.store.load()).entries, isEmpty);
      expect(h.controller.canUndo, isFalse);
    });

    test('an erase that stops halfway does not bring old entries back', () async {
      final store = FailingStore()..failErase = true;
      final erased = Harness(store: store);
      await erased.controller.load();
      await expectLater(erased.controller.eraseAll(), throwsException);
      await erased.capture(printAlert, id: 'd1');
      expect((await store.load()).entries, hasLength(1));
    });

    test('the stored ledger never contains the alert text', () async {
      await h.addPrintShop();
      final stored = jsonEncode((await h.store.load()).toJson());
      expect(stored, isNot(contains('paid to')));
      expect(stored, isNot(contains('via UPI')));
    });
  });
}

class FailingStore extends MemoryLedgerStore {
  FailingStore() : super(Harness.canonical());
  bool fail = false;
  bool failLoad = false;
  bool failErase = false;

  @override
  Future<LedgerData> load() async => failLoad ? throw Exception('storage busy') : super.load();

  @override
  Future<void> save(LedgerData data) async {
    if (fail) throw Exception('disk full');
    await super.save(data);
  }

  /// The file goes first, then the key. This stops in between.
  @override
  Future<void> erase() async {
    await super.erase();
    if (failErase) throw Exception('key not removed');
  }
}
