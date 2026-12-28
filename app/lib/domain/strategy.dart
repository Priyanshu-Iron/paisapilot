import 'dart:convert';
import 'dart:math';

import 'entry.dart';
import 'coach.dart';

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

/// One listed question and the rounded facts it is about. Only [StrategyCatalog.coach] makes one,
/// and it has nowhere to hold an amount, a shop, a payment app or a date.
final class CoachRequest {
  const CoachRequest._(this._asked, this._choices);

  final Map<String, Object> _asked;

  /// The categories that can be picked, and the findings that are true of each.
  final Map<Category, List<String>> _choices;

  /// The full request body, as for [StrategyQuestion.body].
  String get body => jsonEncode(_asked);

  /// Everything an answer may name as its evidence.
  Set<String> get _sent => {
    for (final s in _asked['spending']! as List<Map<String, Object>>) s['category']! as String,
    for (final f in _asked['facts']! as List<Map<String, Object>>) f['fact']! as String,
  };
}

/// An answer to a [CoachRequest], in the app's own words. It carries no amount: the screen shows
/// the ones it has for [evidence].
final class CoachAnswer {
  const CoachAnswer._(this.focus, this.finding, this.text, this.evidence, this.steps);

  /// Null if there isn't enough to point at one category.
  final Category? focus;

  /// A code, to look up the amounts behind it.
  final String finding;
  final String text;

