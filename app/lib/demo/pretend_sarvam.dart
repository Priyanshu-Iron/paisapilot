import 'dart:convert';

import 'package:http/http.dart' as http;

import '../assistant/gateway.dart';
import '../domain/entry.dart';
import '../domain/purpose_hints.dart';
import '../domain/strategy.dart';

/// Stands in for Sarvam and the PaisaPilot gateway inside the page. It opens no connection.
///
/// The app's own clients talk to it, so previews, approvals, checks and the trial count work as
/// on a phone. The answers follow the shared lists, and the screens call them prepared examples.
class PretendSarvam {
  PretendSarvam({
    required this.hints,
    required this._strategies,
    this.wait = const Duration(milliseconds: 700),
  });

  final PurposeHints hints;

  /// Long enough to see that something is being asked.
  final Duration wait;

  /// `strategies.json`, as it is.
  final Map<String, dynamic> _strategies;

  /// `.invalid` can never be a real site.
  static final address = Uri.parse('https://sample-gateway.invalid');

  /// Made up. It only has the shape the app accepts.
  static const key = 'pretend-key-for-the-web-demo';
  static const _pass = 'trial-2222-2222-2222-2222-2222-2222-2222';

  var _left = AssistantConnection.trialRequests;

  http.Client client() => _PretendClient(_answer);

  Future<http.Response> _answer(http.Request request) async {
    await Future<void>.delayed(wait);
    if (request.url.host != address.host) {
      final asked = jsonDecode(request.body) as Map<String, dynamic>;
      final messages = asked['messages'] as List<dynamic>;
      final approved = (messages.last as Map<String, dynamic>)['content'] as String;
      return _json({
        'choices': [
          {
            'finish_reason': 'stop',
            'message': {'content': jsonEncode(_reply(approved))},
          },
        ],
      });
    }
    switch (request.url.path) {
      case '/v1/trial':
        _left = AssistantConnection.trialRequests;
        return _json({'token': _pass, 'left': _left});
      case '/v1/status':
        return _counted({'assistant': 'ready'});
    }
    if (_left == 0) return _counted({'error': 'trial_used'}, 403);
    _left--;
    return _counted(_reply(request.body));
  }

  http.Response _counted(Object body, [int status = 200]) =>
      _json(body, status, {'x-trial-left': '$_left'});

  static http.Response _json(Object body, [int status = 200, Map<String, String>? headers]) =>
      http.Response(jsonEncode(body), status, headers: headers ?? const {});

  Map<String, Object?> _reply(String approved) => switch (jsonDecode(approved)) {
    {'hints': final List<dynamic> words} => _category(words.cast<String>()),
    {'situation': final String s, 'obstacle': final String o, 'priority': final String p} => _plan(
      s,
      o,
      p,
    ),
    final Map<String, dynamic> asked when asked.containsKey('question') => _coach(asked),
    _ => const {},
  };

  /// The first true finding for the largest category that has one, and two steps for it. If more
  /// than a quarter still has to be checked, it says that isn't enough.
  Map<String, Object?> _coach(Map<String, dynamic> asked) {
    final facts = (asked['facts'] as List<dynamic>).cast<Map<String, dynamic>>();
    final unsure = [
      for (final fact in facts)
        if (const {'waiting', 'unsorted'}.contains(fact['fact']) && (fact['share'] as int) > 25)
          fact['fact'] as String,
    ];
    final rules = _strategies['coach'] as Map<String, dynamic>;
    if (unsure.isNotEmpty) {
      return {'focus': null, 'finding': rules['refusal'], 'evidence': unsure, 'steps': <String>[]};
    }
    final MapEntry(key: focus, value: findings) = StrategyCatalog.choicesIn(
      rules,
      asked,
    ).entries.first;
    final insights = _strategies['insights'] as Map<String, dynamic>;
    final fitting =
        (insights['categories'] as List<dynamic>).cast<Map<String, dynamic>>().firstWhere(
              (c) => c['code'] == focus,
            )['strategies']
            as List<dynamic>;
    return {
      'focus': focus,
      'finding': findings.first,
      'evidence': [focus, for (final fact in facts.take(1)) fact['fact']],
      'steps': fitting.skip(1).take(rules['steps'] as int).toList(),
    };
  }

  /// Words the app's own rules leave open, with a prepared answer for each.
  static const _likely = {
    Category.education: ['print', 'printing', 'xerox', 'photo', 'stationery', 'class', 'classes'],
    Category.shopping: ['bazaar', 'general', 'market', 'mart', 'shop', 'store'],
    Category.utilities: ['gas', 'rent', 'water'],
    Category.entertainment: ['sports'],
    Category.travel: ['bike', 'garage', 'tours'],
  };

  Map<String, Object> _category(List<String> words) {
    final known = hints.localCategory(words.join(' '));
    final likely = {
      for (final MapEntry(key: category, value: listed) in _likely.entries)
        if (words.any(listed.contains)) category,
    };
    final (category, reason) = switch ((known, likely.length)) {
      (final known?, 0) => (known, 'clear_purpose'),
      (null, 1) => (likely.single, 'likely_purpose'),
      _ => (null, 'ambiguous'),
    };
    return {
      'category': (category ?? Category.other).name,
      'reason': reason,
      'needs_review': category == null,
    };
  }

  /// Up to three listed strategies that fit, those that deal with the obstacle first.
  Map<String, Object> _plan(String situation, String obstacle, String priority) {
    Map<String, dynamic> item(String group, String code) => (_strategies[group] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .firstWhere((i) => i['code'] == code);
    final fitting = [
      for (final code in item('situations', situation)['strategies'] as List<dynamic>)
        item('strategies', code as String),
    ];
    bool lists(Map<String, dynamic> strategy, String field, String code) =>
        (strategy[field] as List<dynamic>).contains(code);
    final helps = fitting.where((s) => lists(s, 'helps', obstacle)).toList();
    final suits = fitting.where((s) => !helps.contains(s) && lists(s, 'suits', priority)).toList();
    final rest = fitting.where((s) => !helps.contains(s) && !suits.contains(s));
    final steps = [
      for (final s in helps) (s, 'handles_obstacle'),
      for (final s in suits) (s, 'fits_priority'),
      for (final s in rest) (s, 'easy_start'),
    ].take(helps.length + suits.length > 2 ? 3 : 2);
    return {
      'steps': [
        for (final (strategy, reason) in steps)
          {'strategy': strategy['code'], 'reason': reason, 'tradeoff': strategy['tradeoff']},
      ],
    };
  }
}

class _PretendClient extends http.BaseClient {
  _PretendClient(this._answer);
  final Future<http.Response> Function(http.Request request) _answer;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final answer = await _answer(request as http.Request);
    return http.StreamedResponse(
      http.ByteStream.fromBytes(answer.bodyBytes),
      answer.statusCode,
      headers: answer.headers,
      request: request,
    );
  }
}
