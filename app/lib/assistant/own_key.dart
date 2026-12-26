import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../domain/media.dart';
import 'gateway.dart';
import 'prompts.dart';

/// Sends approved messages straight to Sarvam with the person's own API key.
///
/// The addresses are constants, so the key has only one place to go. It never reaches the
/// PaisaPilot gateway. Saving the key sends nothing: Sarvam has no free way to check one, so the
/// first approved message shows whether it works.
class OwnKeyConnection extends Connection {
  OwnKeyConnection({
    required http.Client Function() newClient,
    required CodeStore store,
    required this.prompts,
    this.pollEvery = const Duration(seconds: 4),
  }) : super(newClient, store);

  /// Sarvam's own documentation: https://docs.sarvam.ai/api-reference/chat/chat-completions-v2
  static final address = Uri.parse('https://api.sarvam.ai/v2/chat/completions');

  /// https://docs.sarvam.ai/api-reference/decisions/systemone
  static final _decisions = Uri.parse('https://api.sarvam.ai/v2/systemone');

  /// https://docs.sarvam.ai/api-reference/text-to-speech/convert
  static final _speech = Uri.parse('https://api.sarvam.ai/text-to-speech');

  /// https://docs.sarvam.ai/api-reference/dictate/clip. A slash at the end would be redirected to an
  /// address without encryption.
  static final _dictation = Uri.parse('https://api.sarvam.ai/v2/dictate');

  /// https://docs.sarvam.ai/api-reference/doc-ai/job/extract
  static final _jobs = Uri.parse('https://api.sarvam.ai/doc-ai/v1/job/');

  final SarvamPrompts prompts;

