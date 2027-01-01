import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

import '../app/ledger_controller.dart';
import '../domain/calendar.dart';
import '../domain/entry.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import '../ui/strings.dart';

/// Asks in a notification what a payment was for, when the ledger can't tell. Android only, and
/// off until the person turns it on.
///
/// Kotlin only draws the question and passes the answer on. The answer counts once it is in the
/// ledger, and then the notification says so. `AskChannel` in Kotlin is the other end.
class AskWhatFor extends ChangeNotifier {
  AskWhatFor(this._controller, {required this._allow, bool Function()? looking})
    : _looking =
          looking ?? (() => WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
    _controller.addListener(_onLedger);
  }

  static const channel = MethodChannel('paisapilot/ask');

  /// How many categories fit in a notification.
  static const _fits = 6;

  final LedgerController _controller;

  /// Has Android ask for permission to show notifications, if it still has to.
  final Future<bool> Function() _allow;

  /// Whether the app is in front of the person, who then sees Review anyway.
  final bool Function() _looking;

  bool get on => _on;
  var _on = false;

  /// False if notifications were switched off in the phone's settings since.
  bool get allowed => _allowed;
  var _allowed = true;

  /// Questions that are showing, by entry.
  final _asked = <String>{};

  /// How to take back an answer that was given in a notification.
  final _undo = <String, Future<bool> Function()>{};

  /// Done once it is known whether asking is on. An answer can arrive before that.
  final _known = Completer<void>();

  Strings get _s => Strings.of(_controller.data.language);

  Future<void> start() async {
    channel.setMethodCallHandler(_onCall);
    try {
      final status = await channel.invokeMapMethod<String, Object?>('status');
      _on = status?['on'] == true;
      _allowed = status?['allowed'] == true;
      if (_on) {
        // The app may have been closed since, or be in another language now.
        _asked.addAll((status!['showing']! as List<Object?>).cast());
        await _turnOn();
        _onLedger();
      }
    } on Object {
      _on = false;
    }
    if (!_known.isCompleted) _known.complete();
    notifyListeners();
  }

  /// False if notifications aren't allowed.
  Future<bool> turnOn() async {
    if (!await _allow()) return false;
    try {
      await _turnOn();
    } on Object {
      return false;
    }
    _on = _allowed = true;
    notifyListeners();
    return true;
  }

  /// Kotlin keeps these few words, for when no ledger is open to ask from.
  Future<void> _turnOn() => channel.invokeMethod<void>('turnOn', {
    'channel': _s.safety.askTitle,
    'waiting': _s.askWaiting,
    'waitingBody': _s.askWaitingBody,
    'notSaved': _s.askNotSaved,
    'private': _s.askPrivate,
  });

  /// Takes every question away. What they were about stays in Review.
  Future<void> turnOff() async {
    _on = false;
    _asked.clear();
    _undo.clear();
    notifyListeners();
    try {
      await channel.invokeMethod<void>('turnOff');
    } on Object {
      // Nothing is asked from here on anyway.
    }
  }

  /// [entry] was just recorded from an alert. [before] is the ledger without it.
  Future<void> recorded(Entry entry, Ledger before) async {
    if (!_on || _looking()) return;
    final item = _controller.ledger[entry.id];
    // An update of the same alert is no news.
    if (item == null || item.review == before[entry.id]?.review) return;
    if (!_isAboutPurpose(item)) return;
    try {
      await _show(item);
    } on Object {
      // It is in Review either way.
    }
  }

  /// A possible duplicate has been asked about already, and a refund isn't for anything.
  static bool _isAboutPurpose(ResolvedEntry item) => switch (item.review) {
    ReviewReason.uncategorised ||
    ReviewReason.unclearType ||
    ReviewReason.unclearStatus ||
    ReviewReason.conflictingDetails => directionOf(item.entry) != PaymentDirection.incoming,
    _ => false,
  };

  Future<void> _show(ResolvedEntry item, {bool quiet = false, bool unsure = false}) {
    final e = item.entry;
    final s = _s;
    final quick = _controller.canSayWhatFor(e.id);
    _asked.add(e.id);
    return _send(
      e.id,
      title: quick ? s.whatWas(formatPaise(e.amountPaise)) : s.askPrivate,
      text: [if (unsure) s.askUnsure, _about(e)].join(' '),
      quiet: quiet,
      choices: [
        if (quick)
          for (final c in _likely(e)) (c.name, s.categoryName(c)),
      ],
      actions: [if (quick) ('typed', s.askType), ('later', s.later)],
    );
  }

  String _about(Entry e) =>
      '${e.merchant == unknownPayee ? _s.partyUnknown : e.merchant} · ${istTime(e.at)}';

  /// What the shop's name suggests, then what this person uses most.
  List<Category> _likely(Entry e) {
    final used = <Category, int>{};
    for (final r in _controller.ledger.all) {
      if (r.state == EntryState.counted) used.update(r.category!, (n) => n + 1, ifAbsent: () => 1);
    }
    final rest = [...Category.choices]
      ..sort((a, b) {
        final byUse = (used[b] ?? 0).compareTo(used[a] ?? 0);
        return byUse != 0 ? byUse : a.index.compareTo(b.index);
      });
    return {
      if (canRememberPayee(e.merchant)) ?_controller.data.rules[e.merchantKey],
      ?_controller.hints.localCategory(e.merchant),
      ...rest,
    }.take(_fits).toList();
  }

