import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:paisapilot/assistant/gateway.dart';
import 'package:paisapilot/assistant/voice_client.dart';

import '../connected.dart';
import '../shared.dart';

http.Response json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json'},
);

Future<VoiceClient> client(Future<http.Response> Function(http.Request) reply) async => VoiceClient(
  await connected(MockClient(reply)),
  catalog: voice,
  timeout: const Duration(milliseconds: 50),
);

void main() {
  final sample = voice.samples.first;
  final passage = voice.passages.last;
  final mp3 = Uint8List.fromList([0xff, 0xf3, 0xc0, 0xc4, 1, 2, 3]);

  test('sends one code, once, with nothing about the person', () async {
    final sent = <http.Request>[];
    final voiceClient = await client((request) async {
      sent.add(request);
      return json({'error': 'timeout'}, 504);
    });
    await voiceClient.transcribe(sample);
    await voiceClient.speak(passage);
    expect(sent.map((r) => (r.url.path, r.body)), [
      ('/v1/voice/transcribe', '{"sample":"cafe_english"}'),
      ('/v1/voice/speak', '{"passage":"estimate_hindi"}'),
    ]);
    for (final request in sent) {
      expect(request.headers.keys.map((k) => k.toLowerCase()), ['content-type', 'authorization']);
      expect(request.followRedirects, isFalse);
    }
  });

  test('a checked answer is returned', () async {
    final heard = await (await client(
      (_) async => json({'transcript': 'I paid ₹240 at Neem Cafe.'}),
    )).transcribe(sample);
    expect((heard as VoiceAnswer<String>).value, 'I paid ₹240 at Neem Cafe.');
    final read = await (await client(
      (_) async => json({'format': 'mp3', 'audio': base64Encode(mp3)}),
    )).speak(passage);
    expect((read as VoiceAnswer<Uint8List>).value, mp3);
  });

  test('malformed transcripts are ignored', () async {
    final bodies = <Object>[
      for (final example in maps(voiceContract['invalid_transcripts']))
        {'transcript': example['text']},
      {'transcript': 'I paid ₹240 at Neem Cafe.', 'extra': 1},
      <Object>[],
    ];
    for (final body in bodies) {
      final outcome = await (await client((_) async => json(body))).transcribe(sample);
      expect((outcome as VoiceFailed<String>).problem, AiProblem.invalidAnswer, reason: '$body');
    }
  });

  test('anything that isn’t one MP3 is ignored', () async {
    for (final body in <Object>[
      {'format': 'wav', 'audio': base64Encode(mp3)},
      {'format': 'mp3', 'audio': 'not base64!'},
      {'format': 'mp3', 'audio': ''},
      {'format': 'mp3', 'audio': base64Encode(utf8.encode('<html>sorry</html>'))},
      {'format': 'mp3', 'audio': base64Encode(Uint8List(2000010)..setAll(0, mp3))},
      {'format': 'mp3', 'audio': base64Encode(mp3), 'url': 'https://elsewhere.example'},
      {'audio': base64Encode(mp3)},
    ]) {
      final outcome = await (await client((_) async => json(body))).speak(passage);
      expect((outcome as VoiceFailed<Uint8List>).problem, AiProblem.invalidAnswer);
    }
  });

  test('outages say what happened and are not retried', () async {
    var calls = 0;
    Future<AiProblem> problem(Future<http.Response> Function() reply) async {
      final outcome = await (await client((_) {
        calls++;
        return reply();
      })).speak(passage);
      return (outcome as VoiceFailed<Uint8List>).problem;
    }

    expect(await problem(() async => throw http.ClientException('no')), AiProblem.offline);
    expect(await problem(() => Completer<http.Response>().future), AiProblem.noAnswer);
    expect(await problem(() async => json({'error': 'ai_disabled'}, 503)), AiProblem.notConnected);
    expect(
      await problem(() async => json({'error': 'credits_exhausted'}, 503)),
      AiProblem.limitReached,
    );
    expect(await problem(() async => json({'error': 'upstream_failed'}, 502)), AiProblem.noAnswer);
    expect(await problem(() async => http.Response('<html>', 502)), AiProblem.invalidAnswer);
    expect(calls, 6);
  });
}
