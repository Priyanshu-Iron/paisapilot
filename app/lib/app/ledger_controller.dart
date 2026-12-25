import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../assistant/classify_client.dart';
import '../capture/alert_parser.dart';
import '../data/ledger_store.dart';
import '../domain/entry.dart';
import '../domain/ledger.dart';
import '../domain/purpose_hints.dart';
import '../domain/savings.dart';

/// Exactly what would be sent for one entry. Creating one sends nothing.
class HintPreview {
  HintPreview._(this.entryId, this.hints) : body = requestBody(hints);

  final String entryId;
  final List<String> hints;

  /// The complete request body, character for character.
  final String body;
  bool _used = false;
}

/// The app's single source of truth. Every screen reads [ledger], which is worked out again
/// after each change, so views cannot disagree.
class LedgerController extends ChangeNotifier {
  LedgerController({
    required this._store,
    required this.hints,
    required this.clock,
    required this.newId,
    this.parser,
    this.ai,
  });

  final LedgerStore _store;
  final PurposeHints hints;
  final DateTime Function() clock;
  final String Function() newId;
  final AlertParser? parser;

  /// Null when this build has no gateway.
  final ClassifyClient? ai;

  LedgerData _data = const LedgerData();
  late Ledger _ledger = _resolve(_data);
  LedgerData Function(LedgerData)? _undo;
  Future<void> _queue = Future.value();

  LedgerData get data => _data;
  Ledger get ledger => _ledger;
  bool get canUndo => _undo != null;

  Ledger _resolve(LedgerData data) => Ledger.resolve(data.entries, rules: data.rules, hints: hints);

  Future<void> load() => _inOrder(() async => _show(await _store.load()));

  Future<void> addExpense({
    required String merchant,
    required int amountPaise,
    required DateTime at,
    Category? category,
  }) {
    final name = merchant.trim().replaceAll(RegExp(r'\s+'), ' ');
    return _add(
      Entry(
        id: newId(),
        source: EntrySource.manual,
        at: at,
        merchant: name.isEmpty ? unknownPayee : name,
        amountPaise: amountPaise,
        kind: EntryKind.expense,
        status: EntryStatus.settled,
        userCategory: category,
      ),
      undoable: true,
    );
  }

  /// Reads one alert and records it. Returns null if it was not a payment from a chosen app.
  Future<Entry?> captureAlert({
    required String source,
    required String text,
    required DateTime receivedAt,
  }) async {
    final entry = parser?.parse(source: source, text: text, receivedAt: receivedAt);
    if (entry != null) await _add(entry, undoable: false);
    return entry;
  }

  Future<void> chooseCategory(String id, Category category, {bool remember = false}) =>
      _decide(id, (e) => e.withDecision(category: category), ruleFor: remember ? category : null);

  Future<void> decideDuplicate(String id, DuplicateDecision decision) =>
      _decide(id, (e) => e.withDecision(duplicate: decision));

  Future<void> clarifyKind(String id, EntryKind kind) =>
      _decide(id, (e) => e.withDecision(kind: kind));

  Future<void> clarifyStatus(String id, EntryStatus status) =>
      _decide(id, (e) => e.withDecision(status: status));

  Future<void> undo() => _inOrder(() async {
    final reverse = _undo;
    if (reverse == null) return;
    await _commit(reverse(_data), undo: null);
  });

  Future<void> setPlan(SavingsPlan plan) => _change((d) => d.copyWith(plan: () => plan));
  Future<void> endPlan() => _change((d) => d.copyWith(plan: () => null));
  Future<void> setAiEnabled(bool on) => _change((d) => d.copyWith(aiEnabled: on));

  Future<void> eraseAll() => _inOrder(() async {
    await _store.erase();
    _undo = null;
    _show(const LedgerData());
  });

  /// What could be sent to help categorise this entry, or null if there is nothing safe to
  /// send, AI is off, or the entry does not need a category.
  HintPreview? previewFor(String id) {
    if (!_data.aiEnabled || ai == null || !_needsCategory(id)) return null;
    final words = hints.sendable(_ledger[id]!.entry.merchant);
    return words.isEmpty ? null : HintPreview._(id, List.unmodifiable(words));
  }

  /// Sends an approved preview once. The answer is a suggestion and changes nothing here.
  Future<AiOutcome> send(HintPreview approved) async {
    final client = ai;
    if (approved._used || client == null || !_data.aiEnabled || !_needsCategory(approved.entryId)) {
      throw StateError('This approval is no longer valid.');
    }
    approved._used = true;
    final outcome = await client.classify(approved.hints);
    return _data.aiEnabled && _needsCategory(approved.entryId) ? outcome : const AiStale();
  }

  bool _needsCategory(String id) => _ledger[id]?.review == ReviewReason.uncategorised;

  Future<void> _add(Entry entry, {required bool undoable}) => _inOrder(
    () => _commit(
      _data.copyWith(entries: [..._data.entries, entry]),
      undo: undoable
          ? (d) => d.copyWith(entries: d.entries.where((e) => e.id != entry.id).toList())
          : _undo,
    ),
  );

  Future<void> _decide(String id, Entry Function(Entry) edit, {Category? ruleFor}) => _inOrder(() {
    final before = _data.entries.firstWhere((e) => e.id == id);
    final key = before.merchantKey;
    final oldRule = _data.rules[key];
    LedgerData swap(LedgerData d, Entry entry, Category? rule) => d.copyWith(
      entries: [for (final e in d.entries) e.id == id ? entry : e],
      rules: ruleFor == null
          ? null
          : {
              for (final r in d.rules.entries)
                if (r.key != key) r.key: r.value,
              key: ?rule,
            },
    );
    return _commit(swap(_data, edit(before), ruleFor), undo: (d) => swap(d, before, oldRule));
  });

  Future<void> _change(LedgerData Function(LedgerData) edit) =>
      _inOrder(() => _commit(edit(_data), undo: _undo));

  /// Saves first, so the screen never shows something that would be lost on restart.
  Future<void> _commit(LedgerData next, {required LedgerData Function(LedgerData)? undo}) async {
    await _store.save(next);
    _undo = undo;
    _show(next);
  }

  void _show(LedgerData data) {
    _data = data;
    _ledger = _resolve(data);
    notifyListeners();
  }

  Future<void> _inOrder(Future<void> Function() work) {
    final result = _queue.then((_) => work());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }
}
