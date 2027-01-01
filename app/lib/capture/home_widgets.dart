import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../app/ledger_controller.dart';
import '../domain/calendar.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import '../domain/week_plan.dart';
import '../ui/strings.dart';

/// The three widgets for the home screen, by the names Kotlin gives them.
enum HomeWidget { today, savings, quick }

/// Gives the widgets on the home screen the few lines they show. Android only.
///
/// A widget can't open the ledger, so Kotlin keeps these lines outside it. That is why they are
/// finished sentences and totals, never an entry, shop or category, and why no amount is among
/// them until the person says so. `WidgetsChannel` in Kotlin is the other end.
class HomeWidgets extends ChangeNotifier {
  HomeWidgets(this._controller) {
    _controller.addListener(_onLedger);
  }

  static const channel = MethodChannel('paisapilot/widgets');

  final LedgerController _controller;

  /// Whether the person lets amounts leave the ledger for the home screen.
  bool get amounts => _amounts;
  var _amounts = false;

  /// Whether the launcher can be asked to add one. Otherwise the person has to.
  bool get canAdd => _canAdd;
  var _canAdd = false;

  var _started = false;
  Map<String, Object?>? _sent;

  Future<void> start() async {
    channel.setMethodCallHandler((call) async {
      if (call.method == 'placed') _send(again: true);
    });
    try {
      final status = await channel.invokeMapMethod<String, Object?>('status');
      _amounts = status?['amounts'] == true;
      _canAdd = status?['canAdd'] == true;
      _started = true;
      // The day may have changed since.
      _send(again: true);
    } on Object {
      _amounts = _canAdd = _started = false;
    }
    notifyListeners();
  }

  Future<void> showAmounts(bool on) async {
    try {
      await channel.invokeMethod<void>('setAmounts', on);
    } on Object {
      return;
    }
    _amounts = on;
    _send(again: true);
    notifyListeners();
  }

  /// Has the launcher ask the person. False if it can't.
  Future<bool> add(HomeWidget widget) async {
    try {
      return await channel.invokeMethod<bool>('add', widget.name) ?? false;
    } on Object {
      return false;
    }
  }

  void _onLedger() {
    // Kotlin forgets the choice as part of erasing, even if the rest of that fails.
    if (_controller.erasing) _amounts = false;
    _send();
  }

  void _send({bool again = false}) {
    if (!_started || _controller.erasing) return;
    final lines = _lines();
    if (!again && mapEquals(_flat(lines), _flat(_sent))) return;
    _sent = lines;
    unawaited(channel.invokeMethod<void>('update', lines).catchError((Object _) => null));
  }

  static Map<String, String> _flat(Map<String, Object?>? lines) => {
    for (final MapEntry(:key, :value) in (lines ?? const {}).entries) key: '$value',
  };

  Map<String, Object?> _lines() {
    final s = Strings.of(_controller.data.language);
    final review = _controller.ledger.needsReview.length;
    return {
      'today': _today(s),
      'savings': _savings(s),
      'quick': {
        'add': s.addExpense,
        'review': review == 0 ? s.nothingToCheck : s.checkEntries(review),
        'count': review,
      },
    };
  }

  /// What to show, and what to show instead from the day [until]. No entry can reach the ledger
  /// while the app is closed, so what a new day starts with is known.
  static Map<String, Object?> _line(String text, {IstDay? until, String? then}) => {
    'text': text,
    if (until != null) ...{'until': '$until', 'then': then},
  };

  Map<String, Object?> _today(Strings s) {
    final now = _controller.clock();
    final today = IstDay.of(now);
    final paise = _controller.ledger.summary(Period.week(now)).byDay[today] ?? 0;
    final count = _controller.ledger.all
        .where((r) => r.state == EntryState.counted && IstDay.of(r.entry.at) == today)
        .length;
    final tomorrow = today.addDays(1);
    if (!_amounts) {
      return {
        'title': s.today,
        'main': _line(s.payments(count), until: tomorrow, then: s.payments(0)),
        'detail': _line(s.amountHidden),
      };
    }
    return {
      'title': s.today,
      'main': _line(formatPaise(paise), until: tomorrow, then: formatPaise(0)),
      'detail': _line(
        count > 0
            ? s.payments(count)
            : paise < 0
            ? s.refunds
            : s.coverageNone,
        until: tomorrow,
        then: s.coverageNone,
      ),
    };
  }

  Map<String, Object?> _savings(Strings s) {
    final goal = _controller.data.goal;
    final plan = _controller.data.weekPlan;
    final planLine = plan == null ? null : _plan(plan);
    if (goal == null) {
      return {'title': s.save, 'main': _line(s.widgetNoGoal), 'plan': ?planLine};
    }
    final now = _controller.clock();
    final week = Period.week(now);
    final thisWeek = goal.aside
        .where((a) => week.contains(a.at))
        .fold(0, (sum, a) => sum + a.paise);
    int percent(int paise) => paise * 100 ~/ goal.targetPaise;
    String shown(int paise) => _amounts ? formatPaise(paise) : '${percent(paise)}%';
    final today = IstDay.of(now);
    return {
      'title': s.save,
      'percent': percent(goal.asidePaise).clamp(0, 100),
      'main': _line(shown(goal.asidePaise)),
      'detail': _line(
        s.asideThisWeek(shown(thisWeek)),
        until: today.addDays(8 - today.weekday),
        then: s.asideThisWeek(shown(0)),
      ),
      'plan': ?planLine,
    };
  }

  /// In English, like the rest of Save.
  Map<String, Object?> _plan(WeekPlan plan) {
    final check = WeekCheck.of(plan, _controller.ledger, now: _controller.clock());
    const over = 'Your week is over. See how it went.';
    String going(int times) =>
        'Plan: $times of at most ${plan.aim} times, until ${plan.last.shortDate}';
    if (plan.hasEnded(_controller.clock())) return _line(over);
    return check.day < 1
        ? _line('Plan starts ${plan.start.shortDate}', until: plan.start, then: going(0))
        : _line(going(check.week.times), until: plan.after, then: over);
  }

  @override
  void dispose() {
    _controller.removeListener(_onLedger);
    super.dispose();
  }
}
