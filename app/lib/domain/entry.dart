import 'candidate.dart';
import 'narration.dart';

const unknownPayee = 'Unknown payee';
const cardBillPayee = 'Card bill payment';

/// These placeholders say nothing about who received a payment.
bool canRememberPayee(String name) {
  final key = merchantKeyOf(name);
  return key.isNotEmpty &&
      key != merchantKeyOf(unknownPayee) &&
      key != merchantKeyOf(cardBillPayee);
}

/// Bank reporters can coexist with evidence from a payment app.
const bankReporters = {
  'com.kotak811mobilebankingapp.instantsavingsupiscanandpayrecharge': 'Kotak811',
  'com.msf.kbank.mobile': 'Kotak Bank (Old)',
  'com.sbi.lotusintouch': 'YONO SBI',
  'com.hdfcbank.android.now': 'HDFC Bank App',
  'com.csam.icici.bank.imobile': 'ICICI iMobile',
  'com.axis.mobile': 'Axis Mobile',
};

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

/// Versions up to 0.5.0 can't open a ledger that names any other source than their own, so a new
/// one is stored as a source they know, plus a key of its own that they ignore.
enum EntrySource { manual, alert, import, screenshot, voice, statement, message }

EntrySource _storedAs(EntrySource source) =>
    source == EntrySource.message ? EntrySource.import : source;

extension FromMessage on EntrySource {
  /// True for an import too. Nothing else creates one, and v0.5.0 leaves only that of a message.
  bool get isMessage => this == EntrySource.message || this == EntrySource.import;
}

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

/// The payment method can be known even when no app is known.
enum PaymentInstrument { upi, card, cash, bankTransfer, other, unknown }

/// What the person says a payment was made with. [app] is only for Other UPI.
typedef PaidVia = ({PaymentPlatform platform, String? app});

enum EntryKind { expense, refund, transfer, topUp, income, unknown }

/// An alert can say money went out without saying what it was for.
enum PaymentDirection { incoming, outgoing, unknown }

enum EntryStatus {
  settled,
  pending,
  failed,
  unknown;

  bool get isFinal => this == settled || this == failed;
}

enum DuplicateDecision { duplicate, separate }

/// How [reference] is compared. A statement can fill it up with zeros in front.
String referenceKey(String reference) =>
    reference.toUpperCase().replaceFirst(RegExp(r'^0+(?=.)'), '');

/// Whether two references name one payment. Null if they can't tell: UPI, the app and the bank
/// each give the same payment a number of their own, and those look different.
bool? sameReference(String? a, String? b) {
  if (a == null || b == null) return null;
  final (one, other) = (referenceKey(a), referenceKey(b));
  if (one == other) return true;
  String look(String key) => key.replaceAll(RegExp(r'\d'), '9').replaceAll(RegExp(r'[A-Z]'), 'A');
  return look(one) == look(other) ? false : null;
}

/// What a statement said, kept next to a correction so that the same line is known when it is read
/// again. [paise] is null if no amount could be read.
typedef AsRead = ({int? paise, DateTime at, String payee});

