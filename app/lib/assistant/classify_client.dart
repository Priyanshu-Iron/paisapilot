import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/entry.dart';
import '../domain/purpose_hints.dart';
import 'gateway.dart';

export 'gateway.dart' show AiProblem;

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

/// Asks Sarvam, through the gateway, for a category.
class ClassifyClient {
  ClassifyClient(
    Uri gateway,
    http.Client client, {
    required this._catalog,
    this.timeout = const Duration(seconds: 20),
  }) : _gateway = Gateway(gateway, client);

  final PurposeHints _catalog;
  final Gateway _gateway;
  final Duration timeout;

  Future<AiOutcome> classify(List<String> hints) async {
    final words = List<String>.unmodifiable(hints);
    if (!_catalog.accepts(words)) return const AiFailed(AiProblem.invalidHints);
    return _gateway.post<AiOutcome>(
      '/v1/classify',
      requestBody(words),
      timeout: timeout,
      read: _read,
      failed: AiFailed.new,
    );
  }

  /// Checks the answer again on the phone, in case the gateway is wrong or out of date.
  static AiOutcome? _read(Object? body) {
    if (body is! Map<String, dynamic> || body.length != 3) return null;
    final category = Category.values.where((c) => c.name == body['category']).firstOrNull;
    final reason = AiReason.values.where((r) => r.code == body['reason']).firstOrNull;
    final needsReview = body['needs_review'];
    if (category == null || reason == null || needsReview is! bool) return null;
    if (needsReview) return AiUnsure(reason);
    final unsure =
        category == Category.uncategorised ||
        reason == AiReason.ambiguous ||
        reason == AiReason.notEnoughInformation;
    return unsure ? null : AiSuggestion(category, reason);
  }
}