  /// How long to wait before asking again whether pages have been read. Asking is free.
  final Duration pollEvery;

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
    final (to, unwrap) = switch (path) {
      '/v1/decide' => (_decisions, (Object? reply) => {'same': _decided(reply)}),
      '/v1/tts' => (_speech, _spoken),
      _ => (
        address,
        (Object? reply) => switch (_content(reply)) {
          final content? => jsonDecode(content),
          null => null,
        },
      ),
    };
    final request = http.Request('POST', to)
      ..headers['content-type'] = 'application/json'
      ..headers['api-subscription-key'] = key
      ..body = prompts.body(path, body);
    final (answer, problem) = await Connection.sendOnce(
      client,
      request,
      timeout: timeout,
      read: (reply) => switch (unwrap(reply)) {
        final answer? => read(answer),
        null => null,
      },
      refusal: (status, _) => _refusal(status),
    );
    if (identical(started, session)) record(problem == AiProblem.invalidAnswer ? null : problem);
    return answer ?? failed(problem!);
  }

  /// Sarvam's own message may quote the request, so only the status is used. A redirect is no
  /// answer either.
  static AiProblem _refusal(int status) => switch (status) {
    401 || 403 => AiProblem.keyRefused,
    402 => AiProblem.noCredits,
    429 => AiProblem.limitReached,
    _ => AiProblem.noAnswer,
  };

  /// Reading pages is a job: hand them over, ask until it's done, then fetch the result.
  @override
  Future<T> postForm<T extends Object>(
    String path, {
    required Map<String, String> fields,
    required List<MediaFile> files,
    required Duration timeout,
    required T? Function(Object? answer) read,
    required T Function(AiProblem problem) failed,
  }) async {
    final (client, key) = live ?? (null, null);
    if (client == null || key == null) return failed(AiProblem.notConnected);
    final started = session;
    void finish(AiProblem? problem) {
      if (!identical(started, session)) return;
      final fine = problem == AiProblem.invalidAnswer || (problem?.aboutFile ?? false);
      record(fine ? null : problem);
    }

    if (path == '/v1/dictate') {
      final (answer, problem) = await Connection.sendOnce(
        client,
        Connection.form(_dictation, prompts.dictateForm(), files)
          ..headers['api-subscription-key'] = key,
        timeout: timeout,
        read: (reply) => read(_heard(reply)),
        refusal: (status, _) => status == 413 ? AiProblem.tooLarge : _refusal(status),
      );
      finish(problem);
      return answer ?? failed(problem!);
    }
    if (path != '/v1/extract') throw ArgumentError.value(path, 'path', 'This has no form');
    final clock = Stopwatch()..start();

    Future<(A?, AiProblem?)> send<A extends Object>(
      http.BaseRequest request,
      A? Function(Object? answer) read, {
      AiProblem Function(int status) refusal = _refusal,
    }) async {
      final left = timeout - clock.elapsed;
      if (!identical(started, session)) return (null, AiProblem.notConnected);
      if (left <= Duration.zero) return (null, AiProblem.noAnswer);
      return Connection.sendOnce(
        client,
        request..headers['api-subscription-key'] = key,
        timeout: left,
        read: read,
        refusal: (status, _) => refusal(status),
      );
    }

    Future<(T?, AiProblem?)> run() async {
      final (job, refused) = await send(
        Connection.form(_jobs.resolve('extract'), prompts.extractForm(fields['kind']!), files)
          ..headers['idempotency-key'] = _newKey(),
        (answer) => switch (answer) {
          {'job_id': final String id} when _jobId.hasMatch(id) => id,
          _ => null,
        },
        refusal: (status) => switch (status) {
          413 => AiProblem.tooLarge,
          400 || 415 || 422 => AiProblem.unreadable,
          _ => _refusal(status),
        },
      );
      if (job == null) return (null, refused);

      // The pages are paid for by now, so a dropped question isn't the end.
      var dropped = 0;
      int? pages;
      while (pages == null) {
        await Future<void>.delayed(pollEvery);
        final (now, problem) = await send(
          http.Request('GET', _jobs.resolve('$job/status')),
          (answer) => switch (answer) {
            {'status': final String status} => (
              status,
              switch (answer) {
                {'usage': {'pages_succeeded': final int pages}} => pages,
                _ => 0,
              },
            ),
            _ => null,
          },
        );
        if (now == null) {
          if (problem == AiProblem.notConnected || ++dropped > 2) return (null, problem);
          continue;
        }
        dropped = 0;
        switch (now.$1) {
          case 'completed' || 'partially_completed':
            pages = now.$2;
          case 'failed' || 'rejected' || 'cancelled':
            return (null, AiProblem.unreadable);
        }
      }
      return send(
        http.Request('GET', _jobs.resolve('$job/results')),
        (answer) => switch (answer) {
          {'result': final Object result} => read({
            'result': result,
            'annotations': (answer as Map<String, Object?>)['annotations'] ?? <String, Object?>{},
            'pages': pages,
          }),
          _ => null,
        },
      );
    }

    final (answer, problem) = await run();
    finish(problem);
    return answer ?? failed(problem!);
  }

  static final _jobId = RegExp(r'^[A-Za-z0-9_-]{1,80}$');

  /// So that a submission Sarvam sees twice starts one job.
  static String _newKey() {
    final random = Random.secure();
    return [for (var i = 0; i < 16; i++) random.nextInt(256).toRadixString(16).padLeft(2, '0')]
        .join();
  }

  /// Prism's answers in the order of the pairs. One that is missing stops the list, so it is refused.
  static List<Object?> _decided(Object? reply) {
    final answers = switch (reply) {
      {'answers': final Map<String, Object?> answers} => answers,
      _ => const <String, Object?>{},
    };
    return [
      for (var i = 0; i < answers.length; i++)
        switch (answers[SarvamPrompts.pairName(i)]) {
          {'noul': final num sure} => sure,
          _ => null,
        },
    ];
  }

  /// The gateway's shape. An output that Sarvam couldn't finish is left out.
  static Object? _heard(Object? reply) => switch (reply) {
    final Map<String, Object?> heard => {
      'text': heard['text'],
      'transcript': heard['transcript'],
      'degraded': heard['degraded'],
      'language_code': heard['language_code'],
      'output': switch (heard['output']) {
        {'degraded': null, 'text': final String output} => output,
        _ => null,
      },
    },
    _ => null,
  };

  static Object? _spoken(Object? reply) => switch (reply) {
    {'audios': [final String audio, ...]} => {'format': 'mp3', 'audio': audio},
    _ => null,
  };

  /// The model's finished answer. Its reasoning is ignored, and a cut-off answer is refused.
  static String? _content(Object? reply) => switch (reply) {
    {'choices': [{'finish_reason': 'stop', 'message': {'content': final String content}}, ...]} =>
      content,
    _ => null,
  };
}
