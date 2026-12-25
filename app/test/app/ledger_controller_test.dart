import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/assistant/classify_client.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/savings.dart';

import '../shared.dart';

const source = 'com.example.pay';
const printAlert = '₹120.00 paid to SRI PRINT POINT via UPI. UPI Ref 512345678901.';
final now = DateTime.parse(canonicalWeek['now'] as String);

class Harness {
  Harness({this.reply, LedgerStore? store}) : store = store ?? MemoryLedgerStore(canonical());

  static LedgerData canonical() =>
      LedgerData(entries: maps(canonicalWeek['entries']).map(Entry.fromJson).toList());

  final LedgerStore store;
  Future<http.Response> Function(http.Request)? reply;
  final requests = <http.Request>[];
  var _ids = 0;

  late final controller = LedgerController(
    store: store,
    hints: hints,
    clock: () => now,
    newId: () => 'new-${++_ids}',
    parser: AlertParser(allowedSources: const {source}, newId: () => 'alert-${++_ids}'),
    ai: ClassifyClient(
      Uri.parse('https://gateway.example'),
      MockClient((request) {
        requests.add(request);
        return (reply ?? answer('education'))(request);
      }),
    ),
  );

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

  Future<String> addPrintShop() async {
    final result = await controller.captureAlert(source: source, text: printAlert, receivedAt: now);
    return result!.id;
  }
}

void main() {
  late Harness h;
  setUp(() async {
    h = Harness();
    await h.controller.load();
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
      await h.controller.captureAlert(
        source: source,
        text: '₹30 paid to SRI PRINT POINT. UPI Ref 512345678999',
        receivedAt: now.subtract(const Duration(hours: 2)),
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
      final sent = await h.controller.captureAlert(
        source: source,
        text: 'You sent ₹400 to ASHA. UPI Ref 512345678907',
        receivedAt: now,
      );
      expect(h.week.netPaise, 178800);
      await h.controller.clarifyKind(sent!.id, EntryKind.expense);
      expect(h.week.netPaise, 218800);
    });

    test('an expense typed by hand is added and can be undone', () async {
      await h.controller.addExpense(merchant: ' Tea  Stall ', amountPaise: 2000, at: now);
      expect(h.week.byCategory[Category.food], 92000);
      await h.controller.undo();
      expect(h.week.netPaise, 178800);
    });

    test('ignored alerts leave the ledger alone', () async {
      final before = jsonEncode(h.controller.data.toJson());
      expect(
        await h.controller.captureAlert(
          source: source,
          text: '482913 is your OTP to pay ₹120',
          receivedAt: now,
        ),
        isNull,
      );
      expect(
        await h.controller.captureAlert(source: 'com.chat', text: printAlert, receivedAt: now),
        isNull,
      );
      expect(jsonEncode(h.controller.data.toJson()), before);
    });
  });

  group('asking Sarvam', () {
    test('is off until the person turns it on', () async {
      final id = await h.addPrintShop();
      expect(h.controller.previewFor(id), isNull);
      await h.controller.setAiEnabled(true);
      expect(h.controller.previewFor(id)!.body, '{"hints":["print"]}');
    });

    test('nothing is sent by capturing, previewing, deciding or declining', () async {
      await h.controller.setAiEnabled(true);
      final id = await h.addPrintShop();
      h.controller.previewFor(id);
      await h.controller.chooseCategory(id, Category.education, remember: true);
      await h.controller.undo();
      await h.controller.decideDuplicate('N1', DuplicateDecision.separate);
      expect(h.requests, isEmpty);
    });

    test('an approval sends the previewed text once and only suggests', () async {
      await h.controller.setAiEnabled(true);
      final id = await h.addPrintShop();
      final preview = h.controller.previewFor(id)!;
      final outcome = await h.controller.send(preview);
      expect(h.requests.single.body, preview.body);
      expect((outcome as AiSuggestion).category, Category.education);
      expect(h.week.byCategory[Category.uncategorised], 12000, reason: 'not applied yet');
      expect(h.controller.ledger[id]!.review, ReviewReason.uncategorised);
    });

    test('one approval cannot be reused', () async {
      await h.controller.setAiEnabled(true);
      final preview = h.controller.previewFor(await h.addPrintShop())!;
      await h.controller.send(preview);
      await expectLater(h.controller.send(preview), throwsStateError);
      expect(h.requests, hasLength(1));
    });

    test('an approval lapses when AI is turned off or the entry is settled', () async {
      await h.controller.setAiEnabled(true);
      final id = await h.addPrintShop();
      final beforeOff = h.controller.previewFor(id)!;
      await h.controller.setAiEnabled(false);
      await expectLater(h.controller.send(beforeOff), throwsStateError);

      await h.controller.setAiEnabled(true);
      final beforeChoice = h.controller.previewFor(id)!;
      await h.controller.chooseCategory(id, Category.other);
      await expectLater(h.controller.send(beforeChoice), throwsStateError);
      expect(h.requests, isEmpty);
    });

    test('a late answer is dropped if the person decided meanwhile', () async {
      final gate = Completer<http.Response>();
      h.reply = (_) => gate.future;
      await h.controller.setAiEnabled(true);
      final id = await h.addPrintShop();
      final pending = h.controller.send(h.controller.previewFor(id)!);
      await h.controller.chooseCategory(id, Category.other);
      gate.complete(await Harness.answer('education')(http.Request('POST', Uri())));
      expect(await pending, isA<AiStale>());
      expect(h.week.byCategory[Category.other], 12000);
    });

    test('unsure and failed answers leave the entry waiting for the person', () async {
      await h.controller.setAiEnabled(true);
      final id = await h.addPrintShop();
      h.reply = Harness.answer('shopping', review: true);
      expect(await h.controller.send(h.controller.previewFor(id)!), isA<AiUnsure>());
      h.reply = (_) async => throw http.ClientException('offline');
      expect(await h.controller.send(h.controller.previewFor(id)!), isA<AiFailed>());
      expect(h.controller.ledger[id]!.review, ReviewReason.uncategorised);
      expect(h.week.netPaise, 190800);
    });

    test('is not offered when there is no safe word or nothing to categorise', () async {
      await h.controller.setAiEnabled(true);
      final named = await h.controller.captureAlert(
        source: source,
        text: '₹90 paid to ASHA RAO. UPI Ref 512345678920',
        receivedAt: now,
      );
      expect(h.controller.previewFor(named!.id), isNull);
      expect(h.controller.previewFor('N1'), isNull, reason: 'a duplicate check is a local matter');
      expect(h.controller.previewFor('M1'), isNull);
    });
  });

  group('saving', () {
    test('decisions, rules, plan and settings survive a restart', () async {
      final id = await h.addPrintShop();
      await h.controller.chooseCategory(id, Category.education, remember: true);
      await h.controller.setPlan(suggestWhatIfs(h.controller.ledger, now: now).first);
      await h.controller.setAiEnabled(true);

      final again = Harness(store: h.store);
      await again.controller.load();
      expect(jsonEncode(again.controller.data.toJson()), jsonEncode(h.controller.data.toJson()));
      expect(again.controller.data.plan!.projectedPaise, 20000);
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

  @override
  Future<void> save(LedgerData data) async {
    if (fail) throw Exception('disk full');
    await super.save(data);
  }
}
