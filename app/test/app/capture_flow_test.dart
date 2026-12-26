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
import 'package:paisapilot/domain/candidate.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/media.dart';

import '../ai_doubles.dart';
import '../connected.dart';
import '../shared.dart';

final png = MediaFile.tryRead(Uint8List.fromList([...latin1.encode('\x89PNG\r\n\x1a\n'), 1]))!;
final taken = DateTime.parse('2026-12-26T21:00:00+05:30');

http.Response reading(List<Map<String, Object?>> rows, {double confidence = 1}) =>
    http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'result': {'rows': rows},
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
    return ((await controller.sendCapture(preview)) as CaptureAnswer<List<Candidate>>).value;
  }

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
    final failed = await controller.sendCapture(preview) as CaptureFailed<List<Candidate>>;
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
    await controller.addFound(found);
    expect(controller.data.entries, hasLength(3));
    expect(controller.data.entries.map((e) => e.batch).toSet(), {null, found.first.batch});
    await controller.undo();
    expect(controller.data.entries.single.merchant, 'Bus');
  });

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
    expect(await answer, isA<CaptureStale<List<Candidate>>>());
    expect(waiting.files, hasLength(1), reason: 'they can be sent again');
  });

  test('an unclear reading waits in Review, and can be confirmed, corrected or removed', () async {
    internet.instead = (_) async => reading([tea, tea, tea], confidence: 0.5);
    await controller.addFound(await read());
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

  test('erasing everything deletes the files too', () async {
    await controller.eraseAll();
    expect(waiting.files, isEmpty);
  });
}
