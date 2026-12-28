import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:paisapilot/assistant/classify_client.dart';
import 'package:paisapilot/assistant/own_key.dart';
import 'package:paisapilot/assistant/strategy_client.dart';

import '../ai_doubles.dart';
import '../connected.dart';
import '../shared.dart';

void main() {
  late FakeInternet internet;
  late FakeCodeStore saved;
  late OwnKeyConnection connection;
  final question = strategies.question(
    situation: 'cafe_visits',
    obstacle: 'habit',
    priority: 'keep_enjoying',
  )!;

  setUp(() async {
    internet = FakeInternet();
    saved = FakeCodeStore(fakeKey);
    connection = internet.ownKey(saved);
    await connection.load();
  });

  Future<StrategyOutcome> ask() => StrategyClient(connection, catalog: strategies).ask(question);

  Future<AiProblem> problem() async => ((await ask()) as StrategyFailed).problem;

  test('opening the app and saving a key send nothing', () async {
    saved.code = null;
    await connection.load();
    expect(connection.hasKey, isFalse);
    expect(await connection.save('  $fakeKey\n'), isNull);
    expect(saved.code, fakeKey);
    expect((connection.hasKey, connection.answered), (true, false), reason: 'not tried yet');
    expect(internet.sent, isEmpty);
  });

  final golden = readShared('golden/sarvam_requests.json');
  for (final example in maps(golden['cases'])) {
    // Only versions up to 0.4.4 ask this. The gateway still answers them.
    if (example['path'] == '/v1/insights') continue;
    final approved = example['approved'] as Map<String, dynamic>;
    test('asks exactly what the gateway would: $approved', () async {
      final path = example['path'] as String;
      await connection.post<Object>(
        path,
        jsonEncode(approved),
        timeout: const Duration(seconds: 5),
        read: (answer) => answer,
        failed: (problem) => problem,
      );
      final request = internet.sent.single;
      expect(request.url.toString(), golden['url']);
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final expected = example['sent'] as Map<String, dynamic>;
      // Only the spacing inside the person's part may differ. It is what they previewed.
      final messages = (body.remove('messages') as List<dynamic>).cast<Map<String, dynamic>>();
      final wanted = maps(expected.remove('messages'));
      expect(messages.first, wanted.first);
      expect(messages.last, {'role': 'user', 'content': jsonEncode(approved)});
      expect(
        jsonDecode(messages.last['content'] as String),
        jsonDecode(wanted.last['content'] as String),
      );
      expect(messages, hasLength(2));
      expect(body, expected);
    });
  }

  test('one approval is one request to Sarvam, with the key in one header', () async {
    expect(await ask(), isA<StrategyAnswer>());
    final request = internet.sent.single;
    expect((request.method, request.url.toString()), ('POST', direct));
    expect(request.followRedirects, isFalse);
    expect(request.headers, {'content-type': 'application/json', 'api-subscription-key': fakeKey});
    expect(request.body, isNot(contains(fakeKey)));
    expect(connection.answered, isTrue);
  });

  test('a category works the same way', () async {
    internet.instead = (_) async => FakeInternet.completion(
      '{"category":"education","reason":"likely_purpose","needs_review":false}',
    );
    final outcome = await ClassifyClient(connection, catalog: hints).classify(const ['print']);
    expect((outcome as AiSuggestion).category.name, 'education');
  });

  test('words outside the list never leave the phone', () async {
    final client = ClassifyClient(connection, catalog: hints);
    for (final words in [
      <String>[],
      ['asha'],
      ['print', '₹120'],
      ['print', 'print'],
    ]) {
      expect(await client.classify(words), isA<AiFailed>());
    }
    expect(internet.sent, isEmpty);
  });

  test('voice questions have no way to go out', () async {
    await expectLater(
      connection.post<Object>(
        '/v1/voice/speak',
        '{"passage":"estimate_hindi"}',
        timeout: const Duration(seconds: 1),
        read: (answer) => answer,
        failed: (problem) => problem,
      ),
      throwsArgumentError,
    );
    expect(internet.sent, isEmpty);
  });

  group('a failure is one request, named without quoting Sarvam:', () {
    final failures = <String, (http.Response, AiProblem)>{
      'a wrong key': (
        http.Response('{"error":{"code":"invalid_api_key_error","message":"$fakeKey"}}', 403),
        AiProblem.keyRefused,
      ),
      'a wrong key, not as JSON': (http.Response('<html>', 401), AiProblem.keyRefused),
      'no credits': (http.Response('{"error":{}}', 402), AiProblem.noCredits),
      'too many': (http.Response('{"error":{}}', 429), AiProblem.limitReached),
      'a redirect': (
        http.Response('', 307, headers: {'location': 'https://elsewhere.example'}),
        AiProblem.noAnswer,
      ),
      'Sarvam being down': (http.Response('', 503), AiProblem.noAnswer),
      'something that isn’t JSON': (http.Response('hello', 200), AiProblem.invalidAnswer),
      'no choices': (http.Response('{"choices":[]}', 200), AiProblem.invalidAnswer),
      'an empty answer': (FakeInternet.completion(null), AiProblem.invalidAnswer),
      'an answer that was cut off': (
        FakeInternet.completion(planJson, finish: 'length'),
        AiProblem.invalidAnswer,
      ),
      'prose': (FakeInternet.completion('Spend less!'), AiProblem.invalidAnswer),
      'a very long answer': (
        http.Response('{"choices":"${'x' * 3000001}"}', 200),
        AiProblem.invalidAnswer,
      ),
    };
    failures.forEach((name, failure) {
      test(name, () async {
        internet.instead = (_) async => failure.$1;
        expect(await problem(), failure.$2);
        expect(internet.sent, hasLength(1), reason: 'never retried');
      });
    });
    test('a redirect never counts as the key working', () async {
      internet.instead = (_) async => http.Response('', 302, headers: {'location': direct});
      await problem();
      expect((connection.answered, connection.problem), (false, AiProblem.noAnswer));
    });
    test('no network', () async {
      internet.instead = (_) async => throw http.ClientException('x');
      expect(await problem(), AiProblem.offline);
      expect(internet.sent, hasLength(1));
    });
    test('no answer in time', () async {
      internet.instead = (_) => Completer<http.Response>().future;
      final client = StrategyClient(
        connection,
        catalog: strategies,
        timeout: const Duration(milliseconds: 20),
      );
      expect(((await client.ask(question)) as StrategyFailed).problem, AiProblem.noAnswer);
      expect(internet.sent, hasLength(1));
    });
  });

  for (final example in maps(strategyContract['invalid_results'])) {
    test('refuses what the gateway would: ${example['name']}', () async {
      internet.instead = (_) async => FakeInternet.completion(jsonEncode(example['body']));
      expect(await problem(), AiProblem.invalidAnswer);
    });
  }

  test('what isn’t a key is never kept, and a PaisaPilot code never goes to Sarvam', () async {
    await connection.disconnect();
    for (final typed in [
      '',
      '482913',
      'my upi pin is 4821 ok',
      'two words here and more',
      'é' * 36,
      'line-one-of-a-key\nline-two',
      'x' * 201,
      accessCode,
      accessCode.toUpperCase(),
      trialToken,
    ]) {
      expect(await connection.save(typed), AiProblem.keyShape, reason: typed);
    }
    expect((saved.code, connection.hasKey), (null, false));
    saved.code = trialToken;
    await connection.load();
    expect(connection.hasKey, isFalse);
  });

  test('a key that can’t be stored safely isn’t used', () async {
    await connection.disconnect();
    saved.failWrite = true;
    expect(await connection.save(fakeKey), AiProblem.keyNotSaved);
    expect(connection.hasKey, isFalse);
  });

  test('a key that can’t be read is reported, and nothing is sent', () async {
    saved.failRead = true;
    await connection.load();
    expect((connection.hasKey, connection.problem), (false, AiProblem.keyUnreadable));
    expect(await problem(), AiProblem.notConnected);
    expect(internet.sent, isEmpty);
  });

  test('erasing deletes the key, and says so if it couldn’t', () async {
    saved.failDelete = true;
    await expectLater(connection.disconnect(), throwsException);
    expect((connection.hasKey, connection.problem), (false, AiProblem.keyStuck));
    saved.failDelete = false;
    await connection.disconnect();
    expect(saved.code, isNull);
    expect(await problem(), AiProblem.notConnected);
    expect(internet.sent, isEmpty);
  });

  test('no message or description repeats the key', () {
    expect('$connection', isNot(contains(fakeKey)));
    expect(AiProblem.values.any((p) => p.text.contains(fakeKey)), isFalse);
  });
}
