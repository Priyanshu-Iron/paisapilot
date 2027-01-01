import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ChangeNotifier, mapEquals;

import '../assistant/capture_client.dart';
import '../assistant/classify_client.dart';
import '../assistant/gateway.dart';
import '../assistant/own_key.dart';
import '../assistant/strategy_client.dart';
import '../capture/alert_parser.dart';
import '../capture/extract_reader.dart';
import '../capture/recap_reader.dart';
import '../capture/waiting_files.dart';
import '../data/ledger_store.dart';
import '../domain/ai_route.dart';
import '../domain/candidate.dart';
import '../domain/coverage.dart';
import '../domain/entry.dart';
import '../domain/goal.dart';
import '../domain/ledger.dart';
import '../domain/matching.dart';
import '../domain/media.dart';
import '../domain/opportunities.dart';
import '../domain/payment_app.dart';
import '../domain/purpose_hints.dart';
import '../domain/savings.dart' show refundedBy;
import '../domain/setup.dart';
import '../domain/strategy.dart';
import '../domain/week_plan.dart';
import '../privacy_policy.dart' show privacyVersion;

/// Exactly what would be sent for one entry. Creating one sends nothing.
final class HintPreview {
  HintPreview._(this.entryId, this._revision, this.hints) : body = requestBody(hints);

  final String entryId;
  final Object _revision;
  final List<String> hints;

  /// The complete request body, character for character.
  final String body;
  bool _used = false;
}

/// Exactly what would be sent to ask for a strategy. Creating one sends nothing.
final class StrategyPreview {
  StrategyPreview._(this._consent, this.question) : body = question.body;

  final Object _consent;
  final StrategyQuestion question;

  /// The complete request body, character for character.
  final String body;
  bool _used = false;
}

/// Exactly what would be sent for a question in Ask your money. Creating one sends nothing.
final class CoachPreview extends _Approval {
  CoachPreview._(super._consent, this.request) : body = request.body;

  final CoachRequest request;

  /// The complete request body, character for character.
  final String body;
}

/// Exactly which files would be sent to be read. Creating one sends nothing.
final class CapturePreview extends _Approval {
  CapturePreview._(super._consent, this.kind, this.files);

  final ExtractKind kind;
  final List<WaitingFile> files;
}

/// Exactly what would be sent to ask whether unclear pairs are one payment. Creating one sends
/// nothing.
final class PairsPreview extends _Approval {
  PairsPreview._(super._consent, this.rows, this.body);

  /// The places of the payments that are asked about.
  final List<int> rows;
  int get count => rows.length;

  /// The complete request body, character for character.
  final String body;
}

/// Exactly which recording would be sent. Creating one sends nothing.
final class RecapPreview extends _Approval {
  RecapPreview._(super._consent, this.recording);

  final MediaFile recording;
  _ReadBack? _readBack;
}

/// Lets the list that came from a recording be read aloud once.
final class _ReadBack extends _Approval {
  _ReadBack(super._consent);
}

/// What Sarvam wrote down, and what this phone made of it. [hindi] is the language to answer in.
typedef HeardRecap = ({String text, Recap recap, bool hindi});

/// Something the person can approve. It counts once, and only while the assistant stays as it was.
base class _Approval {
  _Approval(this._consent);
  final Object _consent;
  var _used = false;
}

/// An import can fill gaps in existing alerts. Keep their pre-import versions up
/// to date with later notifications so Undo removes only the import's evidence.
class _Undo {
  _Undo(this.reverse, this.beforeImport);
  final LedgerData Function(LedgerData) reverse;
  final Map<String, Entry>? beforeImport;
}

/// The app's single source of truth. Every screen reads [ledger], which is worked out again
/// after each change, so views cannot disagree.
class LedgerController extends ChangeNotifier {
  LedgerController({
    required this._store,
    required this.hints,
    required this.strategies,
    required this.clock,
    required this.newId,
    this.parser,
    this.assistant,
    this.ownKey,
    this.inactiveStores = const [],
    this.waiting,
  }) {
    // Consent can't outlive the connection it was given for.
    for (final connection in _connections) {
      connection.addListener(() {
        if (!_erasing) _show(_data);
      });
    }
  }

  final LedgerStore _store;
  final PurposeHints hints;
  final StrategyCatalog strategies;
  final DateTime Function() clock;
  final String Function() newId;
  final AlertParser? parser;

  /// Null when this build has no gateway.
  final AssistantConnection? assistant;

  /// Null when this build doesn't let people use their own Sarvam key.
  final OwnKeyConnection? ownKey;

  /// Slots left by other builds. Never load them, but include them in device erase.
  final List<CodeStore> inactiveStores;

  /// Shared or picked files that haven't been read. Null where there is no way to add any.
  final WaitingFiles? waiting;
  late final _connections = <Connection>[?assistant, ?ownKey];

  /// The connection for the route the person chose, whether or not it is on.
  Connection? get _route => switch (_data.aiRoute) {
    AiRoute.gateway => assistant,
    AiRoute.ownKey => ownKey,
  };

  /// Whether this build asks how to use Sarvam: a free trial, a key of one's own, or not at all.
  bool get offersAiChoice => ownKey != null || (assistant?.offersTrial ?? false);

  /// The route in use, or null while offline.
  AiRoute? get activeRoute => _data.aiEnabled && hasAssistant ? _data.aiRoute : null;

  /// The free trial is chosen but has nothing left, so the person has to pick something else.
  bool get trialOver => activeRoute == AiRoute.gateway && assistant!.trialOver;

  /// Whether the chosen route has what it needs. Asking also needs [setAiEnabled].
  bool get hasAssistant => _route?.hasSecret ?? false;

