import '../domain/ai_route.dart';
import '../domain/coverage.dart';
import '../domain/entry.dart';
import '../domain/goal.dart';
import '../domain/narration.dart';
import '../domain/payment_app.dart';
import '../domain/savings.dart';
import '../domain/opportunities.dart' show optional;
import '../domain/setup.dart';
import '../domain/week_plan.dart';

/// Everything the app remembers. Totals are not here because they are always worked out.
class LedgerData {
  const LedgerData({
    this.entries = const [],
    this.rules = const {},
    this.plan,
    this.goal,
    this.invalidGoal,
    this.aiEnabled = false,
    this.aiRoute = AiRoute.gateway,
    this.unreadDeliveries = const {},
    this.paymentApps = const [],
    this.language = AppLanguage.english,
    this.setup = SetupStage.fresh,
    this.balances = const [],
    this.leaveAlone = const {},
    this.weekPlan,
    this.keepPlaces = const {},
    this.alsoIn = const {},
    this.newsSeen = 0,
    this.privacySeen = 0,
    this.alertsAgreed = 0,
  });

  factory LedgerData.fromJson(Map<String, dynamic> json) {
    final goal = SavingsGoal.tryParse(json['goal']);
    return LedgerData(
      entries: [
        for (final entry in json['entries'] as List<dynamic>? ?? const [])
          Entry.fromJson(entry as Map<String, dynamic>),
      ],
      rules: {
        // Up to 0.4.0 the key could be a bank's whole line. See [Entry.fromJson].
        for (final rule in (json['rules'] as Map<String, dynamic>? ?? const {}).entries)
          for (final key in {rule.key, ?_namedIn(rule.key)})
            key: Category.values.byName(rule.value as String),
      },
      plan: switch (json['plan']) {
        final Map<String, dynamic> plan => SavingsPlan.fromJson(plan),
        _ => null,
      },
      goal: goal,
      invalidGoal: goal == null ? json['goal'] : null,
      // Off if it names a route this version doesn't know.
      aiEnabled:
          json['ai_enabled'] == true &&
          (json['ai_route'] == null || AiRoute.values.asNameMap().containsKey(json['ai_route'])),
      aiRoute: AiRoute.values.asNameMap()[json['ai_route']] ?? AiRoute.gateway,
      unreadDeliveries: {
        for (final id in json['unread_deliveries'] as List<dynamic>? ?? const []) id as String,
      },
      paymentApps: switch (json['payment_apps']) {
        final List<dynamic> apps => apps.map(PaymentApp.fromJson).nonNulls.toList(),
        _ => const [],
      },
      language: AppLanguage.values.asNameMap()[json['language']] ?? AppLanguage.english,
      setup: _setupFrom(json),
      balances: switch (json['balances']) {
        final List<dynamic> all => all.map(BalanceCheck.tryParse).nonNulls.toList(),
        _ => const [],
      },
      leaveAlone: switch (json['leave_alone']) {
        final List<dynamic> names => {for (final name in names) ?Category.values.asNameMap()[name]},
        _ => const {},
      },
      weekPlan: WeekPlan.tryParse(json['week_plan']),
      keepPlaces: switch (json['keep_places']) {
        final List<dynamic> names => {...names.whereType<String>()},
        _ => const {},
      },
      alsoIn: switch (json['look_in']) {
        final List<dynamic> names => {
          for (final category in optional)
            if (names.contains(category.name)) category,
        },
        _ => const {},
      },
      newsSeen: _mark(json['news_seen']),
      privacySeen: _mark(json['privacy_seen']),
      alertsAgreed: _mark(json['alerts_agreed']),
    );
  }

  static int _mark(Object? saved) => saved is int ? saved : 0;

  static String? _namedIn(String key) => switch (nameInNarration(key)) {
    null || unknownPayee => null,
    final name => merchantKeyOf(name),
  };

  /// A ledger saved before setup existed doesn't say how far it got. If anything was ever
  /// saved in it, somebody is already using the app.
  static SetupStage _setupFrom(Map<String, dynamic> json) {
    if (SetupStage.values.asNameMap()[json['setup']] case final stage?) return stage;
    final entries = json['entries'] as List<dynamic>? ?? const [];
    final untouched = entries.isEmpty && json.keys.every((name) => name == 'entries');
    return untouched ? SetupStage.fresh : SetupStage.done;
  }

  final List<Entry> entries;

  /// Remembered categories, by [Entry.merchantKey].
  final Map<String, Category> rules;

  /// A monthly cap from before weekly plans. Kept until the person clears it.
  final SavingsPlan? plan;
  final SavingsGoal? goal;

  /// Keep unreadable goal data across unrelated saves until explicitly replaced.
  final Object? invalidGoal;
  final bool aiEnabled;

  /// Which way messages go while [aiEnabled]. Never the key or code itself.
  final AiRoute aiRoute;

  /// Meaningless IDs of payment alerts that couldn't be read, so that a repeat is not counted
  /// twice. Nothing the alert said is kept.
  final Set<String> unreadDeliveries;

