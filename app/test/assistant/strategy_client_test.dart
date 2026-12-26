import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:paisapilot/assistant/gateway.dart';
import 'package:paisapilot/assistant/strategy_client.dart';

import '../shared.dart';

final question = strategies.question(
  situation: 'cafe_visits',
  obstacle: 'habit',
  priority: 'keep_enjoying',
)!;
final answer = maps(strategyContract['valid_results']).first['body'];

Future<StrategyOutcome> ask(Future<http.Response> Function(http.Request) reply) => StrategyClient(
  Uri.parse('https://gateway.example'),
  MockClient(reply),
  catalog: strategies,
  timeout: const Duration(milliseconds: 50),
).ask(question);

http.Response json(Object body, [int status = 200]) => http.Response(jsonEncode(body), status);

void main() {
  test('sends exactly the previewed text, once, with nothing about the person', () async {
    final sent = <http.Request>[];
    await ask((request) async {
      sent.add(request);
      return json(answer as Object);
    });
    expect(sent.single.url.toString(), 'https://gateway.example/v1/strategy');
    expect(sent.single.body, question.body);
    expect(sent.single.headers.keys.map((k) => k.toLowerCase()), ['content-type']);
    expect(sent.single.followRedirects, isFalse);
  });

  test('a checked answer becomes steps', () async {
    final outcome = await ask((_) async => json(answer as Object));
    expect((outcome as StrategyAnswer).steps, hasLength(3));
  });

  test('answers outside the contract are ignored', () async {
    for (final example in maps(strategyContract['invalid_results'])) {
      final outcome = await ask((_) async => json(example['body'] as Object));
      expect(
        (outcome as StrategyFailed).problem,
        AiProblem.invalidAnswer,
        reason: example['name'] as String,
      );
    }
  });

  test('failures say what happened and are not retried', () async {
    var calls = 0;
    Future<AiProblem> problem(Future<http.Response> Function() reply) async => (await ask((_) {
      calls++;
      return reply();
    }) as StrategyFailed).problem;
    expect(await problem(() async => throw http.ClientException('no')), AiProblem.offline);
    expect(await problem(() => Completer<http.Response>().future), AiProblem.noAnswer);
    expect(await problem(() async => json({'error': 'ai_disabled'}, 503)), AiProblem.notConnected);
    expect(await problem(() async => json({'error': 'rate_limited'}, 429)), AiProblem.limitReached);
    expect(
      await problem(() async => json({'error': 'invalid_model_output'}, 502)),
      AiProblem.invalidAnswer,
    );
    expect(calls, 5);
  });

  test('a gateway elsewhere must use https', () {
    expect(
      () => StrategyClient(
        Uri.parse('http://gateway.example'),
        MockClient((_) async => json({})),
        catalog: strategies,
      ),
      throwsArgumentError,
    );
  });
}
