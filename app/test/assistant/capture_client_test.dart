import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:paisapilot/assistant/capture_client.dart';
import 'package:paisapilot/assistant/gateway.dart';
import 'package:paisapilot/assistant/own_key.dart';
import 'package:paisapilot/capture/extract_reader.dart';
import 'package:paisapilot/domain/media.dart';

import '../ai_doubles.dart';
import '../connected.dart';
import '../multipart.dart';
import '../shared.dart';

final png = MediaFile.tryRead(Uint8List.fromList([...latin1.encode('\x89PNG\r\n\x1a\n'), 0, 255]))!;
final jpg = MediaFile.tryRead(Uint8List.fromList([0xff, 0xd8, 0xff, 1, 2, 3]))!;

const reading = {
  'result': {
    'rows': [
      {'payee_name': 'Fern Tea', 'amount_inr': 20, 'date': 'Today'},
    ],
  },
  'annotations': {
    'rows': [
      {
        'amount_inr': {'confidence': 0.9, 'sources': <Object>[]},
      },
    ],
  },
};

http.Response json(Object? body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

void main() {
  late FakeInternet internet;
  late AssistantConnection gateway;
  late OwnKeyConnection ownKey;
  final rules = readShared('capture.json');

  /// Sarvam's three answers. [statuses] are what each question about the job gets.
  Future<http.Response> Function(http.Request) sarvam(List<Object> statuses) => (request) async {
    if (request.url.path.endsWith('/extract')) {
      return json({'job_id': 'job-1', 'status': 'pending', 'run_id': 'r'}, 201);
    }
    if (request.url.path.endsWith('/results')) return json(reading);
    final next = statuses.removeAt(0);
    if (next is int) return json({'error': 'x'}, next);
    return json({
      'job_id': 'job-1',
      'status': next,
      'usage': {'pages_succeeded': 1},
    });
  };

  setUp(() async {
    internet = FakeInternet();
    gateway = internet.gateway(FakeCodeStore(accessCode));
    ownKey = internet.ownKey(FakeCodeStore(fakeKey));
    await gateway.load();
    await ownKey.load();
  });

  Future<AiProblem> problem(Connection route, [List<MediaFile>? files]) async =>
      ((await CaptureClient(
        route,
      ).extract(ExtractKind.history, files ?? [png])) as CaptureFailed<Extracted>).problem;

  test('both routes send the same files, and the phone adds the gateway’s own schema', () async {
    internet.instead = (_) async => json({...reading, 'pages': 1});
    await CaptureClient(gateway).extract(ExtractKind.history, [png, jpg]);
    internet.instead = sarvam(['completed']);
    await CaptureClient(ownKey).extract(ExtractKind.history, [png, jpg]);

    final viaGateway = internet.toGateway.single;
    expect((viaGateway.method, viaGateway.url.path), ('POST', '/v1/extract'));
    expect(viaGateway.headers['authorization'], 'Bearer $accessCode');
    final sent = partsOf(viaGateway);
    expect(sent.keys, unorderedEquals(['kind', 'file']));
    expect(textOf(sent['kind']!.single), 'history');

    final straight = internet.toSarvam.first;
    expect(straight.url.toString(), 'https://api.sarvam.ai/doc-ai/v1/job/extract');
    final fields = partsOf(straight);
    for (final files in [sent['file']!, fields.remove('file')!]) {
      expect(files.map((f) => (f.filename, f.type)), [
        ('1.png', 'image/png'),
        ('2.jpg', 'image/jpeg'),
      ]);
      expect(files.map((f) => f.bytes), [png.bytes, jpg.bytes]);
    }
    final extract = rules['extract'] as Map<String, dynamic>;
    final history = extract['history'] as Map<String, dynamic>;
    final texts = fields.map((name, parts) => MapEntry(name, textOf(parts.single)));
    expect(jsonDecode(texts.remove('schema')!), history['schema']);
    // No model: Sarvam refuses the only name it documents elsewhere.
    expect(texts, {
      'instructions': history['instructions'],
      'language': extract['language'],
      'mode': extract['mode'],
      'output_format': extract['output_format'],
    });
  });

  test('the own key goes only to api.sarvam.ai, in one header', () async {
    internet.instead = sarvam(['pending', 'running', 'completed']);
    final answer = await CaptureClient(ownKey).extract(ExtractKind.history, [png]);
    expect((answer as CaptureAnswer<Extracted>).value.pages, 1);
    expect(internet.sent.map((r) => '${r.method} ${r.url}'), [
      'POST https://api.sarvam.ai/doc-ai/v1/job/extract',
      for (var i = 0; i < 3; i++) 'GET https://api.sarvam.ai/doc-ai/v1/job/job-1/status',
      'GET https://api.sarvam.ai/doc-ai/v1/job/job-1/results',
    ]);
    for (final request in internet.sent) {
      expect(request.followRedirects, isFalse);
      expect(request.headers['api-subscription-key'], fakeKey);
      expect(request.url.toString(), isNot(contains(fakeKey)));
      expect(latin1.decode(request.bodyBytes), isNot(contains(fakeKey)));
    }
    expect(internet.sent.first.headers['idempotency-key'], matches(r'^[0-9a-f]{32}$'));
  });

  test('both routes give the same answer', () async {
    internet.instead = (_) async => json({...reading, 'pages': 1});
    final a = await CaptureClient(gateway).extract(ExtractKind.history, [png]);
    internet.instead = sarvam(['partially_completed']);
    final b = await CaptureClient(ownKey).extract(ExtractKind.history, [png]);
    for (final answer in [a, b]) {
      final found = (answer as CaptureAnswer<Extracted>).value;
      expect((found.kind, found.pages), (ExtractKind.history, 1));
      expect(found.result, reading['result']);
      expect(found.annotations, reading['annotations']);
    }
  });

  test('a job that fails is not asked about again', () async {
    for (final status in ['failed', 'rejected', 'cancelled']) {
      internet.sent.clear();
      internet.instead = sarvam([status]);
      expect(await problem(ownKey), AiProblem.unreadable, reason: status);
      expect(internet.sent, hasLength(2));
    }
  });

  test('a paid job survives two dropped questions, and the third ends it', () async {
    internet.instead = sarvam([500, 500, 'running', 500, 'completed']);
    expect(
      await CaptureClient(ownKey).extract(ExtractKind.history, [png]),
      isA<CaptureAnswer<Extracted>>(),
    );
    internet.instead = sarvam([500, 500, 500]);
    expect(await problem(ownKey), AiProblem.noAnswer);
  });

  test('a job that never ends is given up on', () async {
    internet.instead = sarvam(List.filled(1000, 'running', growable: true));
    final slowly = internet.ownKey(
      FakeCodeStore(fakeKey),
      pollEvery: const Duration(milliseconds: 5),
    );
    await slowly.load();
    final slow = CaptureClient(slowly, timeout: const Duration(milliseconds: 60));
    final answer = await slow.extract(ExtractKind.history, [png]);
    expect((answer as CaptureFailed<Extracted>).problem, AiProblem.noAnswer);
  });

  test('a job ID that isn’t one can’t change the address', () async {
    internet.instead = (request) async => json({'job_id': '../../chat', 'status': 'pending'}, 201);
    expect(await problem(ownKey), AiProblem.invalidAnswer);
    expect(internet.sent, hasLength(1));
  });

  test('an answer after going offline is dropped', () async {
    for (final route in [gateway, ownKey]) {
      final arrived = Completer<http.Response>();
      internet.instead = (_) => arrived.future;
      final answer = CaptureClient(route).extract(ExtractKind.history, [png]);
      await pumpEventQueue();
      final before = internet.sent.length;
      route.release();
      arrived.complete(json({...reading, 'pages': 1, 'job_id': 'job-1'}));
      expect(await answer, isA<CaptureStale<Extracted>>());
      expect(internet.sent, hasLength(before), reason: 'nothing more is asked');
    }
  });

  test('each new gateway code has its own message', () async {
    final seen = <String>{};
    for (final (code, status, expected) in [
      ('locked_pdf', 422, AiProblem.lockedPdf),
      ('too_large', 413, AiProblem.tooLarge),
      ('too_many_pages', 422, AiProblem.tooManyPages),
      ('unsupported_file', 415, AiProblem.unsupportedFile),
      ('unreadable', 502, AiProblem.unreadable),
      ('too_slow', 408, AiProblem.tooSlow),
    ]) {
      internet.instead = (_) async => json({'error': code}, status);
      expect(await problem(gateway), expected, reason: code);
      expect(seen.add(expected.text), isTrue, reason: code);
    }
  });

  test('what Sarvam refuses on the own key route is explained', () async {
    for (final (status, expected) in [
      (400, AiProblem.unreadable),
      (401, AiProblem.keyRefused),
      (402, AiProblem.noCredits),
      (413, AiProblem.tooLarge),
      (422, AiProblem.unreadable),
      (429, AiProblem.limitReached),
      (500, AiProblem.noAnswer),
    ]) {
      internet.instead = (_) async => json({'detail': 'private'}, status);
      expect(await problem(ownKey), expected, reason: '$status');
    }
  });

  test('too much is refused before anything is sent', () async {
    MediaFile sized(int bytes) =>
        MediaFile.tryRead(Uint8List(bytes)..setAll(0, png.bytes.take(8)))!;
    final limits = rules['limits'] as Map<String, dynamic>;
    final most = limits['max_file_bytes'] as int;
    expect(CaptureClient.maxFileBytes, most);
    expect(CaptureClient.maxTotalBytes, limits['max_upload_bytes']);
    expect(CaptureClient.maxPages, limits['max_pages']);
    for (final route in [gateway, ownKey]) {
      expect(await problem(route, [sized(most + 1)]), AiProblem.tooLarge);
      expect(await problem(route, List.filled(5, sized(most))), AiProblem.tooLarge);
      expect(await problem(route, List.filled(11, png)), AiProblem.tooManyPages);
    }
    expect(internet.sent, isEmpty);
  });

  test('an answer in another shape is refused', () async {
    for (final body in [
      {'result': 'text', 'annotations': <String, Object>{}, 'pages': 1},
      {'result': <String, Object>{}, 'annotations': <String, Object>{}},
      <Object>[],
    ]) {
      internet.instead = (_) async => json(body);
      expect(await problem(gateway), AiProblem.invalidAnswer);
    }
  });

  test('a file is judged by its first bytes', () {
    MediaKind? kind(List<int> bytes) => MediaFile.tryRead(Uint8List.fromList(bytes))?.kind;
    expect(png.kind, MediaKind.png);
    expect(jpg.kind, MediaKind.jpg);
    expect(kind(latin1.encode('%PDF-1.7')), MediaKind.pdf);
    expect(kind(latin1.encode('GIF89a')), isNull);
    expect(kind(const []), isNull);
  });

  group('voice', () {
    final m4a = MediaFile.tryReadAudio(
      Uint8List.fromList([0, 0, 0, 24, ...latin1.encode('ftypM4A '), 1, 2]),
    )!;
    const heard = {
      'text': 'Chai ₹20.',
      'transcript': 'chai bees',
      'degraded': null,
      'output': '{"expenses":[]}',
      'language_code': 'hi-IN',
      'seconds': 2.4,
    };

    test('both routes send the recording, and the phone adds the gateway’s own rules', () async {
      internet.instead = (_) async => json(heard);
      final a = await CaptureClient(gateway).dictate(m4a);
      internet.instead = (_) async => json({
        'request_id': 'r',
        'model': 'dictate',
        'text': 'Chai ₹20.',
        'transcript': 'chai bees',
        'language_code': 'hi-IN',
        'corrections': <Object>[],
        'degraded': null,
        'usage': {'audio_duration_s': 2.4},
        'output': {'text': '{"expenses":[]}', 'degraded': null},
      });
      final b = await CaptureClient(ownKey).dictate(m4a);
      for (final answer in [a, b]) {
        final said = (answer as CaptureAnswer<Dictated>).value;
        expect((said.text, said.output, said.degraded), ('Chai ₹20.', '{"expenses":[]}', null));
      }

      final viaGateway = internet.toGateway.single;
      expect(viaGateway.url.path, '/v1/dictate');
      final sent = partsOf(viaGateway);
      expect(sent.keys, ['file']);
      final straight = internet.toSarvam.single;
      // A slash at the end would be redirected without encryption.
      expect(straight.url.toString(), 'https://api.sarvam.ai/v2/dictate');
      final fields = partsOf(straight);
      for (final file in [sent['file']!.single, fields.remove('file')!.single]) {
        expect((file.filename, file.type), ('1.m4a', 'audio/mp4'));
        expect(file.bytes, m4a.bytes);
      }
      final dictate = rules['dictate'] as Map<String, dynamic>;
      expect(fields.map((name, parts) => MapEntry(name, textOf(parts.single))), dictate);
    });

    test('an output Sarvam couldn’t finish is no output', () async {
      internet.instead = (_) async => json({
        'text': 'chai bees',
        'transcript': 'chai bees',
        'degraded': 'llm_timeout',
        'output': {'text': '{"exp', 'degraded': 'llm_timeout'},
        'usage': {'audio_duration_s': 2.4},
      });
      final answer = await CaptureClient(ownKey).dictate(m4a) as CaptureAnswer<Dictated>;
      expect((answer.value.output, answer.value.degraded), (null, 'llm_timeout'));
    });

    test('both routes read text aloud with the same voice', () async {
      final mp3 = base64Encode([0x49, 0x44, 0x33, 1]);
      const said = (text: '1 kharcha: Chai ₹20. Sahi hai?', language: 'hi-IN');
      internet.instead = (_) async => json({'format': 'mp3', 'audio': mp3});
      final a = await CaptureClient(gateway).readAloud(said.text, said.language);
      expect(jsonDecode(internet.toGateway.single.body), {
        'text': said.text,
        'language_code': said.language,
      });
      internet.instead = (_) async => json({
        'request_id': 'r',
        'audios': [mp3],
      });
      final b = await CaptureClient(ownKey).readAloud(said.text, said.language);
      for (final answer in [a, b]) {
        expect((answer as CaptureAnswer<Uint8List>).value, base64Decode(mp3));
      }
      final speech = rules['speech'] as Map<String, dynamic>;
      expect(internet.toSarvam.single.url.toString(), 'https://api.sarvam.ai/text-to-speech');
      expect(jsonDecode(internet.toSarvam.single.body), {
        'text': said.text,
        'language_code': said.language,
        'speaker': (speech['voices'] as Map)['hi-IN'],
        'model': speech['model'],
        'output_audio_codec': speech['codec'],
      });
    });

    test('a recording that is too big isn’t sent', () async {
      final big = MediaFile.tryReadAudio(
        Uint8List((rules['limits'] as Map)['max_audio_bytes'] as int)..setAll(0, m4a.bytes),
      )!;
      internet.instead = (_) async => json(heard);
      expect(await CaptureClient(gateway).dictate(big), isA<CaptureAnswer<Dictated>>());
      final bigger = MediaFile.tryReadAudio(Uint8List(big.bytes.length + 1)..setAll(0, m4a.bytes))!;
      final answer = await CaptureClient(gateway).dictate(bigger) as CaptureFailed<Dictated>;
      expect(answer.problem, AiProblem.tooLarge);
    });

    test('a recording isn’t a file to share, and the other way round', () {
      expect(MediaFile.tryRead(m4a.bytes), isNull);
      expect(MediaFile.tryReadAudio(png.bytes), isNull);
      MediaKind? kind(List<int> b) => MediaFile.tryReadAudio(Uint8List.fromList(b))?.kind;
      expect(kind([0x1a, 0x45, 0xdf, 0xa3]), MediaKind.webm);
      expect(kind(latin1.encode('OggS')), MediaKind.ogg);
    });
  });
}
