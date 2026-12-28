import '../domain/strategy.dart';
import 'capture_client.dart';
import 'connection.dart';

sealed class StrategyOutcome {
  const StrategyOutcome();
}

/// Steps to consider. Nothing in the ledger or the savings plan has changed.
class StrategyAnswer extends StrategyOutcome {
  const StrategyAnswer(this.steps);
  final List<StrategyStep> steps;
}

class StrategyFailed extends StrategyOutcome {
  const StrategyFailed(this.problem);
  final AiProblem problem;
}

/// The assistant was turned off or the ledger was erased while the answer was on its way.
class StrategyStale extends StrategyOutcome {
  const StrategyStale();
}

/// Asks Sarvam, through whichever route the person chose, how to approach a general situation.
class StrategyClient {
  StrategyClient(
    this._route, {
    required this._catalog,
    // The model reasons before it answers, which takes several seconds.
    this.timeout = const Duration(seconds: 45),
  });

  final Connection _route;
  final StrategyCatalog _catalog;
  final Duration timeout;

  Future<StrategyOutcome> ask(StrategyQuestion question) => _route.post<StrategyOutcome>(
    '/v1/strategy',
    question.body,
    timeout: timeout,
    read: (answer) => switch (_catalog.read(question, answer)) {
      final steps? => StrategyAnswer(steps),
      null => null,
    },
    failed: StrategyFailed.new,
  );

  /// Asks one question from Ask your money, with rounded facts.
  Future<CaptureOutcome<CoachAnswer>> askCoach(CoachRequest request) =>
      _route.post<CaptureOutcome<CoachAnswer>>(
        '/v1/coach',
        request.body,
        timeout: timeout,
        read: (answer) => switch (_catalog.readCoach(request, answer)) {
          final checked? => CaptureAnswer(checked),
          null => null,
        },
        failed: CaptureFailed.new,
      );
}