  LedgerData _data = const LedgerData();
  late Ledger _ledger = _resolve(_data);
  _Undo? _undo;
  // Fresh identities on each consent generation, entry replacement or return to Review.
  // Unrelated writes (for example a savings plan) leave these identities intact.
  final _revisions = <String, Object>{};

  /// The current permission to use the assistant. Replaced each time it is turned on, so an
  /// approval can't outlive the consent it was given under.
  Object? _consent;

  /// Changes whenever that permission does. Null while the assistant is off or not connected.
  Object? get assistantConsent => erasing ? null : _consent;
  Future<void> _queue = Future.value();

  /// False while [_data] may not be what is stored, so saving it could lose entries.
  var _loaded = false;

  LedgerData get data => _data;
  Ledger get ledger => _ledger;
  bool get canUndo => _undo != null;

  Ledger _resolve(LedgerData data) => Ledger.resolve(data.entries, rules: data.rules, hints: hints);

  Future<void> load() => erasing ? Future.error(StateError('Erasing ledger')) : _inOrder(_load);

  Future<void> _load() async {
    _loaded = false;
    _forgetApprovals();
    final stored = await _store.load();
    for (final connection in _connections) {
      await connection.load();
    }
    await waiting?.load();
    _loaded = true;
    _undo = null;
    _show(stored);
  }

  void _forgetApprovals() {
    _revisions.clear();
    _consent = null;
  }

  /// [paymentApp] is the payment app's own name. It is kept only with [PaymentPlatform.otherUpi].
  Future<void> addExpense({
    required String merchant,
    required int amountPaise,
    required DateTime at,
    PaymentPlatform paymentPlatform = PaymentPlatform.unknown,
    String? paymentApp,
    Category? category,
  }) {
    final name = merchant.trim().replaceAll(RegExp(r'\s+'), ' ');
    final entry = Entry(
      id: newId(),
      source: EntrySource.manual,
      paymentPlatform: paymentPlatform,
      paymentApp: paymentPlatform == PaymentPlatform.otherUpi ? cleanAppName(paymentApp) : null,
      at: at,
      merchant: name.isEmpty ? unknownPayee : name,
      amountPaise: amountPaise,
      kind: EntryKind.expense,
      status: EntryStatus.settled,
      userCategory: category,
    );
    return _write(
      () => _commit(
        _data.copyWith(entries: [..._data.entries, entry]),
        undo: (d) => d.copyWith(entries: d.entries.where((e) => e.id != entry.id).toList()),
      ),
    );
  }

  /// Records one alert and returns its last readable payment, if any.
  ///
  /// All distinct parts are evaluated together. No complete-looking body can override
  /// refusal or conflicting evidence elsewhere in the notification.
  /// Use an opaque [deliveryId] for retries and updates, and [mayBeReused] for
  /// Android slots. Distinct references with opposing directions always identify
  /// separate payments, even if a sender reused a delivery ID.
  Future<Entry?> captureAlert({
    required String source,
    required List<String> texts,
    required DateTime receivedAt,
    String? deliveryId,
    bool mayBeReused = false,
    Future<bool> Function()? stillAllowed,
  }) async {
    final parser = this.parser;
    if (parser == null || !parser.allowedSources.contains(source)) return null;
    final parts = texts.where((text) => text.isNotEmpty).toSet().toList();
    final text = parts.join(' ');
    final pair = parser.parsePair(
      source: source,
      parts: parts,
      receivedAt: receivedAt,
      id: deliveryId,
    );
    if (pair.isNotEmpty) return _record(pair, mayBeReused: true, stillAllowed: stillAllowed);
    final read = parser.parse(
      source: source,
      text: text,
      parts: parts,
      receivedAt: receivedAt,
      id: deliveryId,
    );
    if (read != null) return _record([read], mayBeReused: mayBeReused, stillAllowed: stillAllowed);
    if (parser.looksLikePayment(text)) {
      final id = deliveryId ?? newId();
      await _countUnread(
        mayBeReused ? '$id@${receivedAt.microsecondsSinceEpoch}' : id,
        stillAllowed: stillAllowed,
      );
    }
    return null;
  }

  /// A pending entry isn't in the total or in Review, so an unread alert about it still matters.
  static bool _isWaiting(Entry e) => (e.userStatus ?? e.status) == EntryStatus.pending;

  Future<Entry?> _record(
    List<Entry> alerts, {
    required bool mayBeReused,
    required Future<bool> Function()? stillAllowed,
  }) => _write(() async {
    if (stillAllowed != null && !await stillAllowed()) return null;
    // Commit both lines together, under the same live consent check.
    final entries = [..._data.entries];
    final unread = {..._data.unreadDeliveries};
    final beforeImport = _undo?.beforeImport;
    final updates = <String, Entry>{};
    var changed = false;
    late Entry entry;
    for (final alert in alerts) {
      final earlier = mayBeReused ? const <Entry>[] : paymentsFrom(alert.id, entries);
      final separate =
          mayBeReused ||
          earlier.length > 1 ||
          earlier.any(
            (e) =>
                e.reference != null &&
                alert.reference != null &&
                e.reference != alert.reference &&
                e.direction != PaymentDirection.unknown &&
                alert.direction != PaymentDirection.unknown &&
                e.direction != alert.direction,
          );
      final read = separate ? placeInNotification(alert, entries) : alert;
      final index = entries.indexWhere((e) => e.id == read.id);
      if (index < 0) {
        entry = read;
        entries.add(entry);
      } else {
        final known = entries[index];
        entry = separate ? read : reconcile(known, read);
        // It was about what the alert said then.
        if (known.dismissed && !_saySame(known, entry)) {
          entry = entry.withDecision(dismissed: false);
        }
        if (updates[read.id] ?? beforeImport?[read.id] case final original?) {
          // The statement may already have supplied the same successful outcome.
          // Even then, the alert now confirms it independently.
          updates[read.id] = reconcile(original, alert);
        }
        if (mapEquals(known.toJson(), entry.toJson())) continue;
        entries[index] = entry;
      }
      changed = true;
      if (!_isWaiting(entry)) unread.remove(entry.id);
    }
    if (changed) {
      await _save(_data.copyWith(entries: entries, unreadDeliveries: unread), _undo);
    }
    // Never change the undo snapshot if the write failed.
    beforeImport?.addAll(updates);
    return entry;
  });

