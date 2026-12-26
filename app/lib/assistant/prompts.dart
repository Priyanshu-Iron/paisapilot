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
    final part = _part(path == '/v1/classify' ? 'classify' : 'strategy');
    return jsonEncode({
      'model': _prompts['model'],
      'messages': [
        {'role': 'system', 'content': instructions(path, approved)},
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

  String _strategy(Object? situation) {
    String describe(Iterable<Map<String, dynamic>> items, String text) =>
        [for (final item in items) '- ${item['code']}: ${item[text]}'].join('\n');
    final fitting =
        _items('situations').firstWhere((s) => s['code'] == situation)['strategies']
            as List<dynamic>;
    final filled = {
      'min_steps': '${_strategies['min_steps']}',
      'max_steps': '${_strategies['max_steps']}',
      'situations': describe(_items('situations'), 'label'),
      'obstacles': describe(_items('obstacles'), 'label'),
      'priorities': describe(_items('priorities'), 'label'),
      'reasons': describe(_items('reasons'), 'text'),
      'tradeoffs': describe(_items('tradeoffs'), 'text'),
      'strategies': describe(
        _items('strategies').where((s) => fitting.contains(s['code'])),
        'title',
      ),
    };
    return filled.entries.fold(
      _part('strategy')['instructions'] as String,
      (text, part) => text.replaceAll('{${part.key}}', part.value),
    );
  }
}
