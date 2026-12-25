const unknownPayee = 'Unknown payee';

enum Category {
  food('Food'),
  travel('Travel'),
  groceries('Groceries'),
  shopping('Shopping'),
  utilities('Bills'),
  health('Health'),
  education('Education'),
  entertainment('Entertainment'),
  other('Other'),
  uncategorised('Uncategorised');

  const Category(this.label);
  final String label;

  /// What a person can pick. Uncategorised is the absence of a choice.
  static List<Category> get choices => values.where((c) => c != uncategorised).toList();
}

enum EntrySource { manual, alert, import }

/// How the payment was made, independent of how it reached the ledger.
enum PaymentPlatform {
  phonePe('PhonePe'),
  googlePay('Google Pay'),
  paytm('Paytm'),
  bhim('BHIM'),
  otherUpi('Other UPI'),
  card('Card'),
  cash('Cash'),
  bankTransfer('Bank transfer'),
  other('Other'),
  unknown('Unknown');

  const PaymentPlatform(this.label);
  final String label;
}

enum EntryKind { expense, refund, transfer, topUp, income, unknown }

enum EntryStatus {
  settled,
  pending,
  failed,
  unknown;

  bool get isFinal => this == settled || this == failed;
}

enum DuplicateDecision { duplicate, separate }

/// One recorded event plus whatever the person has said about it.
///
/// Totals, categories and review reasons are derived from entries every time and never
/// stored, so a correction or an undo cannot leave a stale number behind. The original
/// alert text is not kept.
class Entry {
  const Entry({
    required this.id,
    required this.source,
    required this.at,
    required this.merchant,
    required this.amountPaise,
    required this.kind,
    required this.status,
    this.paymentPlatform = PaymentPlatform.unknown,
    this.reference,
    this.updatedAt,
    this.maybeSameAs,
    this.conflicting = false,
    this.userCategory,
    this.userKind,
    this.userStatus,
    this.duplicateDecision,
  });

  factory Entry.fromJson(Map<String, dynamic> json) => Entry(
    id: json['id'] as String,
    source: EntrySource.values.byName(json['source'] as String),
    paymentPlatform:
        PaymentPlatform.values.where((p) => p.name == json['payment_platform']).firstOrNull ??
        PaymentPlatform.unknown,
    at: DateTime.parse(json['at'] as String).toUtc(),
    merchant: json['merchant'] as String,
    amountPaise: json['amount_paise'] as int,
    kind: EntryKind.values.byName(json['kind'] as String),
    status: EntryStatus.values.byName(json['status'] as String),
    reference: json['reference'] as String?,
    updatedAt: switch (json['updated_at']) {
      final String at => DateTime.parse(at).toUtc(),
      _ => null,
    },
    maybeSameAs: json['maybe_same_as'] as String?,
    conflicting: json['conflicting'] == true,
    userCategory: _named(Category.values, json['category']),
    userKind: _named(EntryKind.values, json['user_kind']),
    userStatus: _named(EntryStatus.values, json['user_status']),
    duplicateDecision: _named(DuplicateDecision.values, json['duplicate_decision']),
  );

  final String id;
  final EntrySource source;
  final PaymentPlatform paymentPlatform;
  final DateTime at;
  final String merchant;
  final int amountPaise;
  final EntryKind kind;
  final EntryStatus status;

  /// Payment reference, used on the phone to match updates to the same payment.
  final String? reference;

  /// When the last alert about this payment was posted, if that was after [at].
  final DateTime? updatedAt;

  /// The ID of an earlier entry that this may only repeat. The phone couldn't tell, so this one
  /// doesn't count until the person says there were two payments.
  final String? maybeSameAs;

  /// Updates to the same alert disagreed, so it can't count until the person has checked it.
  final bool conflicting;

  final Category? userCategory;
  final EntryKind? userKind;
  final EntryStatus? userStatus;
  final DuplicateDecision? duplicateDecision;

  String get merchantKey => merchantKeyOf(merchant);

  Entry withDecision({
    PaymentPlatform? paymentPlatform,
    Category? category,
    EntryKind? kind,
    EntryStatus? status,
    DuplicateDecision? duplicate,
  }) => _decided(
    paymentPlatform ?? this.paymentPlatform,
    category ?? userCategory,
    kind ?? userKind,
    status ?? userStatus,
    duplicate ?? duplicateDecision,
  );

  /// What this entry records, with exactly the decisions made on [other].
  Entry withDecisionsOf(Entry other) => _decided(
    paymentPlatform,
    other.userCategory,
    other.userKind,
    other.userStatus,
    other.duplicateDecision,
  );

  Entry _decided(
    PaymentPlatform platform,
    Category? category,
    EntryKind? kind,
    EntryStatus? status,
    DuplicateDecision? duplicate,
  ) => Entry(
    id: id,
    source: source,
    paymentPlatform: platform,
    at: at,
    merchant: merchant,
    amountPaise: amountPaise,
    kind: this.kind,
    status: this.status,
    reference: reference,
    updatedAt: updatedAt,
    maybeSameAs: maybeSameAs,
    conflicting: conflicting,
    userCategory: category,
    userKind: kind,
    userStatus: status,
    duplicateDecision: duplicate,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'source': source.name,
    'payment_platform': paymentPlatform.name,
    'at': at.toUtc().toIso8601String(),
    'merchant': merchant,
    'amount_paise': amountPaise,
    'kind': kind.name,
    'status': status.name,
    if (reference != null) 'reference': reference,
    if (updatedAt != null) 'updated_at': updatedAt!.toUtc().toIso8601String(),
    if (maybeSameAs != null) 'maybe_same_as': maybeSameAs,
    if (conflicting) 'conflicting': true,
    if (userCategory != null) 'category': userCategory!.name,
    if (userKind != null) 'user_kind': userKind!.name,
    if (userStatus != null) 'user_status': userStatus!.name,
    if (duplicateDecision != null) 'duplicate_decision': duplicateDecision!.name,
  };
}

T? _named<T extends Enum>(List<T> values, Object? name) =>
    name == null ? null : values.byName(name as String);

/// The form of a merchant name used for matching: lower case, single spaces.
String merchantKeyOf(String merchant) =>
    merchant.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');