  /// Whether nothing but the time of the last alert differs.
  static bool _saySame(Entry a, Entry b) =>
      mapEquals(a.toJson()..remove('updated_at'), b.toJson()..remove('updated_at'));

  Future<void> _countUnread(String id, {required Future<bool> Function()? stillAllowed}) =>
      _write(() async {
        if (stillAllowed != null && !await stillAllowed()) return;
        if (_data.entries.any((e) => e.id == id && !_isWaiting(e))) return;
        if (_data.unreadDeliveries.contains(id)) return;
        await _save(_data.copyWith(unreadDeliveries: {..._data.unreadDeliveries, id}), _undo);
      });

  /// [name] is the person's own name for the place. Nothing in it changes nothing.
  Future<void> chooseCategory(
    String id,
    Category category, {
    bool remember = false,
    String? name,
  }) => _decide(
    id,
    (e) => e.withDecision(category: category, merchant: cleanAppName(name)),
    ruleFor: remember ? category : null,
  );

  /// Names to offer for the place where [id] was paid: first those the person gave this payee
  /// before, then others that contain what is [typed]. They come from the ledger itself.
  List<String> namesFor(String id, String typed) {
    final e = _ledger[id]!.entry;
    final text = merchantKeyOf(typed);
    final names = <String, String>{};
    final newest = [for (final r in _ledger.all) r.entry].reversed;
    if (e.recordedMerchant != unknownPayee) {
      for (final other in newest) {
        if (other.id != id && other.userMerchant != null && other.recordedKey == e.recordedKey) {
          names.putIfAbsent(other.merchantKey, () => other.merchant);
        }
      }
      if (text.isNotEmpty) names.removeWhere((key, _) => !key.contains(text));
    }
    if (text.isNotEmpty) {
      for (final other in newest) {
        if (other.merchant != unknownPayee && other.merchantKey.contains(text)) {
          names.putIfAbsent(other.merchantKey, () => other.merchant);
        }
      }
    }
    names.remove(text);
    return names.values.take(4).toList();
  }

  /// The category to start from for a place called [name], or null.
  Category? categoryOf(String name) => !canRememberPayee(name)
      ? null
      : _data.rules[merchantKeyOf(name)] ?? hints.localCategory(name);

  /// Whether a category is all that is missing: money went out, and it went through.
  bool canSayWhatFor(String id) {
    final item = _ledger[id];
    return item != null &&
        switch (item.review) {
          ReviewReason.uncategorised => true,
          ReviewReason.unclearType =>
            directionOf(item.entry) == PaymentDirection.outgoing &&
                (item.entry.userStatus ?? item.entry.status) == EntryStatus.settled,
          _ => false,
        };
  }

  /// The person says what [id] was for, which also makes it a purchase if that wasn't clear.
  /// Throws if it was settled in the meantime, so an old answer can't change a newer one.
  ///
  /// Returns how to take it back later, whatever else was decided since. That returns false and
  /// changes nothing if this entry was decided about again, or is gone.
  Future<Future<bool> Function()> sayWhatFor(String id, Category category) async {
    late Entry before, after;
    await _decide(id, (e) {
      if (!canSayWhatFor(id)) throw StateError('That has been settled');
      before = e;
      return after = e.withDecision(
        kind: _ledger[id]!.review == ReviewReason.unclearType ? EntryKind.expense : null,
        category: category,
      );
    });
    final session = generation;
    final action = _undo;
    return () async {
      var done = false;
      await _write(() async {
        final e = _data.entries.where((e) => e.id == id).firstOrNull;
        if (session != generation || e == null || !e.isDecidedLike(after)) return;
        await _save(
          _data.copyWith(
            entries: [
              for (final each in _data.entries) each.id == id ? each.withDecisionsOf(before) : each,
            ],
          ),
          // The app may still offer to undo something else.
          identical(action, _undo) ? null : _undo,
        );
        done = true;
      });
      return done;
    };
  }

  /// Refund caps and other pending decisions can affect the impact of keeping both.
  Ledger previewSeparate(String id) => _resolve(
    _data.copyWith(
      entries: [
        for (final e in _data.entries)
          e.id == id ? e.withDecision(duplicate: DuplicateDecision.separate) : e,
      ],
    ),
  );

  Future<void> decideDuplicate(String id, DuplicateDecision decision) =>
      _decide(id, (e) => e.withDecision(duplicate: decision));

  /// Keeps a purchase out of savings ideas, or puts it back. It counts as spending either way.
  Future<void> markOneOff(String id, bool oneOff) =>
      _decide(id, (e) => e.withDecision(oneOff: oneOff));

  Future<void> clarifyKind(
    String id,
    EntryKind kind, {
    bool confirmSuccess = false,
    int? confirmedAmount,
  }) => _decide(id, (e) {
    if (confirmedAmount != null && !_ledger.recordedAmounts(id).containsKey(confirmedAmount)) {
      throw StateError('That amount was not reported for this payment');
    }
    return e.withDecision(
      kind: kind,
      status: confirmSuccess ? EntryStatus.settled : null,
      confirmedAmount: confirmedAmount,
    );
  });

