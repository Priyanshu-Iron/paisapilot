import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/assistant/classify_client.dart';
import 'package:paisapilot/assistant/gateway.dart';
import 'package:paisapilot/assistant/strategy_client.dart';
import 'package:paisapilot/demo/pretend_sarvam.dart';

import 'shared.dart';

/// The prepared answers go through the same checks as real ones.
void main() {
  Future<AssistantConnection> trial() async {
    final connection = AssistantConnection(
      address: PretendSarvam.address,
      newClient: PretendSarvam(
        hints: hints,
        strategies: readShared('strategies.json'),
        wait: Duration.zero,
      ).client,
      store: MemoryCodeStore(),
      offersTrial: true,
    );
    expect(await connection.startTrial(), isNull);
    return connection;
  }

  test('all 75 strategy questions get a plan', () async {
    for (final s in strategies.situations) {
      for (final o in strategies.obstacles) {
        final connection = await trial();
        for (final p in strategies.priorities) {
          final question = strategies.question(
            situation: s.code,
            obstacle: o.code,
            priority: p.code,
          )!;
          final answer = await StrategyClient(connection, catalog: strategies).ask(question);
          expect(answer, isA<StrategyAnswer>(), reason: question.body);
        }
      }
    }
  });

  test('every purpose word gets a suggestion or an honest “not sure”', () async {
    var suggested = 0;
    for (final word in hints.catalog) {
      final answer = await ClassifyClient(await trial(), catalog: hints).classify([word]);
      expect(answer, anyOf(isA<AiSuggestion>(), isA<AiUnsure>()), reason: word);
      if (answer is AiSuggestion) suggested++;
    }
    expect(suggested, greaterThan(50));
    final mixed = await ClassifyClient(await trial(), catalog: hints).classify(['chai', 'print']);
    expect(mixed, isA<AiUnsure>());
  });

  test('the pretend trial counts down and ends as a real one does', () async {
    final connection = await trial();
    final ask = ClassifyClient(connection, catalog: hints);
    for (var left = 9; left >= 0; left--) {
      expect(await ask.classify(['chai']), isA<AiSuggestion>());
      expect(connection.trialLeft, left);
    }
    expect(connection.trialOver, isTrue);
    expect(await ask.classify(['chai']), isA<AiFailed>());
  });
}
