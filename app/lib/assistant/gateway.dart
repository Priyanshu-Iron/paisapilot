import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

enum AiProblem {
  invalidHints('Choose one or more distinct words from the list.'),
  offline('You appear to be offline. Nothing changed.'),
  notConnected('The assistant isn’t connected.'),
  limitReached('The assistant has reached its limit for now.'),
  noAnswer('No answer came back. Your message may have been received.'),
  invalidAnswer('The answer didn’t pass our checks, so it was ignored.');

  const AiProblem(this.text);
  final String text;
}

/// The one way to reach the PaisaPilot gateway. Makes one request per call and never retries.
class Gateway {
  Gateway(this._address, this._http) {
    final onThisComputer = const {'localhost', '127.0.0.1'}.contains(_address.host);
    if (_address.scheme != 'https' && !(_address.scheme == 'http' && onThisComputer)) {
      throw ArgumentError('The gateway must use https.');
    }
  }

  final Uri _address;
  final http.Client _http;

  /// Sends [body] exactly as it is. [read] checks the answer and returns null to refuse it.
  Future<T> post<T extends Object>(
    String path,
    String body, {
    required Duration timeout,
    required T? Function(Object? answer) read,
    required T Function(AiProblem problem) failed,
  }) async {
    final request = http.Request('POST', _address.resolve(path))
      ..followRedirects = false
      ..headers['content-type'] = 'application/json'
      ..bodyBytes = utf8.encode(body);
    try {
      final response = await _http.send(request).then(http.Response.fromStream).timeout(timeout);
      // JSON is always UTF-8, whatever the headers say.
      final Object? answer = jsonDecode(utf8.decode(response.bodyBytes));
      return response.statusCode == 200
          ? read(answer) ?? failed(AiProblem.invalidAnswer)
          : failed(_problem(answer));
    } on TimeoutException {
      return failed(AiProblem.noAnswer);
    } on http.ClientException {
      return failed(AiProblem.offline);
    } on FormatException {
      return failed(AiProblem.invalidAnswer);
    }
  }

  static AiProblem _problem(Object? body) => switch (body) {
    {'error': 'ai_disabled' || 'ai_unavailable' || 'invalid_request'} => AiProblem.notConnected,
    {'error': 'credits_exhausted' || 'rate_limited'} => AiProblem.limitReached,
    {'error': 'invalid_model_output'} => AiProblem.invalidAnswer,
    _ => AiProblem.noAnswer,
  };
}