  /// Payment apps the person picked, for Paid via. An app stays here after it is uninstalled,
  /// until they remove it. Has no effect on which alerts are read.
  final List<PaymentApp> paymentApps;
  final AppLanguage language;
  final SetupStage setup;

  /// The last two bank balances the person gave, oldest first.
  final List<BalanceCheck> balances;

  /// Categories the person doesn't want ideas about. Has no effect on any total.
  final Set<Category> leaveAlone;

  /// The change being tried this week, or waiting for its review.
  final WeekPlan? weekPlan;

  /// Names of places the person doesn't want ideas about.
  final Set<String> keepPlaces;

  /// Categories in [optional] that the person does want ideas about.
  final Set<Category> alsoIn;

  /// The build whose news was read, or the first one installed. 0 for a ledger from before there
  /// was any.
  final int newsSeen;

  /// The [privacyVersion] this person was last told about, 0 for none.
  final int privacySeen;

  /// The [privacyVersion] in which they last agreed to have payment alerts read, 0 for none. It
  /// turns nothing on by itself.
  final int alertsAgreed;

  int get unreadAlerts => unreadDeliveries.length;

  /// Only a ledger nobody has used gets first-time setup. [paymentApps] doesn't count, because
  /// they are picked during setup and a restart has to carry on from there.
  bool get needsSetup =>
      setup != SetupStage.done &&
      entries.isEmpty &&
      rules.isEmpty &&
      plan == null &&
      weekPlan == null &&
      goal == null &&
      invalidGoal == null &&
      !aiEnabled &&
      unreadDeliveries.isEmpty &&
      balances.isEmpty;

  LedgerData copyWith({
    List<Entry>? entries,
    Map<String, Category>? rules,
    SavingsPlan? Function()? plan,
    SavingsGoal? Function()? goal,
    bool? aiEnabled,
    AiRoute? aiRoute,
    Set<String>? unreadDeliveries,
    List<PaymentApp>? paymentApps,
    AppLanguage? language,
    SetupStage? setup,
    List<BalanceCheck>? balances,
    Set<Category>? leaveAlone,
    WeekPlan? Function()? weekPlan,
    Set<String>? keepPlaces,
    Set<Category>? alsoIn,
    int? newsSeen,
    int? privacySeen,
    int? alertsAgreed,
  }) => LedgerData(
    entries: entries ?? this.entries,
    rules: rules ?? this.rules,
    plan: plan == null ? this.plan : plan(),
    goal: goal == null ? this.goal : goal(),
    invalidGoal: goal == null ? invalidGoal : null,
    aiEnabled: aiEnabled ?? this.aiEnabled,
    aiRoute: aiRoute ?? this.aiRoute,
    unreadDeliveries: unreadDeliveries ?? this.unreadDeliveries,
    paymentApps: paymentApps ?? this.paymentApps,
    language: language ?? this.language,
    setup: setup ?? this.setup,
    balances: balances ?? this.balances,
    leaveAlone: leaveAlone ?? this.leaveAlone,
    weekPlan: weekPlan == null ? this.weekPlan : weekPlan(),
    keepPlaces: keepPlaces ?? this.keepPlaces,
    alsoIn: alsoIn ?? this.alsoIn,
    newsSeen: newsSeen ?? this.newsSeen,
    privacySeen: privacySeen ?? this.privacySeen,
    alertsAgreed: alertsAgreed ?? this.alertsAgreed,
  );

  Map<String, dynamic> toJson() => {
    'entries': [for (final e in entries) e.toJson()],
    'rules': {for (final r in rules.entries) r.key: r.value.name},
    'plan': plan?.toJson(),
    'goal': goal?.toJson() ?? invalidGoal,
    'ai_enabled': aiEnabled,
    'ai_route': aiRoute.name,
    'unread_deliveries': unreadDeliveries.toList(),
    'payment_apps': [for (final app in paymentApps) app.toJson()],
    'language': language.name,
    'setup': setup.name,
    'balances': [for (final b in balances) b.toJson()],
    'leave_alone': [for (final c in leaveAlone) c.name],
    'week_plan': ?weekPlan?.toJson(),
    'keep_places': keepPlaces.toList(),
    'look_in': [for (final c in alsoIn) c.name],
    if (newsSeen > 0) 'news_seen': newsSeen,
    if (privacySeen > 0) 'privacy_seen': privacySeen,
    if (alertsAgreed > 0) 'alerts_agreed': alertsAgreed,
  };
}

abstract interface class LedgerStore {
  Future<LedgerData> load();

  /// Replaces what is stored, completely or not at all.
  Future<void> save(LedgerData data);
  Future<void> erase();
}

/// The ledger file exists but cannot be opened with the key on this device.
///
/// It is never replaced automatically. The person decides whether to erase it.
class LedgerLocked implements Exception {
  const LedgerLocked();
  @override
  String toString() => 'LedgerLocked';
}

/// iPhone didn't confirm that the ledger stays out of backups, so it wasn't opened.
class BackupProtectionUnavailable implements Exception {
  const BackupProtectionUnavailable();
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