  /// Says which purchase the refund [id] is for. Null takes that back.
  Future<void> matchRefund(String id, String? purchase) => _decide(id, (e) {
    if (purchase != null && !_ledger.ordersFor(id).any((r) => r.entry.id == purchase)) {
      throw StateError('That purchase can’t cover this refund');
    }
    return e.withRefundOf(purchase);
  });

  Future<void> clarifyStatus(String id, EntryStatus status) =>
      _decide(id, (e) => e.withDecision(status: status));

  // A snackbar may outlive its route, the decision or the entire ledger.
  Future<void> Function() get undo {
    final action = _undo;
    final session = generation;
    return () => _write(() async {
      if (session != generation || action == null || !identical(action, _undo)) return;
      await _commit(action.reverse(_data), undo: null);
    });
  }

  /// Remembers what the bank says now, and the time before. Adds nothing to the ledger.
  Future<void> checkBalance(int paise) =>
      _setBalances([?_data.balances.lastOrNull, BalanceCheck(at: clock(), paise: paise)]);
  Future<void> forgetBalances() => _setBalances(const []);

  Future<void> _setBalances(List<BalanceCheck> balances) => _write(() {
    final before = _data.balances;
    return _commit(
      _data.copyWith(balances: balances),
      undo: (d) => d.copyWith(balances: before),
    );
  });

  /// What the last four weeks say about spending less, leaving out what the person left alone.
  Opportunities get opportunities => Opportunities.of(
    _ledger,
    now: clock(),
    leaveAlone: _data.leaveAlone,
    alsoIn: _data.alsoIn,
    keepPlaces: _data.keepPlaces,
  );

  /// Whether any money came back for what was bought at a habit's places in the same weeks.
  bool hasRefund(Habit habit) {
    final weeks = UsualWeeks.from(habit.weeks.first.start);
    return refundedBy(_ledger, clock()).keys.any((id) {
      final order = _ledger[id]!.entry;
      return weeks.indexOf(order.at) != null && habit.places.contains(order.merchantKey);
    });
  }

  /// Clears a monthly cap from an older version.
  Future<void> endPlan() => _write(() {
    final before = _data.plan;
    return _commit(
      _data.copyWith(plan: () => null),
      undo: (d) => d.copyWith(plan: () => before),
    );
  });

  /// Starts, changes or answers the weekly plan. Null stops it.
  Future<void> setWeekPlan(WeekPlan? plan) => _write(() {
    final before = _data.weekPlan;
    return _commit(
      _data.copyWith(weekPlan: () => plan),
      undo: (d) => d.copyWith(weekPlan: () => before),
    );
  });

  /// Stops or starts ideas about one place. Its spending still counts.
  Future<void> keepPlace(String name, {required bool on}) => _write(() {
    final before = _data.keepPlaces;
    final key = merchantKeyOf(name);
    final others = {
      for (final kept in before)
        if (merchantKeyOf(kept) != key) kept,
    };
    return _commit(
      _data.copyWith(keepPlaces: {...others, if (on) name}),
      undo: (d) => d.copyWith(keepPlaces: before),
    );
  });

  /// Starts or stops ideas about a category that is left out unless the person wants it.
  Future<void> lookIn(Category category, {required bool on}) async {
    if (!optional.contains(category)) throw ArgumentError.value(category, 'category');
    await _write(() {
      final before = _data.alsoIn;
      return _commit(
        _data.copyWith(alsoIn: on ? {...before, category} : ({...before}..remove(category))),
        undo: (d) => d.copyWith(alsoIn: before),
      );
    });
  }

  Future<void> setAiEnabled(bool on) => _change((d) => d.copyWith(aiEnabled: on));

  /// Checks [code] with the gateway and keeps it if it works. The assistant stays off until
  /// [setAiEnabled], even if it was on during an earlier connection.
  Future<AiProblem?> connectAssistant(String code) async {
    final session = assistant!.session;
    if (_data.aiEnabled || _data.aiRoute != AiRoute.gateway) {
      await _change((d) => d.copyWith(aiEnabled: false, aiRoute: AiRoute.gateway));
    }
    // It may have been cancelled during that write.
    if (erasing || !identical(session, assistant!.session)) return AiProblem.notConnected;
    return assistant!.connect(code);
  }

  /// Ends every approval at once, then switches the assistant off and deletes the access code.
  Future<void> disconnectAssistant() async {
    await _forget(assistant!, AiRoute.gateway);
  }

  /// Starts using [route], which must already have its code or key. Sends nothing. Approvals
  /// given for the other route end here.
  Future<void> useRoute(AiRoute route) => _change((d) {
    final chosen = switch (route) {
      AiRoute.gateway => assistant,
      AiRoute.ownKey => ownKey,
    };
    if (!(chosen?.hasSecret ?? false)) throw StateError('Nothing to connect with.');
    return d.copyWith(aiEnabled: true, aiRoute: route);
  });

  /// Stops any request with the key at once, then deletes it from this phone.
  Future<void> eraseOwnKey() => _forget(ownKey!, AiRoute.ownKey);

  Future<void> _forget(Connection connection, AiRoute route) async {
    await Future.wait([connection.disconnect(), if (_data.aiRoute == route) setAiEnabled(false)]);
  }

  /// Adds or removes an app that Paid via offers even when it isn't found on the phone. Entries
  /// keep the name they were saved with, and no alert is read because of this.
  Future<void> usePaymentApp(PaymentApp app, {required bool on}) => _change(
    (d) => d.copyWith(
      paymentApps: [
        for (final other in d.paymentApps)
          if (other.package != app.package) other,
        if (on) app,
      ],
    ),
  );

