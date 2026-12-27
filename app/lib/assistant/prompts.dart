import 'dart:convert';

/// The fixed part of each request to Sarvam, for a phone that sends its own.
///
/// The gateway holds the same files, and tests on both sides compare whole requests with the same
/// examples. Nothing here comes from the person.
final class SarvamPrompts {
  SarvamPrompts({required this._prompts, required this._strategies, required this._capture});

  /// `prompts.json`, `strategies.json` and `capture.json`, as they are.
  final Map<String, dynamic> _prompts;
  final Map<String, dynamic> _strategies;
  final Map<String, dynamic> _capture;

  /// What Document AI Extract gets with the files. There is no `model`, because Sarvam refuses the
  /// name it uses elsewhere.
  Map<String, String> extractForm(String kind) {
    final rules = _capture['extract'] as Map<String, dynamic>;
    final asked = rules[kind] as Map<String, dynamic>;
    return {
      'schema': jsonEncode(asked['schema']),
      'instructions': asked['instructions'] as String,
      for (final name in const ['language', 'mode', 'output_format']) name: rules[name] as String,
    };
  }

  /// What Dictate gets with a recording.
  Map<String, String> dictateForm() =>
      (_capture['dictate'] as Map<String, dynamic>).cast<String, String>();

  /// What Bulbul gets for [approved], the text and its language. Bulbul and Dictate name Odia
  /// differently.
  Map<String, dynamic> _speech(String approved) {
    final rules = _capture['speech'] as Map<String, dynamic>;
    final asked = jsonDecode(approved) as Map<String, dynamic>;
    final said = asked['language_code'] as String;
    final language = (rules['language_codes'] as Map<String, dynamic>)[said] ?? said;
    return {
      'text': asked['text'],
      'language_code': language,
      'speaker': (rules['voices'] as Map<String, dynamic>)[language],
      'model': rules['model'],
      'output_audio_codec': rules['codec'],
    };
  }

  /// The question for Sarvam Prism about [approved] pairs, each under a name of its own.
  Map<String, dynamic> _decide(String approved) {
    final rules = _capture['decide'] as Map<String, dynamic>;
    final pairs = (jsonDecode(approved) as Map<String, dynamic>)['pairs'] as List<dynamic>;
    return {
      'model': rules['model'],
      'state': {for (final (i, pair) in pairs.indexed) pairName(i): pair},
      'questions': {
        for (var i = 0; i < pairs.length; i++)
          pairName(i): {
            'type': 'noul',
            'instructions': (rules['instructions'] as String).replaceAll('{n}', pairName(i)),
            'criteria': rules['criteria'],
          },
      },
    };
  }

  static String pairName(int index) => 'pair_${index + 1}';

  /// What Sarvam is told to do with [approved], the previewed message. For files that is their kind.
  String instructions(String path, String approved) => switch (path) {
    '/v1/classify' => _part('classify')['instructions'] as String,
    '/v1/strategy' => _strategy((jsonDecode(approved) as Map<String, dynamic>)['situation']),
    '/v1/insights' => _insights(
      (jsonDecode(approved) as Map<String, dynamic>)['spending'] as List<dynamic>,
    ),
    '/v1/extract' =>
      '${extractForm(approved)['instructions']}\n\n${extractForm(approved)['schema']}',
    '/v1/decide' => jsonEncode(_decide(approved)['questions']),
    '/v1/dictate' => dictateForm()['output_rules']!,
    _ => throw ArgumentError.value(path, 'path', 'Sarvam isn’t asked this'),
  };

  /// The whole request body. [approved] goes in it as it was previewed.
  String body(String path, String approved) {
    if (path == '/v1/decide') return jsonEncode(_decide(approved));
    if (path == '/v1/tts') return jsonEncode(_speech(approved));
    final told = instructions(path, approved);
    // The rest are named after their path.
    final part = _part(path.split('/').last);
    return jsonEncode({
      'model': _prompts['model'],
      'messages': [
        {'role': 'system', 'content': told},
        {'role': 'user', 'content': approved},
      ],
      'temperature': 0,
      'reasoning_effort': part['reasoning_effort'],
      'max_tokens': part['max_tokens'],
      'response_format': ?part['response_format'],
    });
  }

  Map<String, dynamic> _part(String name) => _prompts[name] as Map<String, dynamic>;

  List<Map<String, dynamic>> _items(String group) =>
      (_strategies[group] as List<dynamic>).cast<Map<String, dynamic>>();

  static String _describe(Iterable<Map<String, dynamic>> items, String text) =>
      [for (final item in items) '- ${item['code']}: ${item[text]}'].join('\n');

  String _filled(String name, Map<String, String> parts) => parts.entries.fold(
    _part(name)['instructions'] as String,
    (text, part) => text.replaceAll('{${part.key}}', part.value),
  );

  String _insights(List<dynamic> spending) {
    final rules = _strategies['insights'] as Map<String, dynamic>;
    List<Map<String, dynamic>> items(String group) =>
        (rules[group] as List<dynamic>).cast<Map<String, dynamic>>();
    final all = {
      for (final c in items('categories'))
        c['code']: (c['strategies'] as List<dynamic>).cast<String>(),
    };
    final fitting = {
      for (final share in spending)
        if (all[(share as Map<String, dynamic>)['category']] case final codes?
            when codes.isNotEmpty)
          share['category']: codes,
    };
    final offered = {for (final codes in fitting.values) ...codes};
    return _filled('insights', {
      'steps': '${rules['steps']}',
      'trends': _describe(items('trends'), 'text'),
      'reasons': _describe(items('reasons'), 'text'),
      'strategies': _describe(
        _items('strategies').where((s) => offered.contains(s['code'])),
        'title',
      ),
      'categories': [
        for (final MapEntry(:key, :value) in fitting.entries) '- $key: ${value.join(', ')}',
      ].join('\n'),
    });
  }

  String _strategy(Object? situation) {
    final fitting =
        _items('situations').firstWhere((s) => s['code'] == situation)['strategies']
            as List<dynamic>;
    return _filled('strategy', {
      'min_steps': '${_strategies['min_steps']}',
      'max_steps': '${_strategies['max_steps']}',
      'situations': _describe(_items('situations'), 'label'),
      'obstacles': _describe(_items('obstacles'), 'label'),
      'priorities': _describe(_items('priorities'), 'label'),
      'reasons': _describe(_items('reasons'), 'text'),
      'tradeoffs': _describe(_items('tradeoffs'), 'text'),
      'strategies': _describe(
        _items('strategies').where((s) => fitting.contains(s['code'])),
        'title',
      ),
    });
  }
}
