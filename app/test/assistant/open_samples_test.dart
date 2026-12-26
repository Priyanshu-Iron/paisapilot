import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:paisapilot/assistant/gateway.dart';

import '../ai_doubles.dart';
import '../connected.dart';

/// Asking about the gateway's own samples, which needs no code.
void main() {
  late FakeInternet internet;
  setUp(() => internet = FakeInternet());

  Future<Object> ask(AssistantConnection gateway) => gateway.askSample<Object>(
    'extract',
    '{"sample":"receipt"}',
    timeout: const Duration(seconds: 1),
    read: (answer) => answer,
    failed: (problem) => problem,
  );

  test('they count as open only if the gateway said so when it was woken', () async {
    final gateway = internet.gateway(FakeCodeStore());
    expect(gateway.samplesOpen, isFalse);
    for (final (body, open) in [
      ('{"status":"ok","samples":"open"}', true),
      // A gateway from before v0.4.0's samples were opened, or with them closed.
      ('{"status":"ok"}', false),
      ('[]', false),
    ]) {
      internet.instead = (_) async => http.Response(body, 200);
      expect(await gateway.wake(), isTrue);
      expect(gateway.samplesOpen, open, reason: body);
    }
  });

  test('a saved code stays behind, and the connection isn’t affected', () async {
    final gateway = internet.gateway(FakeCodeStore(accessCode));
    await gateway.load();
    internet.instead = (_) async => http.Response('{"error":"samples_used"}', 429);
    expect(await ask(gateway), AiProblem.samplesUsed);
    final sent = internet.sent.single;
    expect('${sent.url}', 'https://gateway.example/v1/samples/extract');
    expect(sent.headers.keys, isNot(contains('authorization')));
    expect(sent.body, isNot(contains(accessCode)));
    expect(gateway.problem, isNull);
    expect(gateway.hasCode, isTrue);
  });

  test('samples that have been closed don’t blame a code', () async {
    internet.instead = (_) async => http.Response('{"error":"unauthorised"}', 401);
    expect(await ask(internet.gateway(FakeCodeStore())), AiProblem.paused);
  });

  test('one approval is one request, whatever comes back', () async {
    for (final (answer, expected) in [
      (http.Response(jsonEncode({'pages': 1}), 200), {'pages': 1}),
      (http.Response('<html>', 502), AiProblem.noAnswer),
      (http.Response('not json', 200), AiProblem.invalidAnswer),
      (http.Response('{"error":"budget_reached"}', 429), AiProblem.limitReached),
    ]) {
      internet.sent.clear();
      internet.instead = (_) async => answer;
      expect(await ask(internet.gateway(FakeCodeStore())), expected);
      expect(internet.sent, hasLength(1));
    }
  });

  test('a server that never answers isn’t waited for', () async {
    internet.instead = (_) => Completer<http.Response>().future;
    expect(await ask(internet.gateway(FakeCodeStore())), AiProblem.noAnswer);
  });
}