  Future<void> setGoal(SavingsGoal? goal) => _write(() async {
    final before = _data.goal;
    await _commit(
      _data.copyWith(goal: () => goal),
      undo: goal == null && before != null ? (data) => data.copyWith(goal: () => before) : null,
    );
  });

  /// Adds [paise] to what the person says they have put aside. Changes no entry or total.
  Future<void> putAside(int paise) => _setAside((goal) {
    if (!goal.canAdd(paise)) throw ArgumentError.value(paise, 'paise');
    return [...goal.aside, SetAside(at: clock(), paise: paise)];
  });

  /// Records that [paise] of what was put aside is gone again. Changes no entry or total.
  Future<void> takeOutAside(int paise) => _setAside((goal) {
    if (!goal.canTakeOut(paise)) throw ArgumentError.value(paise, 'paise');
    return [...goal.aside, SetAside(at: clock(), paise: -paise)];
  });

  /// Takes back the amount added last.
  Future<void> takeBackAside() => _setAside((goal) => goal.aside.sublist(0, goal.aside.length - 1));

  Future<void> _setAside(List<SetAside> Function(SavingsGoal) change) => _write(() async {
    final before = _data.goal;
    if (before == null) throw StateError('No goal.');
    final after = before.withAside(change(before));
    await _commit(
      _data.copyWith(goal: () => after),
      undo: (d) => d.copyWith(goal: () => before),
    );
  });

  /// Stops or starts ideas about [category]. Its spending still counts.
  Future<void> leaveAlone(Category category, {required bool on}) => _write(() {
    final before = _data.leaveAlone;
    return _commit(
      _data.copyWith(leaveAlone: on ? {...before, category} : ({...before}..remove(category))),
      undo: (d) => d.copyWith(leaveAlone: before),
    );
  });

  Future<void> chooseLanguage(AppLanguage language) =>
      _change((d) => d.copyWith(language: language));

  /// The welcome page has been read, so a restart carries on from the page after it.
  Future<void> startSetup() => _change((d) => d.copyWith(setup: SetupStage.started));

  /// Saves the goal, if there is one, in the same write that ends setup. [newsSeen] is the build
  /// a new ledger starts with, whose news isn't news to it.
  Future<void> finishSetup({SavingsGoal? goal, int? newsSeen, int? privacySeen}) => _change(
    (d) => d.copyWith(
      setup: SetupStage.done,
      goal: goal == null ? null : () => goal,
      newsSeen: newsSeen,
      privacySeen: privacySeen,
    ),
  );

  Future<void> readNews(int build) => _change((d) => d.copyWith(newsSeen: build));

  Future<void> readPrivacy() => _change((d) => d.copyWith(privacySeen: privacyVersion));

  /// The person has read what reading payment alerts means, and agreed. It turns on nothing.
  Future<void> agreeToAlerts() =>
      _change((d) => d.copyWith(privacySeen: privacyVersion, alertsAgreed: privacyVersion));

  /// Goes up each time the ledger is erased, so the app knows to start over.
  int get timesErased => _timesErased;
  var _timesErased = 0;

  int _generation = 0;
  int get generation => _generation;
  bool _erasing = false;
  bool get erasing => _erasing;
  Object? _eraseFailure;
  Object? get eraseFailure => _eraseFailure;

  /// Fence off the old session synchronously, including while waiting for
  /// Android to acknowledge consent removal. Drain earlier writes first.
  ///
  /// Works on a locked ledger too, since erasing is the only way out of one.
  Future<void> eraseAll({Future<void> Function()? clearCapture}) async {
    if (_erasing) throw StateError('Erasing ledger');
    _erasing = true;
    _generation++;
    _eraseFailure = null;
    _undo = null;
    _forgetApprovals();
    for (final connection in _connections) {
      connection.release();
    }
    notifyListeners();
    try {
      await _inOrder(() async {
        // First, so the code and key are gone even if the rest fails. Both are tried.
        await [
          for (final connection in _connections) connection.disconnect(),
          for (final slot in inactiveStores) slot.inOrder(slot.delete),
        ].wait;
        await clearCapture?.call();
        await waiting?.clear();
        _loaded = false;
        try {
          await _store.erase();
        } on Object {
          // Deletion may already have succeeded for some files. Never put
          // the pre-erase snapshot back, even if reopening also fails.
          _show(const LedgerData());
          try {
            await _load();
          } on Object {
            _loaded = false;
          }
          rethrow;
        }
        _loaded = true;
        _timesErased++;
        _show(const LedgerData());
      });
    } on Object catch (error) {
      _eraseFailure = error;
      rethrow;
    } finally {
      _undo = null;
      _erasing = false;
      notifyListeners();
    }
  }

  /// A local UI key. A change also discards any suggestion still on screen.
  Object? assistantRevision(String id) => erasing ? null : _revisions[id];

  HintPreview? previewFor(String id, List<String> selected) {
    final revision = assistantRevision(id);
    final words = List<String>.unmodifiable(selected);
    if (revision == null || !hints.accepts(words)) return null;
    return HintPreview._(id, revision, words);
  }

  /// Wait for earlier edits, but never block a change of consent on a network reply.
  Future<AiOutcome> send(HintPreview approved) async {
    bool current() => identical(approved._revision, assistantRevision(approved.entryId));
    await _queue;
    final client = switch (_route) {
      final route? => ClassifyClient(route, catalog: hints),
      null => null,
    };
    if (approved._used || client == null || !current()) {
      throw StateError('This approval is no longer valid.');
    }
    approved._used = true;
    final outcome = await client.classify(approved.hints);
    await _queue;
    return current() ? outcome : const AiStale();
  }

  /// False unless the assistant is connected, on and has something left to ask with.
  bool get canAskStrategy => assistantConsent != null && !trialOver;

