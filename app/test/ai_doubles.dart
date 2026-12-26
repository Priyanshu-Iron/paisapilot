import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/assistant/gateway.dart';
import 'package:paisapilot/assistant/own_key.dart';
import 'package:paisapilot/assistant/prompts.dart';
import 'package:paisapilot/domain/ai_route.dart';

import 'connected.dart';
import 'shared.dart';

/// Made up. It only has the shape the app accepts.
const fakeKey = 'fake-sarvam-key-0000';
const trialToken = 'trial-$accessCode';
const direct = 'https://api.sarvam.ai/v2/chat/completions';

final prompts = SarvamPrompts(
  prompts: readShared('prompts.json'),
  strategies: readShared('strategies.json'),
  capture: readShared('capture.json'),
);

const planJson =
    '{"steps":[{"strategy":"fixed_days","reason":"handles_obstacle","tradeoff":"less_flexible"},'
    '{"strategy":"set_cap","reason":"fits_priority","tradeoff":"less_choice"}]}';

/// What the sheets do: get a pass or keep a key, then switch to it.
extension Choosing on LedgerController {
  Future<AiProblem?> startTrial() async {
    final problem = await assistant!.startTrial();
    if (problem == null) await useRoute(AiRoute.gateway);
    return problem;
  }

  Future<AiProblem?> saveOwnKey(String key) async {
    final problem = await ownKey!.save(key);
    if (problem == null) await useRoute(AiRoute.ownKey);
    return problem;
  }
}

/// Sarvam and a gateway with trials, as far as the phone can tell. Remembers every request.
class FakeInternet {
  final sent = <http.Request>[];
  var left = 10;
  var trialsLeft = 1;

  /// Set to answer anything but a trial request differently.
  Future<http.Response> Function(http.Request)? instead;

  Iterable<http.Request> get toSarvam => sent.where((r) => r.url.host == 'api.sarvam.ai');
  Iterable<http.Request> get toGateway => sent.where((r) => r.url.host == 'gateway.example');

  http.Client client() => MockClient((request) async {
    sent.add(request);
    if (request.url.path == '/v1/trial') {
      if (trialsLeft == 0) return http.Response('{"error":"trials_gone"}', 403);
      trialsLeft--;
      return http.Response('{"token":"$trialToken","left":10,"expires":"2027-01-25"}', 200);
    }
    if (instead case final instead?) return instead(request);
    if (request.url.host == 'api.sarvam.ai') return completion(planJson);
    if (request.url.path == '/v1/status') return counted('{"assistant":"ready"}');
    if (left == 0) return counted('{"error":"trial_used"}', 403);
    left--;
    return counted(
      request.url.path == '/v1/strategy'
          ? planJson
          : '{"category":"education","reason":"likely_purpose","needs_review":false}',
    );
  });

  http.Response counted(String body, [int status = 200]) =>
      http.Response(body, status, headers: {'x-trial-left': '$left'});

  static http.Response completion(String? content, {String finish = 'stop'}) => http.Response.bytes(
    utf8.encode(
      jsonEncode({
        'choices': [
          {
            'index': 0,
            'finish_reason': finish,
            'message': {
              'role': 'assistant',
              'content': content,
              'reasoning_content': 'private thoughts',
            },
          },
        ],
      }),
    ),
    200,
  );

  AssistantConnection gateway(FakeCodeStore store, {bool offersTrial = true}) =>
      AssistantConnection(
        address: Uri.parse('https://gateway.example'),
        newClient: client,
        store: store,
        offersTrial: offersTrial,
      );

  OwnKeyConnection ownKey(FakeCodeStore store, {Duration pollEvery = Duration.zero}) =>
      OwnKeyConnection(newClient: client, store: store, prompts: prompts, pollEvery: pollEvery);
}
