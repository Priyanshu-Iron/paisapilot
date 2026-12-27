import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:paisapilot/assistant/classify_client.dart';
import 'package:paisapilot/domain/entry.dart';

import '../connected.dart';
import '../shared.dart';

Future<AiOutcome> ask(Future<http.Response> Function(http.Request) reply) async => ClassifyClient(
  await connected(MockClient(reply)),
  catalog: hints,
  timeout: const Duration(milliseconds: 50),
).classify(const ['print']);

http.Response json(Object body, [int status = 200]) => http.Response(jsonEncode(body), status);

void main() {
  test('invalid hints and merchant names never reach HTTP', () async {
    var requests = 0;
    final client = ClassifyClient(
      await connected(
        MockClient((_) async {
          requests++;
          return json({});
        }),
      ),
      catalog: hints,
    );
    // Extra fields and non-list bodies are impossible through the typed client.
    for (final example in maps(classificationContract['invalid_requests'])) {
      final body = example['body'] as Map<String, dynamic>;
      if (body.length != 1 || body['hints'] is! List<dynamic>) continue;
      final words = (body['hints'] as List<dynamic>).cast<String>();
      final result = await client.classify(words);
      expect(
        (result as AiFailed).problem,
        AiProblem.invalidHints,
        reason: example['name'] as String,
      );
    }
    for (final words in [
      ['Sri Print Point'],
      ['print', 'Example Repair Shop'],
      ['print', 'clinic'],
      ['print '],
      [''],
      ['repair\n'],
    ]) {
      expect(await client.classify(words), isA<AiFailed>());
    }
    expect(requests, 0);
  });

  test('sends exactly the text that was previewed', () async {
    late http.Request sent;
    await ClassifyClient(
      await connected(
        MockClient((request) async {
          sent = request;
          return json({'category': 'education', 'reason': 'likely_purpose', 'needs_review': false});
        }),
      ),
      catalog: hints,
    ).classify(const ['print', 'shop']);
    expect(sent.method, 'POST');
    expect(sent.url.toString(), 'https://gateway.example/v1/classify');
    expect(sent.body, requestBody(const ['print', 'shop']));
    expect(sent.body, '{"hints":["print","shop"]}');
    expect(sent.followRedirects, isFalse);
    expect(sent.headers.keys.toSet(), {'content-type', 'authorization'});
  });

  for (final c in maps(classificationContract['valid_results'])) {
    test('accepts a ${c['name']} result', () async {
      final body = c['body'] as Map<String, dynamic>;
      final outcome = await ask((_) async => json(body));
      if (body['needs_review'] == true) {
        expect(outcome, isA<AiUnsure>());
      } else {
        expect((outcome as AiSuggestion).category.name, body['category']);
        expect(outcome.reason.code, body['reason']);
      }
    });
  }

  test('a named likely category is suggested even when Sarvam wants it checked', () async {
    // The person always checks it: nothing is filed until they save.
    for (final reason in ['clear_purpose', 'likely_purpose']) {
      final outcome = await ask(
        (_) async => json({'category': 'travel', 'reason': reason, 'needs_review': true}),
      );
      expect((outcome as AiSuggestion).category, Category.travel, reason: reason);
      expect(outcome.reason.code, reason);
    }
  });

  test('an unsure answer keeps its guess, but only if it names a category', () async {
    Future<AiUnsure> unsure(String category, String reason) async =>
        await ask((_) async => json({'category': category, 'reason': reason, 'needs_review': true}))
            as AiUnsure;
    expect((await unsure('shopping', 'ambiguous')).guess, Category.shopping);
    expect((await unsure('food', 'not_enough_information')).guess, Category.food);
    expect((await unsure('uncategorised', 'ambiguous')).guess, isNull);
    expect((await unsure('uncategorised', 'likely_purpose')).guess, isNull);
  });

  for (final c
      in (classificationContract['invalid_results'] as List<dynamic>)
          .cast<Map<String, dynamic>>()) {
    test('refuses a result with ${c['name']}', () async {
      final outcome = await ask((_) async => json(c['body'] as Object));
      expect((outcome as AiFailed).problem, AiProblem.invalidAnswer);
    });
  }

  const errors = {
    'ai_disabled': AiProblem.notConnected,
    'ai_unavailable': AiProblem.notConnected,
    'credits_exhausted': AiProblem.limitReached,
    'rate_limited': AiProblem.limitReached,
    'timeout': AiProblem.noAnswer,
    'upstream_failed': AiProblem.noAnswer,
    'invalid_model_output': AiProblem.invalidAnswer,
    'invalid_request': AiProblem.notConnected,
    'unauthorised': AiProblem.codeRefused,
    'not_allowed': AiProblem.codeRefused,
    'budget_reached': AiProblem.limitReached,
    'busy': AiProblem.limitReached,
    'quota_unavailable': AiProblem.paused,
    'something_new': AiProblem.noAnswer,
  };
  errors.forEach((code, problem) {
    test('turns $code into $problem', () async {
      final outcome = await ask((_) async => json({'error': code}, 503));
      expect((outcome as AiFailed).problem, problem);
    });
  });

  test('reports being offline', () async {
    final outcome = await ask((_) async => throw http.ClientException('offline'));
    expect((outcome as AiFailed).problem, AiProblem.offline);
  });

  test('stops waiting, and says the request may have arrived', () async {
    final outcome = await ask((_) => Completer<http.Response>().future);
    expect((outcome as AiFailed).problem, AiProblem.noAnswer);
  });

  test('does not follow redirects or accept web pages', () async {
    for (final response in [
      http.Response('', 302, headers: {'location': 'https://elsewhere.example'}),
      http.Response('<html>', 200),
    ]) {
      expect(await ask((_) async => response), isA<AiFailed>());
    }
  });

  test('reasons match the shared contract', () {
    expect(AiReason.values.map((r) => r.code), classificationContract['reasons']);
    expect(Category.values.map((c) => c.name), classificationContract['categories']);
  });
}