  StrategyPreview? previewStrategy(StrategyQuestion question) => switch (assistantConsent) {
    final consent? => StrategyPreview._(consent, question),
    _ => null,
  };

  /// Sends the approved codes once. Nothing from the ledger can be in them, and the answer
  /// changes nothing in it.
  Future<StrategyOutcome> sendStrategy(StrategyPreview approved) async {
    bool current() => identical(approved._consent, assistantConsent);
    await _queue;
    final client = switch (_route) {
      final route? => StrategyClient(route, catalog: strategies),
      null => null,
    };
    if (approved._used || client == null || !current()) {
      throw StateError('This approval is no longer valid.');
    }
    approved._used = true;
    final outcome = await client.ask(approved.question);
    await _queue;
    return current() ? outcome : const StrategyStale();
  }

  CoachPreview? previewCoach(CoachRequest request) => switch (assistantConsent) {
    final consent? when !trialOver => CoachPreview._(consent, request),
    _ => null,
  };

  /// Sends the approved facts once. The answer changes nothing in the ledger.
  Future<CaptureOutcome<CoachAnswer>> sendCoach(CoachPreview approved) => _sendOnce(
    approved,
    (route) => StrategyClient(route, catalog: strategies).askCoach(approved.request),
    (answer) => answer,
  );

  /// Null unless the assistant is on and [files] can be sent. See [CaptureClient.problemWith].
  CapturePreview? previewCapture(ExtractKind kind, List<WaitingFile> files) =>
      switch (assistantConsent) {
        final consent? when files.isNotEmpty && !trialOver => CapturePreview._(
          consent,
          kind,
          List.unmodifiable(files),
        ),
        _ => null,
      };

  /// Uses up [approved] with one [send]. [read] gets the answer unless the assistant was changed
  /// in the meantime.
  Future<CaptureOutcome<B>> _sendOnce<A, B>(
    _Approval approved,
    Future<CaptureOutcome<A>> Function(Connection route) send,
    FutureOr<B> Function(A answer) read,
  ) async {
    bool current() => identical(approved._consent, assistantConsent);
    await _queue;
    final route = _route;
    if (approved._used || route == null || !current()) {
      throw StateError('This approval is no longer valid.');
    }
    approved._used = true;
    final outcome = await send(route);
    await _queue;
    if (!current()) return CaptureStale<B>();
    return switch (outcome) {
      CaptureStale() => CaptureStale<B>(),
      CaptureFailed(:final problem) => CaptureFailed<B>(problem),
      CaptureAnswer(:final value) => CaptureAnswer(await read(value)),
    };
  }

  /// Sends the approved files once. They are deleted when they have been read, and nothing is
  /// added to the ledger before [addFound].
  Future<CaptureOutcome<Reading>> sendCapture(CapturePreview approved) => _sendOnce(
    approved,
    (route) =>
        CaptureClient(route).extract(approved.kind, [for (final file in approved.files) file.file]),
    (read) async {
      await waiting?.remove(approved.files);
      return Reading(
        read,
        takenAt: [for (final file in approved.files) file.takenAt],
        batch: newId(),
        guessed: {
          for (final (i, file) in approved.files.indexed)
            if (!file.dayKnown) i,
        },
      );
    },
  );

  /// Null unless the assistant is on.
  RecapPreview? previewRecap(MediaFile recording) => switch (assistantConsent) {
    final consent? when !trialOver => RecapPreview._(consent, recording),
    _ => null,
  };

  /// Sends the approved recording once. With [readBack] the person has also agreed to one
  /// [sayBack]. Nothing is added to the ledger before [addFound].
  Future<CaptureOutcome<HeardRecap>> sendRecap(RecapPreview approved, {required bool readBack}) {
    if (readBack && !approved._used) approved._readBack = _ReadBack(approved._consent);
    return _sendOnce(approved, (route) => CaptureClient(route).dictate(approved.recording), (
      heard,
    ) {
      return (
        text: heard.text,
        // If finishing failed, the output wasn't made from the words.
        recap: readRecap(
          heard.degraded == null ? heard.output : null,
          now: clock(),
          batch: newId(),
        ),
        hindi: switch (heard.language) {
          final language? => language == 'hi-IN',
          null => _data.language == AppLanguage.hindi,
        },
      );
    });
  }

  /// Has [text] read aloud as an MP3. Null if that wasn't approved with the recording.
  Future<CaptureOutcome<Uint8List>?> sayBack(
    RecapPreview approved,
    ({String text, String language}) said,
  ) async {
    final readBack = approved._readBack;
    if (readBack == null) return null;
    return _sendOnce(
      readBack,
      (route) => CaptureClient(route).readAloud(said.text, said.language),
      (mp3) => mp3,
    );
  }

  /// Null unless the assistant is on and something in [found] is unclear. Asks about up to 10.
  /// What came from a message is never among them.
  PairsPreview? previewPairs(List<(Candidate, Match)> found) {
    final consent = assistantConsent;
    if (consent == null || trialOver) return null;
    final rows = <int>[];
    final pairs = <(Candidate, Object)>[];
    for (final (i, (candidate, match)) in found.indexed) {
      final other = switch (match) {
        MaybeSame(:final known) => known,
        Repeat(:final of, sure: false) => found[of].$1,
        _ => null,
      };
      if (other == null || candidate.amountPaise == null || rows.length == 10) continue;
      // An entry can have its name from a message, whatever it came from itself.
      final otherSources = switch (other) {
        final Entry known => {known.source, ...known.alsoFrom},
        _ => {(other as Candidate).source},
      };
      if (candidate.source.isMessage || otherSources.any((s) => s.isMessage)) continue;
      rows.add(i);
      pairs.add((candidate, other));
    }
    return rows.isEmpty ? null : PairsPreview._(consent, rows, pairsBody(pairs));
  }

