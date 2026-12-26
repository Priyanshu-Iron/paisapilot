import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'gateway.dart';
import 'prompts.dart';

/// Sends approved messages straight to Sarvam with the person's own API key.
///
/// The address is a constant, so the key has only one place to go. It never reaches the
/// PaisaPilot gateway. Saving the key sends nothing: Sarvam has no free way to check one, so the
/// first approved message shows whether it works.
class OwnKeyConnection extends Connection {
  OwnKeyConnection({
    required http.Client Function() newClient,
    required CodeStore store,
    required this.prompts,
  }) : super(newClient, store);

  /// Sarvam's own documentation: https://docs.sarvam.ai/api-reference/chat/chat-completions-v2
  static final address = Uri.parse('https://api.sarvam.ai/v2/chat/completions');

  final SarvamPrompts prompts;

  /// Sarvam doesn't document what a key looks like. This keeps out sentences, short passwords
  /// and anything that couldn't go in a header.
  static final _shape = RegExp(r'^[!-~]{16,200}$');

  bool get hasKey => hasSecret;

  @override
  get storeProblems => (
    unreadable: AiProblem.keyUnreadable,
    notSaved: AiProblem.keyNotSaved,
    stuck: AiProblem.keyStuck,
  );

  @override
  bool isSecret(String text) => _shape.hasMatch(text) && !AssistantConnection.belongsHere(text);

  /// Keeps the typed key in secure storage. Sends nothing.
  Future<AiProblem?> save(String typed) async {
    if (hasKey) throw StateError('Erase the old key first.');
    final key = typed.trim();
    if (!isSecret(key)) return AiProblem.keyShape;
    begin();
    final started = session;
    final problem = await keep(key);
    if (!identical(started, session)) return AiProblem.notConnected;
    return settle(problem);
  }

  /// [path] names the question the way the gateway does. The answer is unwrapped, and [read]
  /// gets the same thing it would get from the gateway.
  @override
  Future<T> post<T extends Object>(
    String path,
    String body, {
    required Duration timeout,
    required T? Function(Object? answer) read,
    required T Function(AiProblem problem) failed,
  }) async {
    final (client, key) = live ?? (null, null);
    if (client == null || key == null) return failed(AiProblem.notConnected);
    final started = session;
    final request = http.Request('POST', address)
      ..headers['content-type'] = 'application/json'
      ..headers['api-subscription-key'] = key
      ..body = prompts.body(path, body);
    final (answer, problem) = await Connection.sendOnce(
      client,
      request,
      timeout: timeout,
      read: (reply) => switch (_content(reply)) {
        final content? => read(jsonDecode(content)),
        null => null,
      },
      // Sarvam's own message may quote the request, so only the status is used.
      refusal: (status, _) => switch (status) {
        401 || 403 => AiProblem.keyRefused,
        402 => AiProblem.noCredits,
        429 => AiProblem.limitReached,
        >= 300 && < 400 => AiProblem.invalidAnswer,
        _ => AiProblem.noAnswer,
      },
    );
    if (identical(started, session)) record(problem == AiProblem.invalidAnswer ? null : problem);
    return answer ?? failed(problem!);
  }

  /// The model's finished answer. Its reasoning is ignored, and a cut-off answer is refused.
  static String? _content(Object? reply) => switch (reply) {
    {'choices': [{'finish_reason': 'stop', 'message': {'content': final String content}}, ...]} =>
      content,
    _ => null,
  };
}
