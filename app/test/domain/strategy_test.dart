import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/domain/strategy.dart';

import '../shared.dart';

StrategyQuestion? ask(Object? situation, Object? obstacle, Object? priority) =>
    strategies.question(situation: '$situation', obstacle: '$obstacle', priority: '$priority');

final question = ask('cafe_visits', 'habit', 'keep_enjoying')!;

Iterable<StrategyQuestion> everyQuestion() sync* {
  for (final s in strategies.situations) {
    for (final o in strategies.obstacles) {
      for (final p in strategies.priorities) {
        yield ask(s.code, o.code, p.code)!;
      }
    }
  }
}

void main() {
  test('only listed codes make a question, each from its own list', () {
    expect(ask('Neem Café', 'habit', 'keep_enjoying'), isNull);
    expect(ask('Café visits', 'habit', 'keep_enjoying'), isNull);
    expect(ask('cafe_visits', 'I spent 250', 'keep_enjoying'), isNull);
    expect(ask('habit', 'cafe_visits', 'keep_enjoying'), isNull);
    expect(ask('cafe_visits', 'habit', '25000'), isNull);
  });

  test('every message the app could ever send is three generic codes', () {
    final bodies = {for (final q in everyQuestion()) q.body};
    expect(bodies, hasLength(75));
    for (final body in bodies) {
      expect((jsonDecode(body) as Map).keys, ['situation', 'obstacle', 'priority']);
      expect(body, matches(RegExp(r'^\{("[a-z_]+":"[a-z_]+",?){3}\}$')));
    }
  });

  test('the shared request cases match what the app sends', () {
    for (final example in maps(strategyContract['valid_requests'])) {
      final body = example['body'] as Map<String, dynamic>;
      expect(ask(body['situation'], body['obstacle'], body['priority'])!.body, jsonEncode(body));
    }
  });

  test('the built-in guide always has a plan that starts with the obstacle', () {
    final starts = {
      for (final r in maps(readShared('strategies.json')['reasons'])) r['code']: r['text'],
    };
    for (final q in everyQuestion()) {
      final steps = strategies.guide(q);
      expect(steps.length, inInclusiveRange(2, 3), reason: q.body);
      expect(steps.map((s) => s.title).toSet(), hasLength(steps.length));
      expect(steps.first.reason, starts['handles_obstacle'], reason: q.body);
    }
    expect(strategies.guide(question).map((s) => s.title), [
      'Pick fixed days for it',
      'Do it a little less often',
      'Set a cap before you start',
    ]);
  });

  for (final example in maps(strategyContract['valid_results'])) {
    test('reads an answer with ${example['name']}', () {
      final sent = maps((example['body'] as Map<String, dynamic>)['steps']);
      final steps = strategies.read(question, example['body'])!;
      expect(steps, hasLength(sent.length));
      final shown = '${steps.map((s) => '${s.title} ${s.detail} ${s.reason} ${s.tradeoff}')}';
      expect(shown, isNot(contains('_')), reason: 'people see words, not codes');
    });
  }

  for (final example in maps(strategyContract['invalid_results'])) {
    test('ignores an answer with ${example['name']}', () {
      expect(strategies.read(question, example['body']), isNull);
    });
  }

  test('nothing written in the vocabulary promises an amount', () {
    expect(
      jsonEncode(readShared('strategies.json')['strategies']),
      isNot(matches(RegExp('[0-9₹]'))),
    );
  });
}
