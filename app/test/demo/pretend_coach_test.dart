import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/assistant/capture_client.dart';
import 'package:paisapilot/assistant/gateway.dart';
import 'package:paisapilot/assistant/strategy_client.dart';
import 'package:paisapilot/demo/demo.dart';
import 'package:paisapilot/demo/pretend_sarvam.dart';
import 'package:paisapilot/domain/coach.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/insights.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/strategy.dart';

import '../domain/insights_test.dart' show paid;
import '../shared.dart';

/// The web demo's prepared answers go through the same checks as real ones.
void main() {
  final week = Demo.fromJson(canonicalWeek);
  final later = Demo.fromJson(followupFortnight);

  MoneyPicture look(Demo until, Span span) {
    final ledger = Ledger.resolve(
      [...week.entries, if (until == later) ...later.entries],
      rules: const {},
      hints: hints,
    );
    return MoneyPicture.of(
      ledger,
      Insights.of(ledger, span, now: until.now),
      now: until.now,
      canChange: strategies.canChange,
    );
  }

  test('every question the sample can ask gets an answer that passes', () async {
    final pretend = PretendSarvam(
      hints: hints,
      strategies: readShared('strategies.json'),
      wait: Duration.zero,
    );
    final assistant = AssistantConnection(
      address: PretendSarvam.address,
      newClient: pretend.client,
      store: MemoryCodeStore(),
      offersTrial: true,
    );
    expect(await assistant.startTrial(), isNull);
    final client = StrategyClient(assistant, catalog: strategies);
    final asked = <String>[];
    for (final until in [week, later]) {
      for (final span in Span.values) {
        final picture = look(until, span);
        for (final question in MoneyQuestion.values) {
          final request = strategies.coach(question, picture);
          if (request == null) continue;
          final outcome = await client.askCoach(request);
          expect(outcome, isA<CaptureAnswer<CoachAnswer>>(), reason: request.body);
          asked.add(question.name);
        }
      }
    }
    expect(asked, contains('start'));
    expect(asked, contains('changed'), reason: 'three weeks on, there is something to compare');
    expect(asked.length, lessThanOrEqualTo(AssistantConnection.trialRequests));
  });

  test('says it isn’t enough when much still has to be checked', () async {
    final pretend = PretendSarvam(
      hints: hints,
      strategies: readShared('strategies.json'),
      wait: Duration.zero,
    );
    final assistant = AssistantConnection(
      address: PretendSarvam.address,
      newClient: pretend.client,
      store: MemoryCodeStore(),
      offersTrial: true,
    );
    await assistant.startTrial();
    final ledger = Ledger.resolve(
      [...week.entries, paid('11-18', 'Rowan', 5000, kind: EntryKind.unknown)],
      rules: const {},
      hints: hints,
    );
    final picture = MoneyPicture.of(
      ledger,
      Insights.of(ledger, Span.month, now: week.now),
      now: week.now,
      canChange: strategies.canChange,
    );
    final outcome = await StrategyClient(
      assistant,
      catalog: strategies,
    ).askCoach(strategies.coach(MoneyQuestion.start, picture)!);
    final answer = (outcome as CaptureAnswer<CoachAnswer>).value;
    expect((answer.focus, answer.finding, answer.steps.length), (null, 'not_enough', 0));
    expect(answer.evidence, ['waiting']);
  });
}