  /// Asks Sarvam Prism once about every approved pair. Returns the places of those it is sure
  /// are one payment. Nothing in the ledger changes.
  Future<CaptureOutcome<Set<int>>> askSame(PairsPreview approved) => _sendOnce(
    approved,
    (route) => CaptureClient(route).decide(approved.body, approved.count),
    (sure) => {
      for (final (i, row) in approved.rows.indexed)
        if (sure[i] >= sameAtLeast) row,
    },
  );

  /// Adds what the person chose to keep, in one go. Whatever is unclear waits in Review, and a
  /// payment already here learns where else it was seen. Preserve contradictory
  /// amounts as evidence under the same reference so the ledger holds the payment.
  Future<void> addFound(List<FoundRow> rows, {Ledger? comparedWith}) => _write(() {
    // Check after queued alerts have finished and before creating any entries.
    if (comparedWith != null && !identical(comparedWith, _ledger)) {
      throw StateError('Compare with the updated ledger first');
    }
    final ids = [for (final row in rows) row.add ? newId() : null];
    final added = <Entry>[];
    final seen = <String, Entry>{};
    for (final (i, (:found, :match, :add)) in rows.indexed) {
      if (!add) {
        if (match case SamePayment(:final known)) {
          final now = seen[known.id] ?? _data.entries.where((e) => e.id == known.id).firstOrNull;
          if (now == null) continue;
          if (SamePayment(now).amountConflict(found)) {
            added.add(found.toEntry(newId()));
          } else {
            seen[known.id] = now.alsoSeen(found);
          }
        }
        continue;
      }
      added.add(
        found.toEntry(
          ids[i]!,
          maybeSameAs: switch (match) {
            MaybeSame(:final known) => known.id,
            Repeat(:final of, sure: false) => ids[of] ?? _knownAs(rows[of].match),
            _ => null,
          },
          // The person ticked it although it looked the same.
          duplicate: switch (match) {
            SamePayment() || Repeat(sure: true) => DuplicateDecision.separate,
            _ => null,
          },
        ),
      );
    }
    final before = {
      for (final e in _data.entries)
        if (seen.containsKey(e.id)) e.id: e,
    };
    final fresh = {for (final entry in added) entry.id};
    return _commit(
      _data.copyWith(entries: [for (final e in _data.entries) seen[e.id] ?? e, ...added]),
      beforeImport: before,
      undo: (d) => d.copyWith(
        entries: [
          for (final e in d.entries)
            // An answer in a notification can have been taken back since.
            if (!fresh.contains(e.id)) before[e.id]?.withDecisionsOf(e) ?? e,
        ],
      ),
    );
  });

  static String? _knownAs(Match match) => switch (match) {
    SamePayment(:final known) || MaybeSame(:final known) => known.id,
    _ => null,
  };

  /// The person has checked an unclear reading, and corrected whatever is given here.
  Future<void> confirmReading(
    String id, {
    int? amountPaise,
    String? merchant,
    DateTime? at,
    bool? timeKnown,
  }) => _write(() {
    final before = _data.entries.firstWhere((e) => e.id == id);
    LedgerData put(LedgerData d, Entry entry) =>
        d.copyWith(entries: [for (final e in d.entries) e.id == id ? entry : e]);
    return _commit(
      put(
        _data,
        before.checked(amountPaise: amountPaise, merchant: merchant, at: at, timeKnown: timeKnown),
      ),
      undo: (d) => put(d, before),
    );
  });

  /// Whether the person may put another amount or day on [id]. Not if a payment app gave them, or
  /// if a second record of the same payment has to agree.
  bool canChangeAmount(String id) {
    final item = _ledger[id];
    return item != null &&
        item.entry.source != EntrySource.alert &&
        item.entry.source != EntrySource.import &&
        item.state != EntryState.merged &&
        !_ledger.all.any((r) => r.state == EntryState.merged && r.relatedId == id);
  }

  Iterable<Entry> _addedWith(Entry entry) => entry.batch == null
      ? const []
      : _data.entries.where(
          (e) =>
              e.id != entry.id &&
              e.batch == entry.batch &&
              e.paymentPlatform == PaymentPlatform.unknown,
        );

  /// How many payments were added together with [id] and don't say how they were paid.
  int alsoWithoutPaidVia(String id) =>
      _addedWith(_data.entries.firstWhere((e) => e.id == id)).length;

  /// Puts right what the person wants changed, and leaves whatever isn't given. What was recorded
  /// is kept next to a new name, except for something the person typed in themselves.
  /// [wholeBatch] also gives [paidVia] to [alsoWithoutPaidVia].
  Future<void> editEntry(
    String id, {
    String? merchant,
    PaidVia? paidVia,
    int? amountPaise,
    DateTime? at,
    bool wholeBatch = false,
  }) => _write(() {
    if ((amountPaise != null || at != null) && !canChangeAmount(id)) {
      throw StateError('Recorded by a payment app');
    }
    final entry = _data.entries.firstWhere((e) => e.id == id);
    final name = cleanAppName(merchant);
    final after = <String, Entry>{
      if (wholeBatch && paidVia != null)
        for (final e in _addedWith(entry)) e.id: e.withDecision(paidVia: paidVia),
    };
    final moved = amountPaise == null && at == null
        ? entry
        : entry.checked(amountPaise: amountPaise, at: at);
    after[id] = entry.source == EntrySource.manual
        ? moved
              .checked(merchant: name)
              .withDecision(paymentPlatform: paidVia?.platform, paymentApp: paidVia?.app)
        : moved.withDecision(
            merchant: name == null || name == moved.merchant ? null : name,
            paidVia: paidVia,
          );
    final before = {
      for (final e in _data.entries)
        if (after.containsKey(e.id)) e.id: e,
    };
    return _commit(
      _data.copyWith(entries: [for (final e in _data.entries) after[e.id] ?? e]),
      undo: (d) => d.copyWith(
        entries: [
          for (final e in d.entries)
            switch (before[e.id]) {
              // An alert may have been updated since, so only what the person said goes back.
              final old? when e.source == EntrySource.alert => e.withDecisionsOf(old),
              final old? => old,
              null => e,
            },
        ],
      ),
    );
  });

