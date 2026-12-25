import '../domain/entry.dart';
import '../domain/payment_app.dart';
import '../domain/savings.dart';

/// Everything the app remembers. Totals are not here because they are always worked out.
class LedgerData {
  const LedgerData({
    this.entries = const [],
    this.rules = const {},
    this.plan,
    this.aiEnabled = false,
    this.unreadDeliveries = const {},
    this.paymentApps = const [],
  });

  factory LedgerData.fromJson(Map<String, dynamic> json) => LedgerData(
    entries: [
      for (final entry in json['entries'] as List<dynamic>? ?? const [])
        Entry.fromJson(entry as Map<String, dynamic>),
    ],
    rules: {
      for (final rule in (json['rules'] as Map<String, dynamic>? ?? const {}).entries)
        rule.key: Category.values.byName(rule.value as String),
    },
    plan: switch (json['plan']) {
      final Map<String, dynamic> plan => SavingsPlan.fromJson(plan),
      _ => null,
    },
    aiEnabled: json['ai_enabled'] == true,
    unreadDeliveries: {
      for (final id in json['unread_deliveries'] as List<dynamic>? ?? const []) id as String,
    },
    paymentApps: switch (json['payment_apps']) {
      final List<dynamic> apps => apps.map(PaymentApp.fromJson).nonNulls.toList(),
      _ => const [],
    },
  );

  final List<Entry> entries;

  /// Remembered categories, by [Entry.merchantKey].
  final Map<String, Category> rules;
  final SavingsPlan? plan;
  final bool aiEnabled;

  /// Meaningless IDs of payment alerts that couldn't be read, so that a repeat is not counted
  /// twice. Nothing the alert said is kept.
  final Set<String> unreadDeliveries;

  int get unreadAlerts => unreadDeliveries.length;

  /// Payment apps the person picked, for Paid via. An app stays here after it is uninstalled,
  /// until they remove it. Has no effect on which alerts are read.
  final List<PaymentApp> paymentApps;

  LedgerData copyWith({
    List<Entry>? entries,
    Map<String, Category>? rules,
    SavingsPlan? Function()? plan,
    bool? aiEnabled,
    Set<String>? unreadDeliveries,
    List<PaymentApp>? paymentApps,
  }) => LedgerData(
    entries: entries ?? this.entries,
    rules: rules ?? this.rules,
    plan: plan == null ? this.plan : plan(),
    aiEnabled: aiEnabled ?? this.aiEnabled,
    unreadDeliveries: unreadDeliveries ?? this.unreadDeliveries,
    paymentApps: paymentApps ?? this.paymentApps,
  );

  Map<String, dynamic> toJson() => {
    'entries': [for (final e in entries) e.toJson()],
    'rules': {for (final r in rules.entries) r.key: r.value.name},
    'plan': plan?.toJson(),
    'ai_enabled': aiEnabled,
    'unread_deliveries': unreadDeliveries.toList(),
    'payment_apps': [for (final app in paymentApps) app.toJson()],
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
