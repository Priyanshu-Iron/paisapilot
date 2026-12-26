import 'dart:convert';

/// Something the person can pick. The label is from the shared list.
final class StrategyOption {
  const StrategyOption._(this.code, this.label);
  final String code;
  final String label;
}

/// A general situation, what gets in the way and what matters most.
///
/// Only [StrategyCatalog.question] makes one, and only from listed codes, so it has nowhere to
/// hold a shop, an amount or a date.
final class StrategyQuestion {
  const StrategyQuestion._(this.situation, this.obstacle, this.priority);
  final StrategyOption situation;
  final StrategyOption obstacle;
  final StrategyOption priority;

  /// The full request body. What is previewed is this string, and this string is what is sent.
  String get body => jsonEncode({
    'situation': situation.code,
    'obstacle': obstacle.code,
    'priority': priority.code,
  });
}

/// One thing to try, in the app's own words. Never carries an amount.
final class StrategyStep {
  const StrategyStep._(this.title, this.detail, this.reason, this.tradeoff);
  final String title;
  final String detail;
  final String reason;
  final String tradeoff;
}

typedef _Strategy = ({
  String title,
  String detail,
  Set<String> helps,
  Set<String> suits,
  String tradeoff,
});

/// Everything a strategy question or answer can say, read from the shared list.
final class StrategyCatalog {
  StrategyCatalog._({
    required this.situations,
    required this.obstacles,
    required this.priorities,
    required this._fitting,
    required this._strategies,
    required this._reasons,
    required this._tradeoffs,
    required this._minSteps,
    required this._maxSteps,
  });

  factory StrategyCatalog.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> items(String group) =>
        (json[group] as List<dynamic>).cast<Map<String, dynamic>>();
    List<String> codes(Object? list) => (list! as List<dynamic>).cast<String>();
    List<StrategyOption> options(String group) => List.unmodifiable([
      for (final i in items(group)) StrategyOption._(i['code'] as String, i['label'] as String),
    ]);
    Map<String, String> texts(String group) => {
      for (final i in items(group)) i['code'] as String: i['text'] as String,
    };
    return StrategyCatalog._(
      situations: options('situations'),
      obstacles: options('obstacles'),
      priorities: options('priorities'),
      fitting: {for (final s in items('situations')) s['code'] as String: codes(s['strategies'])},
      strategies: {
        for (final s in items('strategies'))
          s['code'] as String: (
            title: s['title'] as String,
            detail: s['detail'] as String,
            helps: codes(s['helps']).toSet(),
            suits: codes(s['suits']).toSet(),
            tradeoff: s['tradeoff'] as String,
          ),
      },
      reasons: texts('reasons'),
      tradeoffs: texts('tradeoffs'),
      minSteps: json['min_steps'] as int,
      maxSteps: json['max_steps'] as int,
    );
  }

  final List<StrategyOption> situations;
  final List<StrategyOption> obstacles;
  final List<StrategyOption> priorities;

  /// The strategies that make sense in each situation.
  final Map<String, List<String>> _fitting;
  final Map<String, _Strategy> _strategies;
  final Map<String, String> _reasons;
  final Map<String, String> _tradeoffs;
  final int _minSteps;
  final int _maxSteps;

  /// Null unless every code is in its own list.
  StrategyQuestion? question({
    required String situation,
    required String obstacle,
    required String priority,
  }) {
    StrategyOption? find(List<StrategyOption> options, String code) =>
        options.where((o) => o.code == code).firstOrNull;
    final s = find(situations, situation);
    final o = find(obstacles, obstacle);
    final p = find(priorities, priority);
    return s == null || o == null || p == null ? null : StrategyQuestion._(s, o, p);
  }

  /// The plan built into the app. It needs no connection and is the same every time.
  List<StrategyStep> guide(StrategyQuestion question) {
    final ranked = <({String code, int score, String reason})>[];
    for (final code in _fitting[question.situation.code]!) {
      final strategy = _strategies[code]!;
      final helps = strategy.helps.contains(question.obstacle.code);
      final suits = strategy.suits.contains(question.priority.code);
      if (helps || suits) {
        ranked.add((
          code: code,
          score: (helps ? 2 : 0) + (suits ? 1 : 0),
          reason: helps ? 'handles_obstacle' : 'fits_priority',
        ));
      }
    }
    // Taking each score in turn keeps the listed order between equals.
    return [
      for (final score in [3, 2, 1])
        for (final r in ranked)
          if (r.score == score) _step(r.code, r.reason, _strategies[r.code]!.tradeoff),
    ].take(_maxSteps).toList();
  }

  /// Checks an answer again on this device, in case the gateway is wrong or out of date. Null
  /// unless every step is listed, fits the situation and adds up to a plan.
  List<StrategyStep>? read(StrategyQuestion question, Object? answer) {
    if (answer is! Map<String, dynamic> || answer.length != 1) return null;
    final steps = answer['steps'];
    if (steps is! List<dynamic> || steps.length < _minSteps || steps.length > _maxSteps) {
      return null;
    }
    final used = <String>{};
    final plan = <StrategyStep>[];
    for (final step in steps) {
      if (step is! Map<String, dynamic> || step.length != 3) return null;
      final code = step['strategy'];
      final reason = step['reason'];
      final tradeoff = step['tradeoff'];
      if (code is! String ||
          !_fitting[question.situation.code]!.contains(code) ||
          !used.add(code) ||
          !_reasons.containsKey(reason) ||
          !_tradeoffs.containsKey(tradeoff) ||
          (plan.isEmpty && reason == 'supports_first')) {
        return null;
      }
      plan.add(_step(code, reason as String, tradeoff as String));
    }
    return plan;
  }

  StrategyStep _step(String code, String reason, String tradeoff) {
    final strategy = _strategies[code]!;
    return StrategyStep._(
      strategy.title,
      strategy.detail,
      _reasons[reason]!,
      _tradeoffs[tradeoff]!,
    );
  }
}