/// Which way the money went, as far as anyone has said.
PaymentDirection directionOf(Entry e) => switch (e.userKind ?? e.kind) {
  EntryKind.income || EntryKind.refund => PaymentDirection.incoming,
  EntryKind.transfer when e.userKind == null && e.direction == PaymentDirection.incoming =>
    PaymentDirection.incoming,
  EntryKind.expense || EntryKind.transfer || EntryKind.topUp => PaymentDirection.outgoing,
  EntryKind.unknown => e.direction,
};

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
    required String merchant,
    required int amountPaise,
    required this.kind,
    required this.status,
    PaymentPlatform paymentPlatform = PaymentPlatform.unknown,
    String? paymentApp,
    this.alertSource,
    this.upiReported = false,
    this.reference,
    this.direction = PaymentDirection.unknown,
    this.updatedAt,
    this.maybeSameAs,
    this.conflicting = false,
    this.timeKnown = true,
    this.needsCheck = false,
    this.batch,
    this.asRead,
    this.alsoFrom = const {},
    this.userCategory,
    this.userAmountPaise,
    this.userKind,
    this.userStatus,
    this.duplicateDecision,
    this.userOneOff,
    this.userMerchant,
    this.userPaidVia,
    this.refundOf,
    this.dismissed = false,
  }) : recordedAmountPaise = amountPaise,
       recordedMerchant = merchant,
       recordedPlatform = paymentPlatform,
       recordedApp = paymentApp;

  factory Entry.fromJson(Map<String, dynamic> json) => Entry(
    id: json['id'] as String,
    source: json['from_message'] == true
        ? EntrySource.message
        : EntrySource.values.byName(json['source'] as String),
    paymentPlatform:
        PaymentPlatform.values.where((p) => p.name == json['payment_platform']).firstOrNull ??
        PaymentPlatform.unknown,
    paymentApp: json['payment_platform'] == PaymentPlatform.otherUpi.name
        ? cleanAppName(json['payment_app'])
        : null,
    at: DateTime.parse(json['at'] as String).toUtc(),
    merchant: _readName(json),
    amountPaise: json['amount_paise'] as int,
    userAmountPaise: json['user_amount_paise'] as int?,
    kind: EntryKind.values.byName(json['kind'] as String),
    status: EntryStatus.values.byName(json['status'] as String),
    direction: _named(PaymentDirection.values, json['direction']) ?? PaymentDirection.unknown,
    alertSource: _package(json['alert_source']),
    upiReported: json['upi_reported'] == true,
    reference: json['reference'] as String?,
    updatedAt: switch (json['updated_at']) {
      final String at => DateTime.parse(at).toUtc(),
      _ => null,
    },
    maybeSameAs: json['maybe_same_as'] as String?,
    conflicting: json['conflicting'] == true,
    timeKnown: json['time_known'] != false,
    needsCheck: json['needs_check'] == true,
    batch: json['batch'] as String?,
    asRead: switch (json['as_read']) {
      final Map<String, dynamic> read => (
        paise: read['amount_paise'] as int?,
        at: DateTime.parse(read['at'] as String).toUtc(),
        payee: read['merchant'] as String,
      ),
      _ => null,
    },
    alsoFrom: {
      for (final name in json['also_from'] as List<dynamic>? ?? const [])
        EntrySource.values.byName(name as String),
      if (json['also_from_message'] == true) EntrySource.message,
    },
    userCategory: _named(Category.values, json['category']),
    userKind: _named(EntryKind.values, json['user_kind']),
    userStatus: _named(EntryStatus.values, json['user_status']),
    duplicateDecision: _named(DuplicateDecision.values, json['duplicate_decision']),
    userOneOff: json['one_off'] as bool?,
    userMerchant: cleanAppName(json['user_merchant']),
    userPaidVia: _paidVia(json['user_platform'], json['user_app']),
    refundOf: json['refund_of'] as String?,
    dismissed: json['not_a_transaction'] == true,
  );

  /// Versions up to 0.4.0 kept a bank's whole line as the name.
  static String _readName(Map<String, dynamic> json) {
    final name = json['merchant'] as String;
    final read =
        json['source'] == EntrySource.screenshot.name ||
        json['source'] == EntrySource.statement.name;
    return read ? nameInNarration(name) ?? name : name;
  }

  final String id;
  final EntrySource source;

  /// What the record itself says. Matching compares only these, so that a name or an app the
  /// person picks later can never count a payment twice or drop one.
  final String recordedMerchant;
  final PaymentPlatform recordedPlatform;
  final String? recordedApp;

  final DateTime at;
  final int recordedAmountPaise;

  /// Which of the recorded amounts the person confirmed when sources disagreed.
  final int? userAmountPaise;
  int get amountPaise => userAmountPaise ?? recordedAmountPaise;
  final EntryKind kind;
  final PaymentDirection direction;
  final EntryStatus status;

  /// The package of the app whose alert this came from, as Android named it. Null for everything
  /// else, and for alerts recorded before this was kept. It says who reported the payment. For a bank that
  /// isn't how it was paid, so nothing may fill in [recordedPlatform] from it.
  final String? alertSource;

  /// Explicit UPI wording in a bank alert. It never supplies an app name.
  final bool upiReported;

  PaymentInstrument get instrument => switch (paymentPlatform) {
    PaymentPlatform.phonePe ||
    PaymentPlatform.googlePay ||
    PaymentPlatform.paytm ||
    PaymentPlatform.bhim ||
    PaymentPlatform.otherUpi => PaymentInstrument.upi,
    PaymentPlatform.card => PaymentInstrument.card,
    PaymentPlatform.cash => PaymentInstrument.cash,
    PaymentPlatform.bankTransfer => PaymentInstrument.bankTransfer,
    PaymentPlatform.other => PaymentInstrument.other,
    PaymentPlatform.unknown =>
      upiReported && userPaidVia == null ? PaymentInstrument.upi : PaymentInstrument.unknown,
  };

  String? get actualApp => switch (paymentPlatform) {
    PaymentPlatform.phonePe ||
    PaymentPlatform.googlePay ||
    PaymentPlatform.paytm ||
    PaymentPlatform.bhim => paymentPlatform.label,
    PaymentPlatform.otherUpi => paymentApp,
    _ => null,
  };

  /// Payment reference, used on the phone to match updates to the same payment.
  final String? reference;

  /// When the last alert about this payment was posted, if that was after [at].
  final DateTime? updatedAt;

  /// The ID of an earlier entry that this may only repeat. The phone couldn't tell, so this one
  /// doesn't count until the person says there were two payments.
  final String? maybeSameAs;

  /// Updates to the same alert disagreed, so it can't count until the person has checked it.
  final bool conflicting;

  /// False if only the day is known. [at] is then noon.
  final bool timeKnown;

  /// The amount, date or status wasn't read clearly, so it can't count until the person has
  /// checked it.
  final bool needsCheck;

  /// Shared by everything saved from one set of screenshots or one recap.
  final String? batch;

  /// Only for a line of a statement that no longer says what the statement did.
  final AsRead? asRead;

  /// Other places that reported this same payment.
  final Set<EntrySource> alsoFrom;

  final Category? userCategory;
  final EntryKind? userKind;
  final EntryStatus? userStatus;
  final DuplicateDecision? duplicateDecision;

  /// Whether the person said this purchase won't repeat. Null if they haven't said. It only
  /// affects savings ideas, never a total.
  final bool? userOneOff;

  /// The person's own name for whoever was paid.
  final String? userMerchant;
  final PaidVia? userPaidVia;

  /// The ID of the purchase that the person says this refund is for.
  final String? refundOf;

  /// The person said that this alert was no transaction. It is kept only so that the same alert
  /// isn't recorded again, and the ledger leaves it out. Versions up to 0.5.1 ignore this, and put
  /// it back in Review.
  final bool dismissed;

  /// The name to show.
  String get merchant => userMerchant ?? recordedMerchant;
  String get merchantKey => merchantKeyOf(merchant);
  String get recordedKey => merchantKeyOf(recordedMerchant);

  /// What the source said, whatever was put right since.
  AsRead get said => asRead ?? (paise: recordedAmountPaise, at: at, payee: recordedMerchant);
  AsRead? get _keptSaid => source == EntrySource.statement ? said : null;

  PaymentPlatform get paymentPlatform => userPaidVia?.platform ?? recordedPlatform;

  /// The payment app's own name, such as a bank's, when [paymentPlatform] is Other UPI. The person
  /// picked it from the apps on their phone. Null for everything else.
  String? get paymentApp => userPaidVia == null ? recordedApp : userPaidVia!.app;

  /// What to show after "Paid via".
  String get paidVia => paymentApp ?? paymentPlatform.label;

  /// Whether a bank app reported this. The UPI apps always say which app paid, and a bank can't.
  /// A combined record may also have evidence from the payment app. Older
  /// records without the bank package rely on their original platform.
  bool get isBankAlert =>
      source == EntrySource.alert &&
      (bankReporters.containsKey(alertSource) ||
          recordedPlatform == PaymentPlatform.unknown ||
          recordedPlatform == PaymentPlatform.card);

  /// [paymentPlatform] and [paymentApp] are what was recorded. They belong together, so a new
  /// platform replaces both. [merchant] and [paidVia] are what the person says instead.
  Entry withDecision({
    String? reportedMerchant,
    bool? upiReported,
    PaymentPlatform? paymentPlatform,
    String? paymentApp,
    Category? category,
    int? confirmedAmount,
    EntryKind? kind,
    EntryStatus? status,
    DuplicateDecision? duplicate,
    bool? oneOff,
    String? merchant,
    PaidVia? paidVia,
    String? refundOf,
    bool? dismissed,
  }) => _decided(
    paymentPlatform ?? recordedPlatform,
    paymentPlatform == null ? recordedApp : paymentApp,
    category ?? userCategory,
    confirmedAmount ?? userAmountPaise,
    kind ?? userKind,
    status ?? userStatus,
    duplicate ?? duplicateDecision,
    oneOff ?? userOneOff,
    merchant ?? userMerchant,
    paidVia ?? userPaidVia,
    refundOf ?? this.refundOf,
    reportedMerchant: reportedMerchant,
    upiReported: upiReported,
    dismissed: dismissed,
  );

  /// This refund with [purchase] as the order it is for, or with none chosen.
  Entry withRefundOf(String? purchase) => _decided(
    recordedPlatform,
    recordedApp,
    userCategory,
    userAmountPaise,
    userKind,
    userStatus,
    duplicateDecision,
    userOneOff,
    userMerchant,
    userPaidVia,
    purchase,
  );

  /// After the person has looked at an unclear reading and put right whatever was wrong. Saying
  /// yes to it also says that the payment went through.
  Entry checked({int? amountPaise, String? merchant, DateTime? at, bool? timeKnown}) => Entry(
    id: id,
    source: source,
    paymentPlatform: recordedPlatform,
    paymentApp: recordedApp,
    at: at ?? this.at,
    merchant: merchant ?? recordedMerchant,
    amountPaise: amountPaise ?? recordedAmountPaise,
    userAmountPaise: amountPaise == null ? userAmountPaise : null,
    kind: kind,
    status: status,
    alertSource: alertSource,
    upiReported: upiReported,
    reference: reference,
    direction: direction,
    updatedAt: updatedAt,
    maybeSameAs: maybeSameAs,
    conflicting: conflicting,
    timeKnown: timeKnown ?? this.timeKnown,
    batch: batch,
    asRead: amountPaise == null && merchant == null && at == null ? asRead : _keptSaid,
    alsoFrom: alsoFrom,
    userCategory: userCategory,
    userKind: userKind,
    userStatus: userStatus ?? (status == EntryStatus.unknown ? EntryStatus.settled : null),
    duplicateDecision: duplicateDecision,
    userOneOff: userOneOff,
    userMerchant: merchant == null ? userMerchant : null,
    userPaidVia: userPaidVia,
    refundOf: refundOf,
  );

  /// This entry after another record of the same payment. Only gaps are filled in: what was
  /// recorded first stays.
  Entry alsoSeen(Candidate other) {
    final timed = !timeKnown && other.timeKnown;
    final named = recordedMerchant == unknownPayee && other.payee != unknownPayee;
    return Entry(
      id: id,
      source: source,
      paymentPlatform:
          recordedPlatform == PaymentPlatform.unknown &&
              (!isBankAlert ||
                  other.platform == PaymentPlatform.card && !upiReported && !other.shaky)
          ? other.platform
          : recordedPlatform,
      paymentApp: recordedApp,
      at: timed ? other.at : at,
      merchant: named ? other.payee : recordedMerchant,
      amountPaise: recordedAmountPaise,
      userAmountPaise: userAmountPaise,
      kind: kind,
      status: status.isFinal || other.shaky ? status : other.status,
      alertSource: alertSource,
      upiReported: upiReported,
      reference: reference ?? other.reference,
      direction: direction == PaymentDirection.unknown ? other.direction : direction,
      updatedAt: updatedAt,
      maybeSameAs: maybeSameAs,
      conflicting: conflicting,
      timeKnown: timeKnown || timed,
      needsCheck: needsCheck && (other.shaky || other.amountPaise != amountPaise),
      batch: batch,
      asRead: timed || named ? _keptSaid : asRead,
      alsoFrom: {...alsoFrom, if (other.source != source) other.source},
      userCategory: userCategory,
      userKind: userKind,
      userStatus: userStatus,
      duplicateDecision: duplicateDecision,
      userOneOff: userOneOff,
      userMerchant: userMerchant,
      userPaidVia: userPaidVia,
      refundOf: refundOf,
    );
  }

  /// What this entry records, with exactly the decisions made on [other].
  /// Whether everything the person decided about this is the same as for [other].
  bool isDecidedLike(Entry other) =>
      userCategory == other.userCategory &&
      userAmountPaise == other.userAmountPaise &&
      userKind == other.userKind &&
      userStatus == other.userStatus &&
      duplicateDecision == other.duplicateDecision &&
      userOneOff == other.userOneOff &&
      userMerchant == other.userMerchant &&
      userPaidVia == other.userPaidVia &&
      refundOf == other.refundOf &&
      dismissed == other.dismissed;

  Entry withDecisionsOf(Entry other) => _decided(
    recordedPlatform,
    recordedApp,
    other.userCategory,
    other.userAmountPaise,
    other.userKind,
    other.userStatus,
    other.duplicateDecision,
    other.userOneOff,
    other.userMerchant,
    other.userPaidVia,
    other.refundOf,
    dismissed: other.dismissed,
  );

  Entry _decided(
    PaymentPlatform platform,
    String? app,
    Category? category,
    int? confirmedAmount,
    EntryKind? kind,
    EntryStatus? status,
    DuplicateDecision? duplicate,
    bool? oneOff,
    String? name,
    PaidVia? paidVia,
    String? refundOf, {
    String? reportedMerchant,
    bool? upiReported,
    bool? dismissed,
  }) => Entry(
    id: id,
    source: source,
    paymentPlatform: platform,
    paymentApp: app,
    at: at,
    merchant: reportedMerchant ?? recordedMerchant,
    amountPaise: recordedAmountPaise,
    userAmountPaise: confirmedAmount,
    kind: this.kind,
    status: this.status,
    alertSource: alertSource,
    upiReported: upiReported ?? this.upiReported,
    reference: reference,
    direction: direction,
    updatedAt: updatedAt,
    maybeSameAs: maybeSameAs,
    conflicting: conflicting,
    timeKnown: timeKnown,
    needsCheck: needsCheck,
    batch: batch,
    asRead: asRead,
    alsoFrom: alsoFrom,
    userCategory: category,
    userKind: kind,
    userStatus: status,
    duplicateDecision: duplicate,
    userOneOff: oneOff,
    userMerchant: name,
    userPaidVia: paidVia,
    refundOf: refundOf,
    dismissed: dismissed ?? this.dismissed,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'source': _storedAs(source).name,
    if (source == EntrySource.message) 'from_message': true,
    'payment_platform': recordedPlatform.name,
    'payment_app': ?recordedApp,
    'alert_source': ?alertSource,
    if (upiReported) 'upi_reported': true,
    'at': at.toUtc().toIso8601String(),
    'merchant': recordedMerchant,
    'amount_paise': recordedAmountPaise,
    'user_amount_paise': ?userAmountPaise,
    'kind': kind.name,
    'status': status.name,
    if (direction != PaymentDirection.unknown) 'direction': direction.name,
    if (reference != null) 'reference': reference,
    if (updatedAt != null) 'updated_at': updatedAt!.toUtc().toIso8601String(),
    if (maybeSameAs != null) 'maybe_same_as': maybeSameAs,
    if (conflicting) 'conflicting': true,
    if (!timeKnown) 'time_known': false,
    if (needsCheck) 'needs_check': true,
    if (batch != null) 'batch': batch,
    if (asRead case final read?)
      'as_read': {
        'amount_paise': ?read.paise,
        'at': read.at.toUtc().toIso8601String(),
        'merchant': read.payee,
      },
    if (alsoFrom.isNotEmpty)
      'also_from': [
        ...{for (final from in alsoFrom) _storedAs(from).name},
      ],
    if (alsoFrom.contains(EntrySource.message)) 'also_from_message': true,
    if (userCategory != null) 'category': userCategory!.name,
    if (userKind != null) 'user_kind': userKind!.name,
    if (userStatus != null) 'user_status': userStatus!.name,
    if (duplicateDecision != null) 'duplicate_decision': duplicateDecision!.name,
    if (userOneOff != null) 'one_off': userOneOff,
    'user_merchant': ?userMerchant,
    if (userPaidVia case final via?) ...{'user_platform': via.platform.name, 'user_app': ?via.app},
    'refund_of': ?refundOf,
    if (dismissed) 'not_a_transaction': true,
  };

  static final _packageName = RegExp(r'^[A-Za-z][A-Za-z0-9_]*(?:\.[A-Za-z][A-Za-z0-9_]*)+$');

  /// Null for anything [toJson] can't have written.
  static String? _package(Object? name) =>
      name is String && name.length <= 255 && _packageName.hasMatch(name) ? name : null;

  static PaidVia? _paidVia(Object? platform, Object? app) {
    final known = PaymentPlatform.values.where((p) => p.name == platform).firstOrNull;
    if (known == null) return null;
    return (platform: known, app: known == PaymentPlatform.otherUpi ? cleanAppName(app) : null);
  }
}

T? _named<T extends Enum>(List<T> values, Object? name) =>
    name == null ? null : values.byName(name as String);

/// The form of a merchant name used for matching: lower case, single spaces.
String merchantKeyOf(String merchant) =>
    merchant.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');

/// Characters that change how text looks without showing up themselves. The two joiners are not
/// among them, because Indian scripts need them.
final _hidden = RegExp(r'(?![\u200C\u200D])\p{Cf}', unicode: true);
final _gap = RegExp(r'[\s\p{Cc}]+', unicode: true);
final _visible = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// An app's name, made safe to store and show: one line of at most 40 characters with nothing
/// hidden in it. Null if no letter or digit is left, or if [name] isn't text.
///
/// The name comes from another app, so it could say anything.
String? cleanAppName(Object? name) {
  if (name is! String) return null;
  final line = name.replaceAll(_hidden, '').replaceAll(_gap, ' ').trim();
  final short = String.fromCharCodes(line.runes.take(40)).trimRight();
  return _visible.hasMatch(short) ? short : null;
}
