import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/entry.dart';
import '../domain/purpose_hints.dart';

enum AiReason {
  clearPurpose('clear_purpose', 'These words name the category.'),
  likelyPurpose('likely_purpose', 'This is the most likely use.'),
  ambiguous('ambiguous', 'More than one category fits.'),
  notEnoughInformation('not_enough_information', 'The words say too little.');

  const AiReason(this.code, this.text);
  final String code;

  /// Shown to the person. The model only picks a code, it never writes this.
  final String text;
}

enum AiProblem {
  invalidHints('Choose one or more distinct words from the list.'),
  offline('You appear to be offline. Nothing changed.'),
  notConnected('The assistant isn’t connected.'),
  limitReached('The assistant has reached its limit for now.'),
  noAnswer('No answer came back. Your words may have been received.'),
  invalidAnswer('The answer didn’t pass our checks, so it was ignored.');

  const AiProblem(this.text);
  final String text;
}

sealed class AiOutcome {
  const AiOutcome();
}

/// A category for the person to confirm. It has not been applied.
class AiSuggestion extends AiOutcome {
  const AiSuggestion(this.category, this.reason);
  final Category category;
  final AiReason reason;
}

class AiUnsure extends AiOutcome {
  const AiUnsure(this.reason);
  final AiReason reason;
}

class AiFailed extends AiOutcome {
  const AiFailed(this.problem);
  final AiProblem problem;
}

/// The entry changed while the answer was on its way, so the answer was dropped.
class AiStale extends AiOutcome {
  const AiStale();
}

/// The full request body. What is previewed is this string, and this string is what is sent.
String requestBody(List<String> hints) => jsonEncode({'hints': hints});

/// Talks to the PaisaPilot gateway. Makes one request per call and never retries.
class ClassifyClient {
  ClassifyClient(
    this._gateway,
    this._http, {
    required this._catalog,
    this.timeout = const Duration(seconds: 20),
  }) {
    final onThisComputer = const {'localhost', '127.0.0.1'}.contains(_gateway.host);
    if (_gateway.scheme != 'https' && !(_gateway.scheme == 'http' && onThisComputer)) {
      throw ArgumentError('The gateway must use https.');
    }
  }

  final PurposeHints _catalog;
  final Uri _gateway;
  final http.Client _http;
  final Duration timeout;

  Future<AiOutcome> classify(List<String> hints) async {
    final words = List<String>.unmodifiable(hints);
    if (!_catalog.accepts(words)) return const AiFailed(AiProblem.invalidHints);
    final request = http.Request('POST', _gateway.resolve('/v1/classify'))
      ..followRedirects = false
      ..headers['content-type'] = 'application/json'
      ..bodyBytes = utf8.encode(requestBody(words));
    try {
      final response = await _http.send(request).then(http.Response.fromStream).timeout(timeout);
      final Object? body = jsonDecode(response.body);
      return response.statusCode == 200 ? _read(body) : AiFailed(_problem(body));
    } on TimeoutException {
      return const AiFailed(AiProblem.noAnswer);
    } on http.ClientException {
      return const AiFailed(AiProblem.offline);
    } on FormatException {
      return const AiFailed(AiProblem.invalidAnswer);
    }
  }

  /// Checks the answer again on the phone, in case the gateway is wrong or out of date.
  static AiOutcome _read(Object? body) {
    const invalid = AiFailed(AiProblem.invalidAnswer);
    if (body is! Map<String, dynamic> || body.length != 3) return invalid;
    final category = Category.values.where((c) => c.name == body['category']).firstOrNull;
    final reason = AiReason.values.where((r) => r.code == body['reason']).firstOrNull;
    final needsReview = body['needs_review'];
    if (category == null || reason == null || needsReview is! bool) return invalid;
    if (needsReview) return AiUnsure(reason);
    final unsure =
        category == Category.uncategorised ||
        reason == AiReason.ambiguous ||
        reason == AiReason.notEnoughInformation;
    return unsure ? invalid : AiSuggestion(category, reason);
  }

  static AiProblem _problem(Object? body) => switch (body) {
    {'error': 'ai_disabled' || 'ai_unavailable' || 'invalid_request'} => AiProblem.notConnected,
    {'error': 'credits_exhausted' || 'rate_limited'} => AiProblem.limitReached,
    {'error': 'invalid_model_output'} => AiProblem.invalidAnswer,
    _ => AiProblem.noAnswer,
  };
}