  /// Takes out an entry that was read or heard wrongly.
  Future<void> removeEntry(String id) => _write(() {
    final index = _data.entries.indexWhere((e) => e.id == id);
    final entry = _data.entries[index];
    return _commit(
      _data.copyWith(entries: [..._data.entries]..removeAt(index)),
      undo: (d) => d.copyWith(
        entries: [...d.entries]..insert(index > d.entries.length ? d.entries.length : index, entry),
      ),
    );
  });

  /// Whether the person may say that [id] was no transaction: one alert that waits in Review, and
  /// that nothing else reported and nobody has confirmed. A possible duplicate has its own question.
  bool canDismiss(String id) {
    final item = _ledger[id];
    if (item == null || item.state != EntryState.held) return false;
    final e = item.entry;
    return item.review != ReviewReason.possibleDuplicate &&
        e.source == EntrySource.alert &&
        e.alsoFrom.isEmpty &&
        e.userKind == null &&
        e.userStatus == null &&
        e.userAmountPaise == null &&
        e.duplicateDecision == null &&
        e.refundOf == null &&
        !_ledger.all.any((r) => r.relatedId == id);
  }

  /// Leaves an alert that was no transaction out of the ledger.
  Future<void> dismissAlert(String id) => _decide(id, (e) {
    if (!canDismiss(id)) throw StateError('Not an unconfirmed alert');
    return e.withDecision(dismissed: true);
  });

  Future<void> _decide(String id, Entry Function(Entry) edit, {Category? ruleFor}) => _write(() {
    final before = _data.entries.firstWhere((e) => e.id == id);
    // Later payments arrive with the recorded name, whatever the person calls this payee.
    final shown = edit(_ledger[id]?.entry ?? before);
    final keys = {shown.merchantKey, shown.recordedKey}
      ..removeWhere((key) => !canRememberPayee(key));
    final oldRules = {for (final key in keys) key: ?_data.rules[key]};
    LedgerData swap(LedgerData d, Entry Function(Entry) change, Map<String, Category> rules) =>
        d.copyWith(
          entries: [for (final e in d.entries) e.id == id ? change(e) : e],
          rules: ruleFor == null
              ? null
              : {
                  for (final r in d.rules.entries)
                    if (!keys.contains(r.key)) r.key: r.value,
                  ...rules,
                },
        );
    return _commit(
      swap(_data, edit, {
        if (ruleFor != null)
          for (final key in keys) key: ruleFor,
      }),
      // Only the decision is taken back. The alert may have been updated since.
      undo: (d) => swap(d, (e) => e.withDecisionsOf(before), oldRules),
    );
  });

  Future<void> _change(LedgerData Function(LedgerData) edit) =>
      _write(() => _save(edit(_data), _undo));

  Future<void> _commit(
    LedgerData next, {
    required LedgerData Function(LedgerData)? undo,
    Map<String, Entry>? beforeImport,
  }) => _save(next, undo == null ? null : _Undo(undo, beforeImport));

  /// Saves first, so the screen never shows something that would be lost on restart.
  Future<void> _save(LedgerData next, _Undo? undo) async {
    await _store.save(next);
    _undo = undo;
    _show(next);
  }

  void _show(LedgerData data) {
    final next = _resolve(data);
    // An approval names who gets the message, so it can't be used for another route.
    if (data.aiRoute != _data.aiRoute) _forgetApprovals();
    final connected = switch (data.aiRoute) {
      AiRoute.gateway => assistant?.hasSecret,
      AiRoute.ownKey => ownKey?.hasSecret,
    };
    final on = data.aiEnabled && connected == true;
    _consent = on ? _consent ?? Object() : null;
    if (!on) {
      _revisions.clear();
    } else {
      // Entries are immutable. Replacing any contributing record revises the payment,
      // even if its id, category and review reason all stay the same.
      final before = _data.entries.toSet();
      final after = data.entries.toSet();
      void invalidate(ResolvedEntry item) {
        _revisions.remove(item.state == EntryState.merged ? item.relatedId : item.entry.id);
      }

      for (final removed in before.difference(after)) {
        if (_ledger[removed.id] case final item?) invalidate(item);
      }
      for (final added in after.difference(before)) {
        if (next[added.id] case final item?) invalidate(item);
      }
      _revisions.removeWhere((id, _) => next[id]?.review != ReviewReason.uncategorised);
      for (final item in next.all) {
        if (item.review == ReviewReason.uncategorised) {
          _revisions.putIfAbsent(item.entry.id, Object.new);
        }
      }
    }
    _data = data;
    _ledger = next;
    notifyListeners();
  }

  /// Runs [work] only on top of the stored ledger, opening it first if needed. If it can't be
  /// opened this throws and nothing is saved.
  Future<T> _write<T>(Future<T> Function() work) {
    if (erasing) return Future.error(StateError('Erasing ledger'));
    final session = generation;
    return _inOrder(() async {
      if (generation != session) throw StateError('Ledger changed');
      if (!_loaded) await _load();
      return work();
    });
  }

  Future<T> _inOrder<T>(Future<T> Function() work) {
    final result = _queue.then((_) => work());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }
}