  /// Codes of the categories and facts it rests on. All of them were in the request.
  final List<String> evidence;
  final List<StrategyStep> steps;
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
    required this._categories,
    required this._coach,
  });

  factory StrategyCatalog.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> maps(Object? list) =>
        (list! as List<dynamic>).cast<Map<String, dynamic>>();
    List<Map<String, dynamic>> items(String group) => maps(json[group]);
    final insights = json['insights'] as Map<String, dynamic>;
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
      categories: {
        for (final c in maps(insights['categories'])) c['code'] as String: codes(c['strategies']),
      },
      coach: json['coach'] as Map<String, dynamic>,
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

  /// The strategies that fit each category. Without any, it isn't something to change.
  final Map<String, List<String>> _categories;
  final Map<String, dynamic> _coach;

  bool canChange(Category category) => _categories[category.name]?.isNotEmpty ?? false;

  /// The categories in [asked] that can be picked, and the findings of its question that are true
  /// of each. [coach] is that part of `strategies.json`. The gateway works out the same.
  static Map<String, List<String>> choicesIn(
    Map<String, dynamic> coach,
    Map<String, dynamic> asked,
  ) {
    List<Map<String, dynamic>> maps(Object? list) =>
        (list! as List<dynamic>).cast<Map<String, dynamic>>();
    final needs = {
      for (final f in maps(coach['findings']))
        f['code'] as String: f['needs'] as Map<String, dynamic>,
    };
    final question = maps(coach['questions']).firstWhere((q) => q['code'] == asked['question']);
    final spending = maps(asked['spending']);
    final largest = spending.fold(0, (most, s) => max(most, s['share'] as int));
    return {
      for (final s in spending)
        if ([
              for (final code in (question['findings'] as List<dynamic>).cast<String>())
                if ((code != 'largest' || s['share'] == largest) &&
                    needs[code]!.entries.every((need) => s[need.key] == need.value))
                  code,
            ]
            case final findings when findings.isNotEmpty)
          s['category'] as String: findings,
    };
  }

  /// Rounds [picture] for [question]. Null if no answer could be true, so nothing is asked.
  ///
  /// What can't be changed, and what the person wants left alone, is one share without a name.
  CoachRequest? coach(MoneyQuestion question, MoneyPicture picture) {
    final step = _coach['share_step'] as int;
    int rounded(int paise, int of) =>
        of <= 0 ? 0 : min(100, (paise * 100 / of / step).round() * step);
    String part(int paise, int of) => paise * 2 >= of
        ? 'most'
        : paise * 4 >= of
        ? 'some'
        : 'none';
    final all = picture.sharedPaise;
    final spending = <Map<String, Object>>[
      for (final c in picture.open)
        if (rounded(c.paise, all) case final share when share > 0)
          {
            'category': c.category.name,
            'share': share,
            'trend': c.trend.code,
            'repeats': part(c.repeatingPaise, c.paise),
            'one_off': part(c.oneOffPaise, c.paise),
          },
    ];
    final goal = picture.goal;
    final facts = <Map<String, Object>>[
      for (final (code, paise, of) in [
        ('fixed', picture.fixed.paise, all),
        ('unsorted', picture.unsorted.paise, all),
        ('waiting', picture.waiting.paise, all),
        ('refunded', picture.refunded.paise, picture.grossPaise),
      ])
        if (rounded(paise, of) case final share when share > 0) {'fact': code, 'share': share},
      if (goal != null)
        {
          'fact': 'goal',
          // Only a goal that is reached is at 100.
          'share': goal.isReached
              ? 100
              : min(100 - step, rounded(goal.asidePaise, goal.targetPaise)),
        },
    ];
    if (!question.goesOut ||
        spending.isEmpty ||
        (question == MoneyQuestion.goal && (goal?.isReached ?? true))) {
      return null;
    }
    final asked = {'question': question.name, 'spending': spending, 'facts': facts};
    final choices = choicesIn(_coach, asked);
    if (choices.isEmpty) return null;
    return CoachRequest._(asked, {
      for (final MapEntry(:key, :value) in choices.entries) Category.values.byName(key): value,
    });
  }

  String _findingText(String code) =>
      (_coach['findings'] as List<dynamic>).cast<Map<String, dynamic>>().firstWhere(
            (f) => f['code'] == code,
          )['text']
          as String;

  /// The app's own answer. It needs no connection and is the same every time: the first finding
  /// of the question that is true of any category, for the category with the most behind it.
  CoachAnswer localCoach(CoachRequest request, MoneyPicture picture) {
    int behind(Category category, String finding) {
      final c = picture.open.firstWhere((c) => c.category == category);
      return switch (finding) {
        'repeats' => c.repeatingPaise,
        'rising' => c.morePaise,
        'one_off' => c.oneOffPaise,
        _ => c.paise,
      };
    }

    final question = (_coach['questions'] as List<dynamic>).cast<Map<String, dynamic>>().firstWhere(
      (q) => q['code'] == request._asked['question'],
    );
    for (final finding in (question['findings'] as List<dynamic>).cast<String>()) {
      final able = [
        for (final MapEntry(:key, :value) in request._choices.entries)
          if (value.contains(finding)) key,
      ];
      if (able.isEmpty) continue;
      final focus = able.reduce((a, b) => behind(b, finding) > behind(a, finding) ? b : a);
      final obstacle = finding == 'repeats' ? 'habit' : 'no_plan';
      final fitting = _categories[focus.name]!;
      final steps = [
        ...fitting.where((s) => _strategies[s]!.helps.contains(obstacle)),
        ...fitting.where((s) => !_strategies[s]!.helps.contains(obstacle)),
      ].take(_coach['steps'] as int);
      return _coachAnswer(focus, finding, [focus.name], steps);
    }
    throw StateError('A request always has a choice.');
  }

  /// Checks an answer again on this device, like [read]. Null unless its finding is true of what
  /// was sent, its evidence was sent and its steps fit.
  CoachAnswer? readCoach(CoachRequest request, Object? answer) {
    if (answer
        case {
          'focus': final String? code,
          'finding': final String finding,
          'evidence': final List<dynamic> evidence,
          'steps': final List<dynamic> steps,
        }
        when (answer as Map).length == 4) {
      if (evidence.length > (_coach['max_evidence'] as int) ||
          evidence.toSet().length != evidence.length ||
          !evidence.every(request._sent.contains)) {
        return null;
      }
      if (finding == _coach['refusal']) {
        return code == null && steps.isEmpty
            ? _coachAnswer(null, finding, evidence.cast<String>(), const [])
            : null;
      }
      for (final MapEntry(key: focus, value: findings) in request._choices.entries) {
        if (focus.name == code &&
            findings.contains(finding) &&
            evidence.contains(code) &&
            steps.length == _coach['steps'] &&
            steps.toSet().length == steps.length &&
            steps.every(_categories[code]!.contains)) {
          return _coachAnswer(focus, finding, evidence.cast<String>(), steps.cast<String>());
        }
      }
    }
    return null;
  }

  CoachAnswer _coachAnswer(
    Category? focus,
    String finding,
    List<String> evidence,
    Iterable<String> steps,
  ) {
    final text = _findingText(finding);
    return CoachAnswer._(focus, finding, text, List.unmodifiable(evidence), [
      for (final step in steps)
        switch (_strategies[step]!) {
          final s => StrategyStep._(s.title, s.detail, text, _tradeoffs[s.tradeoff]!),
        },
    ]);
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
