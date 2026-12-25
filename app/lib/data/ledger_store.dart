import '../domain/entry.dart';
import '../domain/savings.dart';

/// Everything the app remembers. Totals are not here because they are always worked out.
class LedgerData {
  const LedgerData({
    this.entries = const [],
    this.rules = const {},
    this.plan,
    this.aiEnabled = false,
  });

  final List<Entry> entries;

  /// Remembered categories, by [Entry.merchantKey].
  final Map<String, Category> rules;
  final SavingsPlan? plan;
  final bool aiEnabled;

  LedgerData copyWith({
    List<Entry>? entries,
    Map<String, Category>? rules,
    SavingsPlan? Function()? plan,
    bool? aiEnabled,
  }) => LedgerData(
    entries: entries ?? this.entries,
    rules: rules ?? this.rules,
    plan: plan == null ? this.plan : plan(),
    aiEnabled: aiEnabled ?? this.aiEnabled,
  );

  Map<String, dynamic> toJson() => {
    'entries': [for (final e in entries) e.toJson()],
    'rules': {for (final r in rules.entries) r.key: r.value.name},
    'plan': plan?.toJson(),
    'ai_enabled': aiEnabled,
  };
}

abstract interface class LedgerStore {
  Future<LedgerData> load();

  /// Replaces what is stored, completely or not at all.
  Future<void> save(LedgerData data);
  Future<void> erase();
}

/// Keeps the ledger for this session only. Used by the browser demo and tests.
class MemoryLedgerStore implements LedgerStore {
  MemoryLedgerStore([this._data = const LedgerData()]);

  LedgerData _data;

  @override
  Future<LedgerData> load() async => _data;
  @override
  Future<void> save(LedgerData data) async => _data = data;
  @override
  Future<void> erase() async => _data = const LedgerData();
}