  Future<void> _send(
    String id, {
    required String title,
    required String text,
    required bool quiet,
    List<(String, String)> choices = const [],
    List<(String, String)> actions = const [],
    bool brief = false,
  }) => channel.invokeMethod<void>('show', {
    'id': id,
    'title': title,
    'text': text,
    'private': _s.askPrivate,
    'quiet': quiet,
    'brief': brief,
    'choices': [
      for (final (code, label) in choices) {'code': code, 'label': label},
    ],
    'actions': [
      for (final (code, label) in actions) {'code': code, 'label': label},
    ],
  });

  Future<void> _onCall(MethodCall call) async {
    if (call.method != 'answer') throw MissingPluginException();
    if (call.arguments case {'id': final String id, 'code': final String code}) {
      try {
        await _answer(id, code, (call.arguments as Map<Object?, Object?>)['value'] as String?);
        return;
      } on Object {
        // Never echo an exception that may quote the payment.
        throw PlatformException(code: 'not_saved');
      }
    }
    throw PlatformException(code: 'rejected');
  }

  Future<void> _answer(String id, String code, String? value) async {
    await _known.future;
    if (!_on) return _cancel(id);
    switch (code) {
      case 'choose' || 'typed':
        final category = categoryFor(code, value);
        final item = _controller.ledger[id];
        // Tapped twice. It already says that it is saved.
        if (_undo.containsKey(id)) return;
        if (item == null || !_controller.canSayWhatFor(id)) return _cancel(id);
        if (category == null) return _show(item, quiet: true, unsure: true);
        final learnable =
            item.review == ReviewReason.uncategorised && canRememberPayee(item.entry.merchant);
        _undo[id] = await _controller.sayWhatFor(id, category);
        await _saved(id, category, learnable: learnable);
      case 'undo':
        final undo = _undo[id];
        // The app was closed since. Kotlin then leads to the entry instead. If the question is open
        // again, this was only tapped twice.
        final item = _controller.ledger[id];
        if (undo == null && item != null && !_isAboutPurpose(item)) {
          throw StateError('Nothing to undo');
        }
        await undo?.call();
        _undo.remove(id);
        await _askAgain(id);
      case 'always':
        final category = _controller.ledger[id]?.category;
        if (category == null || category == Category.uncategorised) return _cancel(id);
        await _controller.chooseCategory(id, category, remember: true);
        // From here on there are two things to take back, so that is left to the app.
        _undo.remove(id);
        await _saved(id, category, learnable: false);
    }
  }

  /// Saves an answer that was given while the app was closed, and returns the category. Null if it
  /// no longer fits, and then nothing has changed.
  Future<Category?> finish(String id, String code, String? value) async {
    final category = code == 'choose' || code == 'typed' ? categoryFor(code, value) : null;
    if (category == null || !_controller.canSayWhatFor(id)) return null;
    await _controller.sayWhatFor(id, category);
    await _cancel(id).catchError((Object _) {});
    return category;
  }

  Future<void> _askAgain(String id) async {
    final item = _controller.ledger[id];
    if (item == null || !_isAboutPurpose(item)) return _cancel(id);
    await _show(item, quiet: true);
  }

  Future<void> _saved(String id, Category category, {required bool learnable}) {
    final s = _s;
    final name = s.categoryName(category);
    final e = _controller.ledger[id]!.entry;
    _asked.remove(id);
    return _send(
      id,
      title: s.savedIn(name),
      text: '${formatPaise(e.amountPaise)} · ${_about(e)}',
      quiet: true,
      brief: true,
      actions: [
        if (_undo.containsKey(id)) ('undo', s.undo),
        if (learnable) ('always', s.askAlways(name)),
      ],
    );
  }

  /// The category that was picked, or the one that a few typed words name. Null if they don't.
  Category? categoryFor(String code, String? value) {
    final text = (value ?? '').trim();
    if (code == 'choose') {
      return Category.choices.where((c) => c.name == text).firstOrNull;
    }
    final word = text.toLowerCase();
    return Category.choices
            .where(
              (c) => {
                for (final s in {_s, Strings.english}) s.categoryName(c).toLowerCase(),
              }.contains(word),
            )
            .firstOrNull ??
        _controller.hints.localCategory(text);
  }

  Future<void> _cancel(String id) async {
    _asked.remove(id);
    _undo.remove(id);
    await channel.invokeMethod<void>('cancel', id);
  }

  /// Answered in the app, settled by another alert, removed or erased.
  void _onLedger() {
    if (!_on) return;
    for (final id in _asked.toList()) {
      final item = _controller.ledger[id];
      if (item == null || !_isAboutPurpose(item)) unawaited(_cancel(id).catchError((Object _) {}));
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onLedger);
    super.dispose();
  }
}
