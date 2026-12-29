import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/assistant/capture_client.dart';
import 'package:paisapilot/assistant/gateway.dart';
import 'package:paisapilot/capture/extract_reader.dart';
import 'package:paisapilot/capture/waiting_files.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/ai_route.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/candidate.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/matching.dart';
import 'package:paisapilot/domain/media.dart';

import '../ai_doubles.dart';
import '../connected.dart';
import '../shared.dart';

final png = MediaFile.tryRead(Uint8List.fromList([...latin1.encode('\x89PNG\r\n\x1a\n'), 1]))!;
final taken = DateTime.parse('2026-12-26T21:00:00+05:30');

http.Response reading(List<Map<String, Object?>> rows, {double confidence = 1, String? app}) =>
    http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'result': {'source': app, 'rows': rows},
          'annotations': {
            'rows': [
              for (final _ in rows)
                {
                  'amount_inr': {'confidence': confidence, 'sources': <Object>[]},
                  'date': {'confidence': 1, 'sources': <Object>[]},
                },
            ],
          },
          'pages': 1,
        }),
      ),
      200,
    );

const tea = {
  'payee_name': 'Fern Tea',
  'amount_inr': 20,
  'direction': 'debit',
  'date': 'Today',
  'time': '09:05',
};

void main() {
  late FakeInternet internet;
  late WaitingFiles waiting;
  late LedgerController controller;
  var ids = 0;

  setUp(() async {
    internet = FakeInternet()
      ..instead = (_) async => reading([
        tea,
        {...tea, 'amount_inr': 30},
      ]);
    waiting = WaitingFiles(null, clock: () => taken, newId: () => 'f${++ids}');
    controller = LedgerController(
      store: MemoryLedgerStore(const LedgerData(aiEnabled: true)),
      hints: hints,
      strategies: strategies,
      clock: () => taken,
      newId: () => 'e${++ids}',
      assistant: internet.gateway(FakeCodeStore(accessCode)),
      ownKey: internet.ownKey(FakeCodeStore()),
      waiting: waiting,
    );
    await controller.load();
    await waiting.add([(file: png, takenAt: taken)]);
  });

  Future<List<Candidate>> read() async {
    final preview = controller.previewCapture(ExtractKind.history, waiting.files)!;
    return ((await controller.sendCapture(preview)) as CaptureAnswer<Reading>).value.candidates;
  }

  /// Ticks everything the way the screen does.
  List<FoundRow> all(List<Candidate> found) => [
    for (final (c, match) in matchCandidates(found, controller.ledger))
      (found: c, match: match, add: match is NewPayment || match is MaybeSame),
  ];

  test('a preview sends nothing, and an approval is used once', () async {
    final preview = controller.previewCapture(ExtractKind.history, waiting.files)!;
    expect(internet.sent, isEmpty);
    await controller.sendCapture(preview);
    expect(internet.sent, hasLength(1));
    await expectLater(controller.sendCapture(preview), throwsStateError);
    expect(internet.sent, hasLength(1));
  });

  test('the files are deleted once they have been read, and only then', () async {
    internet.instead = (_) async => http.Response('{"error":"busy"}', 429);
    final preview = controller.previewCapture(ExtractKind.history, waiting.files)!;
    final failed = await controller.sendCapture(preview) as CaptureFailed<Reading>;
    expect(failed.problem, AiProblem.limitReached);
    expect(waiting.files, hasLength(1));
    internet.instead = (_) async => reading([tea]);
    expect(await read(), hasLength(1));
    expect(waiting.files, isEmpty);
  });

  test('nothing is added until the person saves, and undo removes the whole batch', () async {
    await controller.addExpense(merchant: 'Bus', amountPaise: 1500, at: taken);
    final found = await read();
    expect(controller.data.entries, hasLength(1));
    await controller.addFound(all(found));
    expect(controller.data.entries, hasLength(3));
    expect(controller.data.entries.map((e) => e.batch).toSet(), {null, found.first.batch});
    await controller.undo();
    expect(controller.data.entries.single.merchant, 'Bus');
  });

  test(
    'Done on a payment that both the bank and the app reported doesn’t count it twice',
    () async {
      Entry alert(String id, String name, PaymentPlatform platform, String at) => Entry(
        id: id,
        source: EntrySource.alert,
        paymentPlatform: platform,
        at: DateTime.parse('2026-12-26T$at:00+05:30'),
        merchant: name,
        amountPaise: 2000,
        kind: EntryKind.expense,
        status: EntryStatus.settled,
      );
      controller = LedgerController(
        store: MemoryLedgerStore(
          LedgerData(
            aiEnabled: true,
            entries: [
              alert('bank', 'Ramesh Kirana', PaymentPlatform.unknown, '09:05'),
              alert('app', 'Fern Tea', PaymentPlatform.phonePe, '09:07'),
            ],
          ),
        ),
        hints: hints,
        strategies: strategies,
        clock: () => taken,
        newId: () => 'e${++ids}',
        assistant: internet.gateway(FakeCodeStore(accessCode)),
        waiting: waiting,
      );
      await controller.load();
      int spent() => controller.ledger.summary(Period.week(taken)).netPaise;
      expect(spent(), 2000);
      internet.instead = (_) async => reading([
        {...tea, 'payee_name': 'Ramesh Kirana'},
      ], app: 'PhonePe');
      final rows = all(await read());
      expect(rows.single.match, isA<SamePayment>());
      await controller.addFound(rows);
      expect(spent(), 2000);
      expect(controller.ledger.needsReview.map((r) => r.entry.id), ['app']);
    },
  );

  test('turning the assistant off ends an approval and drops an answer on its way', () async {
    final stale = controller.previewCapture(ExtractKind.history, waiting.files)!;
    await controller.setAiEnabled(false);
    expect(controller.previewCapture(ExtractKind.history, waiting.files), isNull);
    await expectLater(controller.sendCapture(stale), throwsStateError);
    expect(internet.sent, isEmpty);

    await controller.setAiEnabled(true);
    final arrived = Completer<http.Response>();
    internet.instead = (_) => arrived.future;
    final answer = controller.sendCapture(
      controller.previewCapture(ExtractKind.history, waiting.files)!,
    );
    await pumpEventQueue();
    await controller.setAiEnabled(false);
    arrived.complete(reading([tea]));
    expect(await answer, isA<CaptureStale<Reading>>());
    expect(waiting.files, hasLength(1), reason: 'they can be sent again');
  });

  test('an unclear reading waits in Review, and can be confirmed, corrected or removed', () async {
    internet.instead = (_) async => reading([tea, tea, tea], confidence: 0.5);
    await controller.addFound(all(await read()));
    final ids = controller.data.entries.map((e) => e.id).toList();
    expect(
      controller.ledger.needsReview.map((r) => r.review),
      everyElement(ReviewReason.shakyReading),
    );

    await controller.confirmReading(ids[0]);
    expect(controller.ledger[ids[0]]!.state, EntryState.counted);
    await controller.undo();
    expect(controller.ledger[ids[0]]!.state, EntryState.held);

    await controller.confirmReading(ids[1], amountPaise: 2500, merchant: 'Fern Tea Room');
    expect(controller.ledger[ids[1]]!.contributionPaise, 2500);

    await controller.removeEntry(ids[2]);
    expect(controller.ledger[ids[2]], isNull);
    await controller.undo();
    expect(controller.data.entries.map((e) => e.id), ids, reason: 'back in its place');
  });

  group('matches', () {
    Entry alert({String at = '09:03', String merchant = 'Fern Tea', String id = 'alert'}) => Entry(
      id: id,
      source: EntrySource.alert,
      at: DateTime.parse('2026-12-26T$at:00+05:30'),
      merchant: merchant,
      amountPaise: 2000,
      kind: EntryKind.expense,
      status: EntryStatus.settled,
      paymentPlatform: PaymentPlatform.phonePe,
    );

    Future<void> ledgerOf(List<Entry> entries) async {
      controller = LedgerController(
        store: MemoryLedgerStore(LedgerData(aiEnabled: true, entries: entries)),
        hints: hints,
        strategies: strategies,
        clock: () => taken,
        newId: () => 'e${++ids}',
        assistant: internet.gateway(FakeCodeStore(accessCode)),
        ownKey: internet.ownKey(FakeCodeStore(fakeKey)),
        waiting: waiting,
      );
      await controller.load();
      await waiting.add([(file: png, takenAt: taken)]);
    }

    test('a merge can be undone and records both sources', () async {
      await ledgerOf([alert()]);
      internet.instead = (_) async => reading([tea]);
      final rows = all(await read());
      expect(rows.single.match, isA<SamePayment>());
      await controller.addFound(rows);
      final merged = controller.data.entries.single;
      expect(merged.source, EntrySource.alert);
      expect(merged.alsoFrom, {EntrySource.screenshot});
      expect(controller.ledger['alert']!.contributionPaise, 2000);
      await controller.undo();
      expect(controller.data.entries.single.alsoFrom, isEmpty);
    });

    test('a match the person ticks anyway counts as another payment', () async {
      await ledgerOf([alert()]);
      internet.instead = (_) async => reading([tea]);
      final row = all(await read()).single;
      await controller.addFound([(found: row.found, match: row.match, add: true)]);
      expect(controller.ledger.all.map((r) => r.contributionPaise), [2000, 2000]);
      expect(controller.data.entries.first.alsoFrom, isEmpty);
    });

    test('a possible match waits in Review beside the entry it may repeat', () async {
      await ledgerOf([alert(merchant: 'Neem Books')]);
      internet.instead = (_) async => reading([tea]);
      await controller.addFound(all(await read()));
      final held = controller.ledger.needsReview.firstWhere(
        (r) => r.review == ReviewReason.possibleDuplicate,
      );
      expect((held.relatedId, held.contributionPaise), ('alert', 0));
    });

    test('a possible repeat in one share points at the row it may repeat', () async {
      final day = {...tea, 'time': null};
      await waiting.add([(file: png, takenAt: taken)]);
      internet.instead = (_) async => http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'result': {
              'rows': [day, day],
            },
            'annotations': {
              'rows': [
                for (final n in [1, 2])
                  {
                    for (final name in ['amount_inr', 'date'])
                      name: {
                        'confidence': 1,
                        'sources': [
                          {'filename': '$n.png'},
                        ],
                      },
                  },
              ],
            },
            'pages': 2,
          }),
        ),
        200,
      );
      final rows = [
        for (final row in all(await read())) (found: row.found, match: row.match, add: true),
      ];
      expect(rows.last.match, isA<Repeat>());
      await controller.addFound(rows);
      final [first, second] = controller.data.entries;
      expect(second.maybeSameAs, first.id);
      expect(controller.ledger[second.id]!.review, ReviewReason.possibleDuplicate);
    });

    http.Response same(List<double> sure) => http.Response(jsonEncode({'same': sure}), 200);

    Future<(PairsPreview, List<(Candidate, Match)>)> unclear() async {
      await ledgerOf([
        alert(merchant: 'Neem Books UPI 1234'),
        alert(at: '18:00', id: 'evening', merchant: unknownPayee),
      ]);
      internet.instead = (_) async => reading([
        tea,
        {...tea, 'time': null, 'payee_name': 'Gulmohar'},
      ]);
      final found = matchCandidates(await read(), controller.ledger);
      internet.sent.clear();
      return (controller.previewPairs(found)!, found);
    }

    test('the person’s own name for a payee is never part of what is asked', () async {
      final (_, found) = await unclear();
      final renamed = [
        for (final (c, match) in found)
          (
            c,
            switch (match) {
              MaybeSame(:final known) => MaybeSame(known.withDecision(merchant: 'Didi')),
              _ => match,
            },
          ),
      ];
      expect(renamed.any((r) => r.$2 is MaybeSame), isTrue);
      expect(controller.previewPairs(renamed)!.body, controller.previewPairs(found)!.body);
      expect(controller.previewPairs(renamed)!.body, isNot(contains('Didi')));
    });

    test('what came from a message is never asked about, on either side', () async {
      final (_, found) = await unclear();
      Entry known(Match match) => (match as MaybeSame).known;
      for (final source in [EntrySource.message, EntrySource.import]) {
        final message = Entry(
          id: 'message',
          source: source,
          at: found.first.$1.at,
          merchant: 'Neem Books',
          amountPaise: found.first.$1.amountPaise!,
          kind: EntryKind.expense,
          status: EntryStatus.settled,
        );
        final unsure = found.where((r) => r.$2 is MaybeSame).toList();
        expect(controller.previewPairs([(unsure.first.$1, MaybeSame(message))]), isNull);
        // A bank alert that has its name from a message.
        final named = Entry(
          id: 'alert',
          source: EntrySource.alert,
          alsoFrom: {source},
          at: found.first.$1.at,
          merchant: 'Neem Books',
          amountPaise: found.first.$1.amountPaise!,
          kind: EntryKind.expense,
          status: EntryStatus.settled,
        );
        expect(controller.previewPairs([(unsure.first.$1, MaybeSame(named))]), isNull);
        final shared = Candidate(
          amountPaise: message.amountPaise,
          direction: PaymentDirection.outgoing,
          at: message.at,
          timeKnown: false,
          payee: 'Neem Books',
          source: source,
          status: EntryStatus.settled,
          shaky: false,
          batch: 'm',
        );
        expect(controller.previewPairs([(shared, MaybeSame(known(unsure.first.$2)))]), isNull);
      }
    });

    test('asks once for all pairs, with nothing but what is needed to tell', () async {
      final (preview, _) = await unclear();
      expect(jsonDecode(preview.body), {
        'pairs': [
          {
            'a': {
              'amount_inr': '20',
              'direction': 'debit',
              'date': '2026-12-26',
              'time': '09:05',
              'payee': 'Fern Tea',
              'source': 'screenshot',
            },
            'b': {
              'amount_inr': '20',
              'direction': 'debit',
              'date': '2026-12-26',
              'time': '09:03',
              // Four digits could be part of an account number.
              'payee': null,
              'source': 'alert',
            },
          },
          {
            'a': {
              'amount_inr': '20',
              'direction': 'debit',
              'date': '2026-12-26',
              'time': null,
              'payee': 'Gulmohar',
              'source': 'screenshot',
            },
            'b': {
              'amount_inr': '20',
              'direction': 'debit',
              'date': '2026-12-26',
              'time': '18:00',
              'payee': null,
              'source': 'alert',
            },
          },
        ],
      });
      expect(internet.sent, isEmpty);
      internet.instead = (_) async => same([0.9, 0.89]);
      final answer = await controller.askSame(preview) as CaptureAnswer<Set<int>>;
      expect(answer.value, {0}, reason: '0.90 merges and 0.89 goes to Review');
      expect(internet.sent.single.url.path, '/v1/decide');
      expect(internet.sent.single.body, preview.body);
      await expectLater(controller.askSame(preview), throwsStateError);
    });

    test('a straight answer from Prism reads the same', () async {
      final (_, found) = await unclear();
      await controller.useRoute(AiRoute.ownKey);
      final preview = controller.previewPairs(found)!;
      internet.instead = (_) async => http.Response(
        jsonEncode({
          'model': 'sarvam-prism',
          'answers': {
            'pair_2': {'type': 'noul', 'noul': 0.95},
            'pair_1': {'type': 'noul', 'noul': 0.2},
          },
        }),
        200,
      );
      final answer = await controller.askSame(preview) as CaptureAnswer<Set<int>>;
      expect(answer.value, {1});
      final sent = internet.toSarvam.single;
      expect(sent.url.toString(), 'https://api.sarvam.ai/v2/systemone');
      final rules = readShared('capture.json')['decide'] as Map<String, dynamic>;
      final body = jsonDecode(sent.body) as Map<String, dynamic>;
      expect(body['model'], rules['model']);
      expect(body['state'], {
        for (final (i, pair) in ((jsonDecode(preview.body) as Map)['pairs'] as List).indexed)
          'pair_${i + 1}': pair,
      });
      expect((body['questions'] as Map)['pair_2'], {
        'type': 'noul',
        'instructions':
            'Look only at pair_2. Do its records a and b describe the same single payment?',
        'criteria': rules['criteria'],
      });
    });

    test('an answer that doesn’t fit is refused', () async {
      for (final body in [
        same([0.9]),
        same([0.9, 1.1]),
        http.Response('{"same":"yes"}', 200),
      ]) {
        final (preview, _) = await unclear();
        internet.instead = (_) async => body;
        final answer = await controller.askSame(preview) as CaptureFailed<Set<int>>;
        expect(answer.problem, AiProblem.invalidAnswer);
      }
    });

    test('offline there is nothing to ask, so everything unclear goes to Review', () async {
      final (_, found) = await unclear();
      await controller.setAiEnabled(false);
      expect(controller.previewPairs(found), isNull);
      expect(controller.previewPairs(const []), isNull);
    });
  });

  test('erasing everything deletes the files too', () async {
    await controller.eraseAll();
    expect(waiting.files, isEmpty);
  });
}
