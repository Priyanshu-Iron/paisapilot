import '../domain/calendar.dart';
import '../domain/entry.dart';
import '../assistant/gateway.dart' show AiProblem;
import '../domain/setup.dart';
import 'languages/bengali.dart';
import 'languages/gujarati.dart';
import 'languages/kannada.dart';
import 'languages/malayalam.dart';
import 'languages/marathi.dart';
import 'languages/odia.dart';
import 'languages/punjabi.dart';
import 'languages/tamil.dart';
import 'languages/telugu.dart';

/// Text that exists in every language. A new label has to be written in each to compile.
///
/// Hindi is written here in full. The others leave consent, keys, erasing and Settings in
/// English, which `SafetyInEnglish` does for them. What isn't listed here is English everywhere,
/// and [languageCoverage] says so wherever the language is chosen. Keep it true.
abstract class Strings {
  const Strings();

  static const Strings english = _English();
  static const Strings hindi = _Hindi();

  static Strings of(AppLanguage language) => switch (language) {
    AppLanguage.english => english,
    AppLanguage.hindi => hindi,
    AppLanguage.bengali => const Bengali(),
    AppLanguage.marathi => const Marathi(),
    AppLanguage.telugu => const Telugu(),
    AppLanguage.tamil => const Tamil(),
    AppLanguage.gujarati => const Gujarati(),
    AppLanguage.kannada => const Kannada(),
    AppLanguage.malayalam => const Malayalam(),
    AppLanguage.punjabi => const Punjabi(),
    AppLanguage.odia => const Odia(),
  };

  AppLanguage get language;
  DateNames get dates;

  /// What the parts about consent, keys and erasing are written in, for a screen reader.
  Strings get safety => this;

  // Transaction review
  String get conflictSummary;
  String get shakySummary;
  String get shakyTitle;
  String get shakyHelp;
  String get shakyRight;
  String get shakyFix;
  String get shakyRemove;
  String get unclearType;
  String get transaction;
  String get partyUnknown;
  String get chooseType;
  String get changeType;
  String get typeHelp;
  String get conflictHelp;
  String get receivedMoney;
  String get transferMoney;
  String get purchase;
  String get outgoing;
  String get refundType;
  String get notSpent;
  String get gotMoney;
  String get sentMoney;
  String get bought;
  String get wentThrough;
  String get checkStatus;
  String get succeeded;
  String get didFail;
  String get later;
  String get typeSaved;
  String get paymentRef;
  String get fromAlert;
  String get fromScreenshot;
  String get fromVoice;
  String get fromStatement;
  String get fromMessage;

  /// Which app's alert this was. For a bank, that isn't the app that paid.
  String reportedBy(String name);
  String get edit;
  String get recordedAs;

  // Shared
  String get back;
  String get saveFailed;
  String get savedNotSwitched;

  String get undo;
  String get retry;
  String get invalidGoal;
  String get erase;
  String get eraseTitle;
  String get keep;
  String get eraseDetail;
  String get eraseAndroid;
  String get eraseFailed;
  String get captureFailed;
  String get manualFailed;
  String get keepAlerts;
  String get manualWarning;
  String get checking;
  String get eraseAgain;
  String get lockedTitle;
  String get lockedBody;
  String get openFailed;
  String get openDetail;
  String get backupFailed;
  String get assistant;
  String get assistantOff;
  String get assistantConsent;
  String assistantNotSetUp(String host);
  String get assistantSwitchedOff;
  String get assistantUnchecked;
  String get assistantWorking;
  String assistantTrouble(AiProblem problem);
  String assistantProblem(AiProblem problem);
  String get connect;
  String get checkAndConnect;
  String get checkConnection;
  String get checkingGateway;
  String get codeLabel;
  String codeDetail(String host);
  String get codeKeptOnDevice;
  String get codeKeptInPage;
  String get disconnect;
  String get disconnectTitle;
  String get disconnectDetail;
  String get keepConnected;
  String get aiTitle;
  String get aiBody;
  String get aiPromise;
  String get trialTitle;
  String trialDetail(String host);
  String trialLeft(int left);
  String get trialUnchecked;
  String get trialCheck;
  String get trialOver;
  String get trialOverOffline;
  String get trialStart;
  String trialAsks(String host);
  String get trialLimits;
  String get trialGet;
  String get keyTitle;
  String get keyDetail;
  String get keySaved;
  String get keyWorking;
  String get keySource;
  String get keyKept;
  String get keyUntested;
  String get keyCaution;
  String get keyLabel;
  String get keySave;
  String get keyErase;
  String get keyEraseTitle;
  String get keyEraseDetail;
  String get keyKeep;
  String get offlineMode;
  String get offlineModeDetail;
  String get aiContinue;
  String get cancel;
  String get yourData;
  String get iosBackup;
  String get androidBackup;
  // Language
  String get chooseLanguage;
  String get languageCoverage;

  // Setup: welcome
  String step(int number, int total);
  String startedOver({required bool alerts});
  String get welcomeFirst;
  String get welcomeSecond;
  String get welcomeBody;
  String get sampleLedger;
  String get sampleDate;
  String get sampleTotal;
  String get sampleNote;
  String get localTitle;
  String get localBody;
  String get offlineTitle;
  String get offlineBody;
  String get approvalTitle;
  String get approvalBody;
  String get getStarted;

  // Setup: how to add expenses
  String get captureTitle;
  String get captureBody;
  String get manualTitle;
  String get manualBody;
  String get manualApps;
  String get useManual;
  String get manualOnly;
  String get optional;
  String get alertsBody;
  String get alertsDecision;
  String get setUpAlerts;
  String get changeLater;
  String get continueWithAlerts;
  String get continueManually;

  // Savings goal
  String get setGoal;
  String get goalOffer;
  String get goalBody;
  String get goalName;
  String get goalNameError;
  String get goalAmount;
  String get goalAmountError;
  String get saveGoal;
  String get skipGoal;
  String get editGoal;
  String get removeGoal;
  String get goalSaved;
  String get goalRemoved;
  String goalTarget(String amount);
  String goalProgress(String saved, String target);
  String goalReached(String saved, String target);
  String get asideAmount;
  String get addAside;
  String asideAdded(String amount);
  String takeBackAside(String amount, String date);
  String asideTakenBack(String amount);
  String get takeOutAside;
  String asideTakenOut(String amount);
  String asideTooMuch(String amount);

  // UPI apps on this phone
  String get upiAppsTitle;
  String get upiAppsChecking;
  String get upiAppsNone;
  String get upiAppsUnavailable;
  String get upiAppsUnsupported;
  String get upiAppsPrivacy;
  String get appReadsAlerts;
  String get appAlertsUnknown;
  String get appManualOnly;
  String get appMissing;
  String bankConsentTitle(String app);
  String get bankConsentBody;
  String bankConsentAllow(String app);
  String get notNow;

  // Payment alerts
  String get alertsTitle;
  String get alertStalled;
  String get alertsUnsaved;
  String get alertsOff;
  String get alertsDenied;
  String get alertsPaused;
  String get alertsConnecting;
  String alertsOn(String apps);
  String get alertsUnavailable;
  String get retryAlerts;
  String get remindTitle;
  String get remindDetail;
  String remindAt(String time);
  String get remindChange;
  String get remindBlocked;
  String get tileTitle;
  String get tileDetail;
  String get tileAdd;
  String get tileAdded;
  String get tileByHand;
  String get findMissing;
  String get fullStatement;
  String recentDays(int days);
  String get staleMatches;
  String get checkStatementRow;
  String get rowRepeated;
  String recoveryCounts(int gaps, int same, int check, int skipped);
  String get recordedSources;
  String get possibleGaps;
  String get recoveryHelp;
  String get coverageTitle;
  String get coverageNone;
  String get coverageHeld;
  String get checkBalance;
  String get balanceLeavesOut;
  String get balanceDetail;
  String get balanceNow;
  String get balanceUnclear;
  String get balanceSay;
  String get balanceSave;
  String get balancesForget;
  String get balancesForgotten;
  String coverageTally(int count, String total);
  String balanceFirst(String balance);
  String balanceGap(String amount, String since);
  String balanceMore(String amount, String since);
  String balanceFits(String since);
  String sourceName(EntrySource source);
  String get alertsNotRunning;
  String lastAlert(String when);
  String unreadAlerts(int count);
  String droppedAlerts(int count);
  String get chooseApps;
  String get pause;
  String get broadAccess;
  String get openAccess;
  String get changeAccess;
  String get accessHint;
  String get restrictedHint;
  String get queueNote;
  String earlierDropped(int count);
  String hiddenAlerts(int count);
  String get clearDropped;

  // Menu and Today
  String get today;
  String get transactions;
  String get save;
  String get settings;
  String get recordedSpend;
  String get week;
  String get month;
  String get addExpense;
  String get addScreenshot;
  String get addFile;
  String get addMessage;
  String get addVoice;
  String get emptyTitle;
  String get emptyBody;
  String get recent;
  String get viewAll;

  // Insights
  String get insights;
  String get insightsEmptyTitle;
  String get insightsEmptyBody;
  String get nothingInPeriod;

  /// Opens a page that is in English only, which the detail says.
  String get askMoney;
  String get askMoneyDetail;
  String get earlierPeriod;
  String get laterPeriod;
  String get byApp;
  String get byCategory;
  String get topPlaces;
  String get notKnown;
  String get nameTheApp;
  String get workedOutHere;
  String soFar(String period);
  String payments(int count);

  /// [way] is 1 for more, -1 for less and 0 for the same.
  String comparedWith(String amount, int way, String before, {required bool sameDays});
  String grewMost(String category, String amount);

  /// [count] is three or more.
  String smallRepeats(String shop, int count, String limit, String amount);
  String get howTotal;

  /// Above the records a total leaves out.
  String get notInTotal;
  String waitingNotCounted(int count);

  // Categories and ways to pay

  /// In the order of [Category].
  List<String> get categories;
  String get otherUpi;
  String get card;
  String get cash;
  String get bankTransfer;
  String get otherWay;
  String get unknownWay;
  String get paidViaLabel;
  String get anotherApp;

  // Adding and editing an expense
  String get newExpense;
  String get amountInRupees;
  String get amountError;
  String get whereSpent;
  String get whereError;
  String get category;
  String get saveExpense;
  String added(String amount);
  String optionalLabel(String label);
  String get editTitle;
  String get name;
  String get nameError;
  String alsoForOthers(int count);
  String get alsoForOthersNote;
  String get fixedByAlert;
  String get fixedByRecords;
  String get saveChanges;

  // Transactions and Review
  String get review;
  String get nothingToCheck;
  String get allIncluded;
  String get onlyYou;
  String get searchHint;
  String get all;
  String get expenses;
  String get refunds;
  String get noMatches;
  String get clearSearch;

  /// The filter for when payments were made.
  String get whenPaid;
  String get chooseDates;
  String get resetFilters;

  /// Why the parts of a chart can add up to more than the total.
  String cameBack(String amount);
  String spent(String amount);
  String get recorded;
  String get samePayment;
  String get duplicate;
  String get pending;
  String get failed;
  String get needsCategory;
  String get maybeDuplicate;
  String get maybeFailed;
  String get refundAlone;

  // One transaction
  String get entryRemoved;
  String get notTransaction;

  // What the app reads, keeps and sends, and the consent before it does
  String get privacyPolicy;

  /// In the language itself, over words that are shown in English instead.
  String get inEnglish;
  String get consentTitle;

  /// Everything that has to be known before payment alerts are read, in order.
  List<String> get alertsDisclosure;
  String get agree;
  String get privacyNewsTitle;
  String get privacyNewsBody;

  /// Reading isn't stopped by an update, so it says so.
  String get alertsStillRead;
  String get privacyNewsSarvam;
  String get privacyNewsReadBack;
  String get keepReading;
  String get turnAlertsOff;
  String get alertsOffNote;
  String get alertsNowOff;
  String get alertsStillOn;
  String get newPrivacy;

  // What a new version says about itself, once
  String newIn(String version);
  String get newShops;
  String get newRefunds;
  String get newMissing;
  String get newPlace;
  String get newFood;
  String get newAdverts;
  String get newDiscard;
  String get newOpening;
  String get gotIt;
  String get refundTitle;
  String get refundDetail;
  String get leaveOut;
  String get whichOrder;
  String takenOff(String category);
  String get isDuplicate;
  String get isMerged;
  String get isPending;
  String get isFailed;
  String get importedByYou;
  String get oneOff;
  String get oneOffCostly;
  String get oneOffDurable;
  String get oneOffChosen;
  String get oneOffNot;
  String get stillSpending;
  String get oneOffOut;
  String get oneOffIn;
  String get oneOrTwoExpenses;
  String get oneOrTwoRefunds;
  String anotherRecord(String amount, String merchant, String day, String? time);
  String get markDuplicate;
  String get leaveRecordOut;
  String get keepBothExpenses;
  String get keepBothRefunds;
  String get refundNeedsPurchase;
  String get keepSeparate;
  String weekTotal(String amount);
  String savedWeekTotal(String amount);
  String get whatFor;
  String get alreadyCounted;
  String get pickedByName;
  String get pickedByRule;
  String get chosenByYou;
  String always(String merchant);
  String get alwaysNote;
  String get saveCategory;
  String savedIn(String category);

  // More on Today
  String filesWaiting(int count);
  String get filesWaitingNote;
  String checkEntries(int count);
  String afterRefund(String amount);

  // The question about a payment, and the widgets
  String whatWas(String amount);
  String get askPrivate;
  String get askType;
  String askAlways(String category);
  String get askUnsure;
  String get askNotSaved;
  String get askWaiting;
  String get askWaitingBody;
  String get amountHidden;
  String asideThisWeek(String amount);
  String get widgetNoGoal;
  String get askTitle;
  String get askDetail;
  String get widgetsTitle;
  String get widgetsDetail;
  String get widgetsAmounts;
  String get widgetsAmountsDetail;
  String get widgetToday;
  String get widgetSavings;
  String get widgetQuick;
  String get widgetsByHand;

  String categoryName(Category category) => categories[category.index];

  /// Payment apps keep their own names.
  String platform(PaymentPlatform platform) => switch (platform) {
    PaymentPlatform.otherUpi => otherUpi,
    PaymentPlatform.card => card,
    PaymentPlatform.cash => cash,
    PaymentPlatform.bankTransfer => bankTransfer,
    PaymentPlatform.other => otherWay,
    PaymentPlatform.unknown => unknownWay,
    _ => platform.label,
  };

  /// What an entry says about how it was paid.
  String paidVia(String way) => '$paidViaLabel: $way';

  /// Such as "5 Dec".
  String shortDate(IstDay day) => day.shortIn(dates);
  String dayLabel(IstDay day) => day.labelIn(dates);
  String periodLabel(Period period) => period.labelIn(dates);
}

class _English extends Strings {
  const _English();

  @override
  AppLanguage get language => AppLanguage.english;
  @override
  DateNames get dates => DateNames.english;

  @override
  String get conflictSummary => 'details disagree, excluded from spending';
  @override
  String get shakySummary => 'not read clearly, not counted yet';
  @override
  String get shakyTitle => 'Did we get this right?';
  @override
  String get shakyHelp =>
      'Part of this wasn’t clear, so it isn’t counted. Check the amount and the day.';
  @override
  String get shakyRight => 'Yes, count it';
  @override
  String get shakyFix => 'Change it';
  @override
  String get shakyRemove => 'Remove it';
  @override
  String get unclearType => 'choose a type, excluded from spending';
  @override
  String get transaction => 'Transaction';
  @override
  String get partyUnknown => 'Name unavailable';
  @override
  String get chooseType => 'What happened?';
  @override
  String get changeType => 'Change transaction type';
  @override
  String get typeHelp => 'Check your payment app. Only a purchase adds to spending.';
  @override
  String get conflictHelp =>
      'The details disagree. Check the amount and reference in your payment app. Choose only what you can confirm.';
  @override
  String get receivedMoney => 'Money received';
  @override
  String get transferMoney => 'Outgoing transfer or repayment';
  @override
  String get purchase => 'Purchase';
  @override
  String get outgoing => 'Outgoing';
  @override
  String get refundType => 'Refund';
  @override
  String get notSpent => 'Excluded from spending';
  @override
  String get gotMoney => 'I received money';
  @override
  String get sentMoney => 'Transfer or repayment (not spending)';
  @override
  String get bought => 'It was a purchase';
  @override
  String get wentThrough => 'Did this go through?';
  @override
  String get checkStatus => 'Check the status in your payment app.';
  @override
  String get succeeded => 'Yes, it went through';
  @override
  String get didFail => 'It failed';
  @override
  String get later => 'Decide later';
  @override
  String get typeSaved => 'Saved. Your total is up to date.';
  @override
  String get paymentRef => 'Reference';
  @override
  String get fromAlert => 'From a payment alert';
  @override
  String get fromScreenshot => 'Read from a screenshot';
  @override
  String get edit => 'Edit';
  @override
  String get recordedAs => 'Recorded as';
  @override
  String get fromVoice => 'From a voice recap';
  @override
  String get fromStatement => 'Read from a statement';
  @override
  String get fromMessage => 'Read from a message';
  @override
  String reportedBy(String name) => 'Reported by $name';

  @override
  String get androidBackup =>
      'PaisaPilot requests exclusion from Android backups and device transfers.';
  @override
  String get iosBackup =>
      'PaisaPilot requests exclusion from iPhone backups. This protection hasn’t been verified on iOS.';
  @override
  String get yourData => 'Your data';
  @override
  String get assistantConsent =>
      'Nothing from your ledger, files or voice is sent until you see it and tap Send once. A category or a plan uses only what you pick from a list. A question about your spending uses rounded shares. A screenshot or recording goes with every name and amount in it. Comparing payments or reading a list aloud sends names and amounts, which can come from payment alerts. The text of an alert is never sent. How long Sarvam keeps what it receives, and whether it may train its models on it, depends on its rules and the settings of the Sarvam account.';
  @override
  String get assistantOff =>
      'Offline. This version has no gateway address, so it can’t contact Sarvam. Everything else '
      'works without it.';
  @override
  String assistantNotSetUp(String host) =>
      'Not set up. You need an access code for $host. Everything else works without it.';
  @override
  String get assistantSwitchedOff => 'Connected, but switched off. Nothing is sent.';
  @override
  String get assistantUnchecked => 'On. Not checked since the app opened.';
  @override
  String get assistantWorking => 'Connected. The gateway answered last time.';
  @override
  String assistantTrouble(AiProblem problem) => 'Problem: ${assistantProblem(problem)}';
  @override
  String assistantProblem(AiProblem problem) => problem.text;
  @override
  String get connect => 'Connect Sarvam';
  @override
  String get checkAndConnect => 'Check and connect';
  @override
  String get checkConnection => 'Check connection';
  @override
  String get checkingGateway => 'Checking. This can take a minute if the gateway was asleep.';
  @override
  String get codeLabel => 'Access code';
  @override
  String codeDetail(String host) =>
      'Enter the code from whoever runs the gateway. It’s sent to $host once, to check it. Nothing '
      'else is sent, and the assistant stays off until you switch it on.';
  @override
  String get codeKeptOnDevice =>
      'The code is kept in this phone’s secure storage. Anyone who has it can use the gateway’s '
      'Sarvam credits, so don’t share it.';
  @override
  String get codeKeptInPage => 'The code is forgotten when you close this page.';
  @override
  String get disconnect => 'Disconnect';
  @override
  String get disconnectTitle => 'Disconnect Sarvam?';
  @override
  String get disconnectDetail =>
      'This switches the assistant off and deletes the access code from this device. To connect '
      'again you’ll need to enter a code.';
  @override
  String get keepConnected => 'Keep connected';
  @override
  String get aiTitle => 'How should Sarvam help?';
  @override
  String get aiBody =>
      'Sarvam can read payment screenshots, write down what you say you spent, and suggest a category or ways to spend less. It’s optional, and you can change this any time in Settings.';
  @override
  String get aiPromise =>
      'Whichever you choose, nothing from your ledger, files or voice is sent until you see it and tap Send once. A category or a plan uses only what you pick from a list. A question about your spending uses rounded shares. A screenshot or recording goes with every name and amount in it. Comparing payments or reading a list aloud sends names and amounts, which can come from payment alerts. The text of an alert is never sent. How long Sarvam keeps what it receives, and whether it may train its models on it, depends on its rules and the settings of the Sarvam account.';
  @override
  String get trialTitle => 'Try it free';
  @override
  String trialDetail(String host) =>
      'Up to 10 requests, paid for by PaisaPilot. They go through our server at $host. No account needed.';
  @override
  String trialLeft(int left) => '$left of 10 free requests left.';
  @override
  String get trialUnchecked =>
      'Your free trial is saved. We haven’t checked how many requests are left.';
  @override
  String get trialCheck => 'See what’s left';
  @override
  String get trialOver =>
      'Your free trial is over. Use your own Sarvam key, or stay offline. The built-in guide still works.';
  @override
  String get trialOverOffline => 'Your free trial is over. The built-in guide still works.';
  @override
  String get trialStart => 'Start a free trial';
  @override
  String trialAsks(String host) =>
      'This asks $host for a trial pass, once. Nothing about you, your phone or your ledger is sent, and Sarvam isn’t contacted.';
  @override
  String get trialLimits =>
      'A request can count even if no answer comes back. The trial covers today and the next 30 calendar days in India. Our shared budget may run out sooner. In a trial, opening a page that can send something wakes our server, with nothing about you in that request.';
  @override
  String get trialGet => 'Get 10 free requests';
  @override
  String get keyTitle => 'Use my own Sarvam key';
  @override
  String get keyDetail =>
      'Messages go straight from this phone to Sarvam, not through us. Sarvam charges your account.';
  @override
  String get keySaved =>
      'Your key is saved on this phone. It hasn’t been tried since the app opened.';
  @override
  String get keyWorking => 'Your key is saved on this phone. It worked last time.';
  @override
  String get keySource =>
      'Create an API key in your dashboard at indus.sarvam.ai and paste it here.';
  @override
  String get keyKept =>
      'It’s kept in this phone’s secure storage and sent only to api.sarvam.ai, with messages you approve. We never receive it.';
  @override
  String get keyUntested =>
      'Saving it sends nothing, so we can’t tell yet if it works. Your first approved message will show that.';
  @override
  String get keyCaution =>
      'Sarvam can’t limit spending for one key. Use a separate key for this app, so you can delete it in the dashboard if you lose this phone.';
  @override
  String get keyLabel => 'Sarvam API key';
  @override
  String get keySave => 'Save key';
  @override
  String get keyErase => 'Erase key';
  @override
  String get keyEraseTitle => 'Erase your Sarvam key?';
  @override
  String get keyEraseDetail =>
      'This deletes the key from this phone and stops using it. The key still exists in your Sarvam dashboard until you delete it there.';
  @override
  String get keyKeep => 'Keep key';
  @override
  String get offlineMode => 'Stay offline';
  @override
  String get offlineModeDetail =>
      'Nothing is sent. Any saved key, pass or code stays on this phone. Your ledger and built-in guide still work.';
  @override
  String get aiContinue => 'Continue';
  @override
  String get cancel => 'Cancel';
  @override
  String get assistant => 'Sarvam assistant';
  @override
  String get backupFailed =>
      'We couldn’t confirm iPhone backup exclusion. Ledger access is paused. Try again.';
  @override
  String get openDetail => 'Check storage and try opening it again.';
  @override
  String get openFailed => 'Your ledger didn’t open';
  @override
  String get lockedBody =>
      'The key for this ledger is missing or has changed, possibly after a restore. We can’t recover the key. We won’t erase the ledger unless you ask.';
  @override
  String get lockedTitle => 'We can’t open your ledger';
  @override
  String get eraseAgain => 'Erase and start again';
  @override
  String get checking => 'Checking alert settings…';
  @override
  String get manualWarning =>
      'Manual entry stops reading alerts from every app. Apps marked manual only stay in Paid via. Remove notification access separately in Android Settings.';
  @override
  String get keepAlerts => 'Continue without confirming alerts are off';
  @override
  String get manualFailed =>
      'Couldn’t confirm that alerts stopped. Retry or continue knowing alerts may still be recorded.';
  @override
  String get captureFailed =>
      'Couldn’t confirm that capture stopped. Your ledger was kept. Alerts may still be active.';
  @override
  String get eraseFailed =>
      'Ledger erase failed. Some data may already be gone. Retry erase or reopen to check what remains.';
  @override
  String get eraseAndroid =>
      'Payment alerts will be disabled. Remove notification access separately in Android Settings.';
  @override
  String get eraseDetail =>
      'This deletes the ledger, goal, plan, remembered shops and settings on this phone, and any Sarvam key, trial pass or access code. This can’t be undone. Messages already sent to Sarvam can’t be recalled.';
  @override
  String get keep => 'Keep my data';
  @override
  String get eraseTitle => 'Erase everything?';
  @override
  String get erase => 'Erase everything';
  @override
  String get invalidGoal =>
      'Couldn’t read the saved goal. Set a new one to replace it. Your entries are unaffected.';
  @override
  String get retry => 'Try again';
  @override
  String get undo => 'Undo';

  @override
  String get back => 'Back';
  @override
  String get saveFailed =>
      'We couldn’t save that on this phone, so nothing was changed. Check storage and try again.';
  @override
  String get savedNotSwitched =>
      'That is saved on this phone, but we couldn’t switch to it. Check storage, then choose it again.';

  @override
  String get chooseLanguage => 'Choose a language';
  @override
  String get languageCoverage =>
      'Hindi covers most of the app. The other languages cover the everyday screens. '
      'In those, Save, reading files, Sarvam and Settings stay in English, and so do messages about access, your Sarvam key and erasing. '
      'Nobody who reads these languages has checked the words yet.';

  @override
  String step(int number, int total) => '$number of $total';
  @override
  String startedOver({required bool alerts}) =>
      'Everything was erased from this phone.'
      '${alerts ? ' Payment alerts are off. Remove notification access separately in Android Settings.' : ''}';
  @override
  String get welcomeFirst => 'Your spending';
  @override
  String get welcomeSecond => 'stays yours.';
  @override
  String get welcomeBody =>
      'See where your money goes, check anything unclear and plan what you could save.';
  @override
  String get sampleLedger => 'Sample ledger';
  @override
  String get sampleDate => '22 Nov';
  @override
  String get sampleTotal => 'Spent that day';
  @override
  String get sampleNote => 'A made-up example. Your own ledger starts empty.';
  @override
  String get localTitle => 'Your ledger is encrypted';
  @override
  String get localBody =>
      'It’s encrypted here, with no account, bank login or tracking. We don’t have a copy, so we '
      'can’t recover it if you lose this phone.';
  @override
  String get offlineTitle => 'It works offline';
  @override
  String get offlineBody => 'Adding expenses and working out totals never needs the internet.';
  @override
  String get approvalTitle => 'You approve each assistant message';
  @override
  String get approvalBody =>
      'The optional Sarvam assistant is off. If you turn it on, each message, screenshot or '
      'recording is sent only after you see it and tap Send once.';
  @override
  String get getStarted => 'Get started';

  @override
  String get captureTitle => 'How will you add expenses?';
  @override
  String get captureBody => 'You can always add an expense by hand, whatever you choose here.';
  @override
  String get manualTitle => 'Manual entry';
  @override
  String get manualBody => 'Type the amount and the shop. It needs no permission.';
  @override
  String get manualApps =>
      'Paid via lists the UPI apps found on this phone, including bank apps that open UPI links.';
  @override
  String get useManual => 'Use manual entry';
  @override
  String get manualOnly =>
      'You add them yourself. iPhone doesn’t let apps read alerts from other apps, so PaisaPilot '
      'can’t add payments for you.';
  @override
  String get optional => 'Optional';
  @override
  String get alertsBody =>
      'PaisaPilot can read payment alerts from the apps you choose and add them for you. '
      'Reading happens on this phone.';
  @override
  String get alertsDecision =>
      'Nothing is read until you agree here and allow it in Android’s settings.';
  @override
  String get setUpAlerts => 'Set up payment alerts';
  @override
  String get changeLater => 'You can change this any time in Settings.';
  @override
  String get continueWithAlerts => 'Continue';
  @override
  String get continueManually => 'Continue with manual entry';

  @override
  String get setGoal => 'Set a savings goal';
  @override
  String get goalOffer => 'Optional. Keep one target in view.';
  @override
  String get goalBody =>
      'Optional. PaisaPilot keeps the target in view on Today. It doesn’t move money. Progress counts only what you say you’ve put aside.';
  @override
  String get goalName => 'What are you saving for?';
  @override
  String get goalNameError => 'Enter a short name';
  @override
  String get goalAmount => 'Target in rupees';
  @override
  String get goalAmountError => 'Enter an amount like 12000, up to ₹1 crore';
  @override
  String get saveGoal => 'Save goal';
  @override
  String get skipGoal => 'Skip for now';
  @override
  String get editGoal => 'Your savings goal';
  @override
  String get removeGoal => 'Remove goal';
  @override
  String get goalSaved => 'Goal saved.';
  @override
  String get goalRemoved => 'Goal removed.';
  @override
  String goalTarget(String amount) => '$amount target. Nothing put aside yet.';
  @override
  String goalProgress(String saved, String target) => '$saved of $target put aside';
  @override
  String goalReached(String saved, String target) => 'Target reached: $saved of $target put aside';
  @override
  String get asideAmount => 'Rupees you’ve put aside';
  @override
  String get addAside => 'Add to goal';
  @override
  String asideAdded(String amount) => '$amount added to your goal.';
  @override
  String takeBackAside(String amount, String date) => 'Take back $amount from $date';
  @override
  String get takeOutAside => 'I took some out';
  @override
  String asideTakenOut(String amount) => '$amount taken out of your goal.';
  @override
  String asideTooMuch(String amount) => 'That’s more than you’ve put aside. You have $amount.';
  @override
  String asideTakenBack(String amount) => '$amount taken back.';

  @override
  String get upiAppsTitle => 'Your UPI apps';
  @override
  String get upiAppsChecking => 'Looking for UPI apps…';
  @override
  String get upiAppsNone => 'No UPI apps found. You can still add payments yourself.';
  @override
  String get upiAppsUnavailable =>
      'We couldn’t check which UPI apps are installed. Anything you picked is still here.';
  @override
  String get upiAppsUnsupported =>
      'PaisaPilot can’t see which payment apps are on this phone. Choose Paid via when you add an '
      'expense.';
  @override
  String get upiAppsPrivacy =>
      'We only ask Android which apps can open a UPI payment link. PaisaPilot never opens them or '
      'pays for you, and the list stays on this phone.';
  @override
  String get appReadsAlerts => 'PaisaPilot can read its payment alerts, if you allow it.';
  @override
  String get appAlertsUnknown => 'We can’t tell right now if its alerts are being read.';
  @override
  String get appManualOnly => 'Manual only. You add these payments yourself.';
  @override
  String get appMissing => 'Not found on this phone. Turn it off to remove it.';
  @override
  String bankConsentTitle(String app) => 'Read payment alerts from $app?';
  @override
  String get bankConsentBody =>
      'Bank apps also send balances, passwords and offers. PaisaPilot looks at each notification '
      'from this app on this phone, keeps the shop, amount, time and reference of a payment, and '
      'drops the rest. Nothing is sent unless you approve it. This turns on only this app. We’ve '
      'only tested made-up alerts, so check what gets recorded.';
  @override
  String bankConsentAllow(String app) => 'Allow for $app';
  @override
  String get notNow => 'Not now';

  @override
  String get alertsTitle => 'Payment alerts';
  @override
  String get alertStalled =>
      'An alert couldn’t be saved. Check storage and add missing payments by hand.';
  @override
  String get alertsUnsaved => 'Some alerts haven’t been saved. Retrying briefly.';
  @override
  String get alertsOff => 'Off. You add expenses yourself.';
  @override
  String get alertsDenied => 'Off. PaisaPilot doesn’t have notification access.';
  @override
  String get alertsPaused =>
      'Paused. Alerts that arrive now won’t be recorded, even after you resume.';
  @override
  String get alertsConnecting =>
      'Waiting for Android to connect. If this doesn’t change, turn access off and on again.';
  @override
  String alertsOn(String apps) => 'On for $apps.';
  @override
  String get alertsUnavailable =>
      'Payment alert status is unknown. Alerts may still be recorded. You can add expenses by hand.';
  @override
  String get retryAlerts => 'Retry payment alerts';
  @override
  String get remindTitle => 'Evening reminder';
  @override
  String get remindDetail =>
      'Asks once a day whether a payment is missing. Tap it to say or type what you spent.';
  @override
  String remindAt(String time) => 'Every day at about $time';
  @override
  String get remindChange => 'Change time';
  @override
  String get remindBlocked => 'Allow notifications for PaisaPilot in the phone’s settings first.';
  @override
  String get tileTitle => 'Quick Settings tile';
  @override
  String get tileDetail =>
      'Open the recorder from the top of any screen. Nothing is recorded until you tap Start.';
  @override
  String get tileAdd => 'Add the tile';
  @override
  String get tileAdded => 'The tile is in Quick Settings.';
  @override
  String get tileByHand => 'Pull down Quick Settings, choose Edit, and drag “Add by voice” in.';
  @override
  String get findMissing => 'Find missing payments';
  @override
  String get fullStatement => 'Full statement';
  @override
  String recentDays(int days) => 'Last $days days';
  @override
  String get staleMatches => 'The ledger changed. Check the refreshed matches before adding.';
  @override
  String get checkStatementRow => 'Check this row in Full statement.';
  @override
  String get rowRepeated => 'Repeated in this statement';
  @override
  String recoveryCounts(int gaps, int same, int check, int skipped) =>
      '$gaps possibly missing · $same matched · $check to check · $skipped failed or pending';
  @override
  String get recordedSources => 'Already recorded';
  @override
  String get possibleGaps => 'Possible gaps';
  @override
  String get recoveryHelp =>
      'Only new settled merchant debits can be added here. Check other rows in Full statement.';
  @override
  String get coverageTitle => 'Recorded today';
  @override
  String get coverageNone => 'No payments recorded today yet.';
  @override
  String get coverageHeld => 'Waiting in Review';
  @override
  String get checkBalance => 'Check bank balance';
  @override
  String get balanceLeavesOut =>
      'Cash and card payments aren’t part of this, and nothing is added for you.';
  @override
  String get balanceDetail =>
      'Type the balance your bank shows now. PaisaPilot compares it with the last one. It stays on this device.';
  @override
  String get balanceNow => 'Balance now';
  @override
  String get balanceUnclear => 'Enter an amount such as 12,450';
  @override
  String get balanceSay => 'Say it';
  @override
  String get balanceSave => 'Save balance';
  @override
  String get balancesForget => 'Forget balances';
  @override
  String get balancesForgotten => 'Balances forgotten.';
  @override
  String coverageTally(int count, String total) =>
      '$count ${count == 1 ? 'payment' : 'payments'} · $total';
  @override
  String balanceFirst(String balance) =>
      'Balance noted: $balance. Check again later to see what is missing.';
  @override
  String balanceGap(String amount, String since) => '$amount isn’t explained since $since';
  @override
  String balanceMore(String amount, String since) =>
      '$amount more came in than was recorded since $since';
  @override
  String balanceFits(String since) => 'Everything since $since is explained';
  @override
  String sourceName(EntrySource source) => switch (source) {
    EntrySource.alert => 'Payment alerts',
    EntrySource.screenshot => 'Screenshots',
    EntrySource.voice => 'Voice',
    EntrySource.manual => 'Added by you',
    EntrySource.statement => 'Statements',
    EntrySource.message => 'Messages',
    EntrySource.import => 'Imported',
  };
  @override
  String get alertsNotRunning => 'Payment alerts are off. Add missed payments by hand.';
  @override
  String lastAlert(String when) => 'Last payment alert recorded: $when.';
  @override
  String unreadAlerts(int count) => count == 1
      ? '1 payment alert couldn’t be read. Add it by hand.'
      : '$count payment alerts couldn’t be read. Add them by hand.';
  @override
  String droppedAlerts(int count) =>
      '${count == 1 ? '1 alert that may be a payment was' : '$count alerts that may be payments were'} '
      'lost. Check for missing payments.';
  @override
  String get chooseApps =>
      'Turn on an app above to have its alerts read. We’ve only tested made-up alerts so far, so '
      'check what gets recorded.';
  @override
  String get pause => 'Pause';
  @override
  String get broadAccess =>
      'Android’s notification access is broad. It lets PaisaPilot see notifications from every app on this phone, even while it’s closed. We check which app sent each one, and only read those from the apps you choose. We keep the shop, amount, time and reference in your ledger on this phone. The notification text is never saved to storage or sent. If you ask Sarvam about your payments, those details can be sent, only after you see them and tap Send once.';
  @override
  String get openAccess => 'Open notification access settings';
  @override
  String get changeAccess => 'Change or remove access';
  @override
  String get accessHint => 'We couldn’t open it. Look for “notification access” in Settings.';
  @override
  String get restrictedHint =>
      'Android can block this for an app installed from a file, and call it a restricted setting. '
      'To allow it, open Settings, Apps, PaisaPilot, then the three-dot menu, and tap “Allow '
      'restricted settings”. That choice may appear only after Android has blocked you once. Do '
      'this only if you trust where you got PaisaPilot.';
  @override
  String get queueNote =>
      'While PaisaPilot is closed, up to 50 alerts, including their text, can wait in this phone’s '
      'memory for up to 24 hours. They’re never saved to storage, so they’re lost if Android stops '
      'the app. Lost alerts that may be payments are counted here, without their text. Pausing or losing '
      'access clears the queue. After a restart or disconnect we only read new alerts. Add missed '
      'payments by hand.';
  @override
  String earlierDropped(int count) =>
      'An earlier version counted $count dropped ${count == 1 ? 'alert' : 'alerts'}. It also counted '
      'offers and other alerts with an amount in them, so a payment may not be missing. Compare '
      'with your bank or payment app if you’re unsure.';
  @override
  String hiddenAlerts(int count) =>
      'Android hid the text of $count ${count == 1 ? 'alert' : 'alerts'} from PaisaPilot. It does that with '
      'one-time codes, and sometimes takes a payment for one. Compare with your bank or payment app.';
  @override
  String get clearDropped => 'I’ve checked. Clear the count';

  @override
  String get today => 'Today';
  @override
  String get transactions => 'Transactions';
  @override
  String get save => 'Save';
  @override
  String get settings => 'Settings';
  @override
  String get recordedSpend => 'Recorded spend';
  @override
  String get week => 'Week';
  @override
  String get month => 'Month';
  @override
  String get addExpense => 'Add expense';
  @override
  String get addScreenshot => 'Add from screenshot';
  @override
  String get addFile => 'Add from PDF, CSV or Excel';
  @override
  String get addMessage => 'Add from a message';
  @override
  String get addVoice => 'Add by voice';
  @override
  String get emptyTitle => 'No expenses recorded yet';
  @override
  String get emptyBody => 'Add your first one, even a ₹20 chai, and your week starts here.';
  @override
  String get recent => 'Recent transactions';
  @override
  String get viewAll => 'View all';

  @override
  String get insights => 'Insights';
  @override
  String get insightsEmptyTitle => 'See where your money goes';
  @override
  String get insightsEmptyBody =>
      'Add an expense or a bank statement. This page then shows your spending by payment app, by '
      'category and over time.';
  @override
  String get nothingInPeriod => 'No spending was recorded here.';
  @override
  String get askMoney => 'Ask your money';
  @override
  String get askMoneyDetail =>
      'Where to start, what went up and what keeps coming back, from your own payments.';
  @override
  String get earlierPeriod => 'Earlier';
  @override
  String get laterPeriod => 'Later';
  @override
  String get byApp => 'By payment app';
  @override
  String get byCategory => 'By category';
  @override
  String get topPlaces => 'Where most of it went';
  @override
  String get notKnown => 'Not known';
  @override
  String get nameTheApp =>
      'Statements rarely say which app you used. To add it, tap Not known, open a payment and tap '
      'Edit. You can set Paid via for all payments from the same file at once.';
  @override
  String get workedOutHere => 'Worked out on this device, from what PaisaPilot has recorded.';
  @override
  String soFar(String period) => '$period, so far';
  @override
  String payments(int count) => count == 1 ? '1 payment' : '$count payments';
  @override
  String comparedWith(String amount, int way, String before, {required bool sameDays}) {
    final when = sameDays ? 'in the same days of $before' : 'in $before';
    return way == 0 ? 'As much as $when' : '$amount ${way > 0 ? 'more' : 'less'} than $when';
  }

  @override
  String get howTotal => 'How this total was worked out';
  @override
  String get notInTotal => 'Not in this total';
  @override
  String smallRepeats(String shop, int count, String limit, String amount) =>
      '$count payments of $limit or less at $shop came to $amount.';
  @override
  String grewMost(String category, String amount) => '$category grew the most, by $amount.';
  @override
  String waitingNotCounted(int count) => count == 1
      ? '1 entry waits in Review and isn’t counted.'
      : '$count entries wait in Review and aren’t counted.';

  @override
  List<String> get categories => const [
    'Food',
    'Travel',
    'Groceries',
    'Shopping',
    'Bills',
    'Health',
    'Education',
    'Entertainment',
    'Other',
    'Uncategorised',
  ];
  @override
  String get otherUpi => 'Other UPI';
  @override
  String get card => 'Card';
  @override
  String get cash => 'Cash';
  @override
  String get bankTransfer => 'Bank transfer';
  @override
  String get otherWay => 'Other';
  @override
  String get unknownWay => 'Unknown';
  @override
  String get paidViaLabel => 'Paid via';
  @override
  String get anotherApp => 'Another app';
  @override
  String paidVia(String way) => 'Paid via $way';

  @override
  String get newExpense => 'New expense';
  @override
  String get amountInRupees => 'Amount in rupees';
  @override
  String get amountError => 'Enter an amount like 250 or 99.50';
  @override
  String get whereSpent => 'Where did you spend it?';
  @override
  String get whereError => 'Enter a shop or a note';
  @override
  String get category => 'Category';
  @override
  String get saveExpense => 'Save expense';
  @override
  String added(String amount) => 'Added $amount.';
  @override
  String optionalLabel(String label) => '$label (optional)';
  @override
  String get editTitle => 'Edit transaction';
  @override
  String get name => 'Name';
  @override
  String get nameError => 'Enter a name';
  @override
  String alsoForOthers(int count) =>
      '${count == 1 ? 'Also use it for the 1 other payment' : 'Also use it for the $count other payments'} added with this one';
  @override
  String get alsoForOthersNote => 'Only those that don’t say how they were paid.';
  @override
  String get fixedByAlert => 'The amount and day come from the payment alert, so they stay.';
  @override
  String get fixedByRecords => 'The amount and day come from more than one record, so they stay.';
  @override
  String get saveChanges => 'Save changes';

  @override
  String get review => 'Review';
  @override
  String get nothingToCheck => 'Nothing to check';
  @override
  String get allIncluded => 'Your total includes every payment we could read.';
  @override
  String get onlyYou => 'Only you can settle these. Leave any of them for later.';
  @override
  String get searchHint => 'Search merchant or amount';
  @override
  String get all => 'All';
  @override
  String get expenses => 'Expenses';
  @override
  String get refunds => 'Refunds';
  @override
  String get noMatches => 'No matching transactions';
  @override
  String get clearSearch => 'Clear search and filters';
  @override
  String get whenPaid => 'Date';
  @override
  String get chooseDates => 'Choose dates';
  @override
  String get resetFilters => 'Reset filters';
  @override
  String cameBack(String amount) =>
      '$amount came back for other payments, so these parts add up to more than the total.';
  @override
  String spent(String amount) => '$amount spent';
  @override
  String get recorded => 'Recorded';
  @override
  String get samePayment => 'Same payment';
  @override
  String get duplicate => 'Duplicate';
  @override
  String get pending => 'Pending';
  @override
  String get failed => 'Failed';
  @override
  String get needsCategory => 'counted, needs a category';
  @override
  String get maybeDuplicate => 'possible duplicate, not counted';
  @override
  String get maybeFailed => 'may not have gone through, not counted';
  @override
  String get refundAlone => 'refund without a purchase, not counted';

  @override
  String get entryRemoved => 'This entry was removed.';
  @override
  String get notTransaction => 'Not a transaction';
  @override
  String newIn(String version) => 'New in v$version';
  @override
  String get newShops =>
      'A bank debit to a clearly named business, such as a garage, pharmacy or grocery shop, now counts as spending without asking. A debit to a person’s name still asks. Earlier totals can go up.';
  @override
  String get newRefunds =>
      'A refund is now matched to its purchase, and a payment that was reported twice counts once. A day with more refunded than spent shows a minus total. Earlier totals can go down.';
  @override
  String get newMissing =>
      'After you open a bank statement, you can now look for payments from the last 7 or 30 days that your ledger doesn’t have. You choose what to add, and one undo takes it back.';
  @override
  String get newPlace =>
      'You can now say where you spent a payment that was read for you. It’s optional, and the name is offered again next time.';
  @override
  String get newFood =>
      'More food places get their category by themselves. If you always use a category for a shop, its bank debits now count without asking. Earlier totals can go up.';
  @override
  String get newAdverts => 'Adverts for vouchers and rewards are no longer recorded as payments.';
  @override
  String get newDiscard =>
      'If an alert in Review was never a payment, open it and tap “$notTransaction”. You can undo it.';
  @override
  String get newOpening =>
      'The app now opens with its logo on the full screen for about a second. If animations are off on your phone, it opens straight away.';
  @override
  String get gotIt => 'Got it';

  @override
  String get privacyPolicy => 'Privacy policy';
  @override
  String get inEnglish => 'This page is in English.';
  @override
  String get consentTitle => 'Let PaisaPilot read payment alerts?';
  @override
  List<String> get alertsDisclosure => const [
    'PaisaPilot collects payment details from the notifications of the apps you turn on, so that it can add your payments for you. It does this even when the app is closed or not in use.',
    'Android’s notification access is broad. It passes the notifications of every app on this phone to PaisaPilot. PaisaPilot first checks which app sent one, and ignores it unless you turned that app on.',
    'It keeps the shop or person, amount, time, reference and payment app in your encrypted ledger on this phone. The text of a notification is never saved to storage or sent. While the app is closed, up to 50 alerts can wait in the phone’s memory for up to 24 hours.',
    'Reading alerts shares nothing. If you turn on Sarvam and ask it about your payments, details that came from alerts, such as a name and an amount, can be sent to it. You see them first, and they go only when you tap Send once.',
    'You can say no and add payments yourself. You can also turn this off at any time in Settings.',
  ];
  @override
  String get agree => 'Agree and continue';
  @override
  String get privacyNewsTitle => 'How PaisaPilot uses your data';
  @override
  String get privacyNewsBody =>
      'We’ve made this clearer. The update turned nothing on, and your ledger is as you left it.';
  @override
  String get alertsStillRead =>
      'PaisaPilot is still reading alerts from the apps you turned on before. That goes on until you answer here.';
  @override
  String get privacyNewsSarvam =>
      'Sarvam gets only what you see and send. We used to say it keeps files for 45 days. That is the default on its page about screenshots and PDFs. Another of its pages says data is kept with no end date until the account’s owner sets a period. Its privacy policy says it trains its models on what it receives unless the account opts out. For the free trial the account is ours, and we haven’t confirmed those settings, so we can’t promise when Sarvam deletes something or that it won’t train on it.';
  @override
  String get privacyNewsReadBack =>
      'Having Sarvam read your list aloud is now off until you turn it on for a recording.';
  @override
  String get keepReading => 'Agree and keep reading alerts';
  @override
  String get turnAlertsOff => 'Turn alerts off';
  @override
  String get alertsOffNote =>
      'Turning alerts off stops the reading at once and keeps your entries. To take back Android’s access too, open PaisaPilot’s Settings and tap “$changeAccess”.';
  @override
  String get alertsNowOff => 'Payment alerts are off.';
  @override
  String get alertsStillOn => 'We couldn’t confirm that alerts are off. Try again.';
  @override
  String get newPrivacy =>
      'A privacy policy in Settings says what the app reads, keeps and sends. You can read it offline.';
  @override
  String get refundTitle => 'We couldn’t match this refund';
  @override
  String get refundDetail =>
      'We couldn’t identify one earlier purchase that covers this refund. Check the purchase and reference. Your total hasn’t changed.';
  @override
  String get whichOrder => 'Which order was this for?';
  @override
  String get leaveOut => 'Leave it out';
  @override
  String takenOff(String category) => 'Taken off your spending in $category.';
  @override
  String get isDuplicate => 'A second record of a payment that is already counted.';
  @override
  String get isMerged => 'Another record of the same payment. It is counted once.';
  @override
  String get isPending => 'Not counted unless it goes through.';
  @override
  String get isFailed => 'Not counted, because the payment failed.';
  @override
  String get importedByYou => 'Imported by you';
  @override
  String get oneOff => 'One-off purchase';
  @override
  String get oneOffCostly =>
      'Automatically left out of savings ideas because this cost more than three times the usual price here.';
  @override
  String get oneOffDurable =>
      'Automatically left out of savings ideas because this looks like a durable purchase.';
  @override
  String get oneOffChosen => 'You chose to leave this purchase out of savings ideas.';
  @override
  String get oneOffNot => 'This purchase can count towards savings ideas.';
  @override
  String get stillSpending => 'It still counts as spending.';
  @override
  String get oneOffOut => 'Left out of savings ideas.';
  @override
  String get oneOffIn => 'Eligible for savings ideas.';
  @override
  String get oneOrTwoExpenses => 'One expense or two?';
  @override
  String get oneOrTwoRefunds => 'One refund or two?';
  @override
  String anotherRecord(String amount, String merchant, String day, String? time) =>
      'Another record shows $amount at $merchant on $day${time == null ? '' : ' at $time'}. This one isn’t counted until you decide.';
  @override
  String get markDuplicate => 'Mark as duplicate';
  @override
  String get leaveRecordOut => 'Leave this record out.';
  @override
  String get keepBothExpenses => 'Keep both expenses';
  @override
  String get keepBothRefunds => 'Keep both refunds';
  @override
  String get refundNeedsPurchase => 'This refund still needs a matching purchase.';
  @override
  String get keepSeparate => 'Keep this as a separate transaction.';
  @override
  String weekTotal(String amount) => 'Week total $amount';
  @override
  String savedWeekTotal(String amount) => 'Saved. Week total $amount.';
  @override
  String get whatFor => 'What was this for?';
  @override
  String get alreadyCounted => 'It’s already in your total as Uncategorised. Pick what fits.';
  @override
  String get pickedByName => 'Picked on this phone from the name. Change it if it’s wrong.';
  @override
  String get pickedByRule => 'Picked because you asked us to remember it.';
  @override
  String get chosenByYou => 'Chosen by you.';
  @override
  String always(String merchant) => 'Always use this category for $merchant';
  @override
  String get alwaysNote =>
      'Also fills in their other payments, past and new, unless you picked a category yourself. Remembered only on this phone.';
  @override
  String get saveCategory => 'Save category';
  @override
  String savedIn(String category) => 'Saved in $category.';

  @override
  String filesWaiting(int count) => '$count ${count == 1 ? 'file' : 'files'} waiting';
  @override
  String get filesWaitingNote =>
      'Nothing is sent until you approve it. Have them read, or type them in.';
  @override
  String checkEntries(int count) => 'Check $count ${count == 1 ? 'entry' : 'entries'}';
  @override
  String afterRefund(String amount) => 'After $amount refund';

  @override
  String whatWas(String amount) => 'What was $amount for?';
  @override
  String get askPrivate => 'A payment needs your answer';
  @override
  String get askType => 'Type it';
  @override
  String askAlways(String category) => 'Always $category';
  @override
  String get askUnsure => 'That didn’t match a category. Choose one, or tap to see all.';
  @override
  String get askNotSaved => 'Not saved yet. Tap to finish.';
  @override
  String get askWaiting => 'A payment alert is waiting';
  @override
  String get askWaitingBody => 'Open PaisaPilot to save it.';
  @override
  String get amountHidden => 'Amount hidden';
  @override
  String asideThisWeek(String amount) => '$amount put aside this week';
  @override
  String get widgetNoGoal => 'Set a goal in PaisaPilot';
  @override
  String get askTitle => 'Ask about new payments';
  @override
  String get askDetail =>
      'When an alert brings a payment that PaisaPilot can’t sort, a notification asks what it was for. It shows the amount and the shop. The lock screen shows neither, unless your phone is set to show everything there. While PaisaPilot is closed, it only says that an alert is waiting.';
  @override
  String get widgetsTitle => 'Home-screen widgets';
  @override
  String get widgetsDetail =>
      'See today’s spending, your savings goal and what needs checking without opening PaisaPilot.';
  @override
  String get widgetsAmounts => 'Show amounts on widgets';
  @override
  String get widgetsAmountsDetail =>
      'Anyone who can see the home screen can read them. Only the totals shown are kept outside the encrypted ledger, until you turn this off or erase everything.';
  @override
  String get widgetToday => 'Add Today';
  @override
  String get widgetSavings => 'Add Savings';
  @override
  String get widgetQuick => 'Add Quick add';
  @override
  String get widgetsByHand =>
      'Press and hold an empty part of the home screen, choose Widgets, then PaisaPilot.';
}

class _Hindi extends Strings {
  const _Hindi();

  @override
  AppLanguage get language => AppLanguage.hindi;
  @override
  DateNames get dates => const DateNames(
    months: [
      'जनवरी', 'फ़रवरी', 'मार्च', 'अप्रैल', 'मई', 'जून', //
      'जुलाई', 'अगस्त', 'सितंबर', 'अक्टूबर', 'नवंबर', 'दिसंबर',
    ],
    short: [
      'जन॰',
      'फ़र॰',
      'मार्च',
      'अप्रैल',
      'मई',
      'जून',
      'जुल॰',
      'अग॰',
      'सित॰',
      'अक्टू॰',
      'नव॰',
      'दिस॰', //
    ],
    weekdays: ['सोम', 'मंगल', 'बुध', 'गुरु', 'शुक्र', 'शनि', 'रवि'],
  );

  @override
  String get conflictSummary => 'जानकारी अलग है, खर्च में शामिल नहीं';
  @override
  String get shakySummary => 'साफ़ नहीं पढ़ा गया, अभी शामिल नहीं';
  @override
  String get shakyTitle => 'क्या यह सही है?';
  @override
  String get shakyHelp =>
      'इसका कुछ हिस्सा साफ़ नहीं था, इसलिए यह शामिल नहीं है। रकम और दिन जाँच लें।';
  @override
  String get shakyRight => 'हाँ, शामिल करें';
  @override
  String get shakyFix => 'बदलें';
  @override
  String get shakyRemove => 'हटाएँ';
  @override
  String get unclearType => 'प्रकार चुनें, खर्च में शामिल नहीं';
  @override
  String get transaction => 'लेन-देन';
  @override
  String get partyUnknown => 'नाम नहीं मिला';
  @override
  String get chooseType => 'क्या हुआ था?';
  @override
  String get changeType => 'लेन-देन का प्रकार बदलें';
  @override
  String get typeHelp => 'अपने पेमेंट ऐप में जाँचें। सिर्फ़ खरीदारी खर्च में जुड़ती है।';
  @override
  String get conflictHelp =>
      'जानकारी मेल नहीं खाती। पेमेंट ऐप में रकम और रेफ़रेंस जाँचें। वही चुनें जिसकी आप पुष्टि कर सकते हैं।';
  @override
  String get receivedMoney => 'पैसे मिले';
  @override
  String get transferMoney => 'ट्रांसफ़र या पैसे लौटाए';
  @override
  String get purchase => 'खरीदारी';
  @override
  String get outgoing => 'पैसे भेजे';
  @override
  String get refundType => 'रिफ़ंड';
  @override
  String get notSpent => 'खर्च में शामिल नहीं';
  @override
  String get gotMoney => 'मुझे पैसे मिले';
  @override
  String get sentMoney => 'मैंने पैसे भेजे या लौटाए (खर्च नहीं)';
  @override
  String get bought => 'मैंने खरीदारी की';
  @override
  String get wentThrough => 'क्या लेन-देन पूरा हुआ?';
  @override
  String get checkStatus => 'अपने पेमेंट ऐप में स्थिति जाँचें।';
  @override
  String get succeeded => 'हाँ, पूरा हुआ';
  @override
  String get didFail => 'लेन-देन विफल हुआ';
  @override
  String get later => 'बाद में तय करें';
  @override
  String get typeSaved => 'सेव हो गया। कुल खर्च अपडेट हो गया है।';
  @override
  String get paymentRef => 'रेफ़रेंस';
  @override
  String get fromAlert => 'पेमेंट अलर्ट से';
  @override
  String get fromScreenshot => 'स्क्रीनशॉट से पढ़ा गया';
  @override
  String get edit => 'नाम या जानकारी बदलें';
  @override
  String get recordedAs => 'रिकॉर्ड में नाम:';
  @override
  String get fromVoice => 'बोलकर बताया गया';
  @override
  String get fromStatement => 'स्टेटमेंट से पढ़ा गया';
  @override
  String get fromMessage => 'मैसेज से पढ़ा गया';
  @override
  String reportedBy(String name) => '$name से जानकारी मिली';

  @override
  String get androidBackup =>
      'PaisaPilot हिसाब को Android बैकअप और दूसरे डिवाइस पर ट्रांसफ़र से बाहर रखने का अनुरोध करता है।';
  @override
  String get iosBackup =>
      'PaisaPilot हिसाब को iPhone के बैकअप से बाहर रखने का अनुरोध करता है। iOS पर इसकी जाँच अभी बाकी है।';
  @override
  String get yourData => 'आपका डेटा';
  @override
  String get assistantConsent =>
      'जब तक आप देखकर Send once न दबाएँ, आपके हिसाब, फ़ाइलों या आवाज़ में से कुछ नहीं भेजा जाता। कैटेगरी या योजना के लिए सिर्फ़ वही जाता है जो आप सूची से चुनें। खर्च के बारे में सवाल में सिर्फ़ मोटे तौर पर हिस्से जाते हैं। स्क्रीनशॉट या रिकॉर्डिंग अपने सभी नाम और रकम के साथ जाती है। पेमेंट की तुलना करने या सूची बोलकर सुनने पर नाम और रकम जाते हैं, जो पेमेंट अलर्ट से आए हो सकते हैं। अलर्ट का टेक्स्ट कभी नहीं भेजा जाता। Sarvam उसे कितने समय तक रखता है और उससे अपने मॉडल को सिखा सकता है या नहीं, यह उसके नियमों और Sarvam अकाउंट की सेटिंग पर निर्भर है।';
  @override
  String get assistantOff =>
      'ऑफ़लाइन। इस संस्करण में गेटवे का पता नहीं है, इसलिए यह Sarvam से संपर्क नहीं कर सकता। बाकी सभी '
      'सुविधाएँ इसके बिना चलती हैं।';
  @override
  String assistantNotSetUp(String host) =>
      'सेट अप नहीं है। $host के लिए एक्सेस कोड चाहिए। बाकी सभी सुविधाएँ इसके बिना चलती हैं।';
  @override
  String get assistantSwitchedOff => 'कनेक्ट है, पर बंद है। कुछ भी नहीं भेजा जाता।';
  @override
  String get assistantUnchecked => 'चालू है। ऐप खुलने के बाद कनेक्शन की जाँच नहीं हुई।';
  @override
  String get assistantWorking => 'कनेक्ट है। पिछली बार गेटवे से जवाब मिला था।';
  @override
  String assistantTrouble(AiProblem problem) => 'समस्या: ${assistantProblem(problem)}';
  @override
  String assistantProblem(AiProblem problem) => switch (problem) {
    AiProblem.invalidHints => 'सूची से एक या ज़्यादा अलग-अलग शब्द चुनें।',
    AiProblem.offline => 'लगता है कि आप ऑफ़लाइन हैं। कुछ नहीं बदला।',
    AiProblem.notConnected => 'असिस्टेंट कनेक्ट नहीं है।',
    AiProblem.limitReached => 'असिस्टेंट की अभी की सीमा पूरी हो गई है।',
    AiProblem.samplesUsed =>
      'नमूनों का अभी का लाइव बजट खत्म हो गया है। सेव किए हुए उदाहरण अब भी चलते हैं।',
    AiProblem.noAnswer => 'कोई जवाब नहीं आया। हो सकता है कि आपका संदेश पहुँच गया हो।',
    AiProblem.invalidAnswer => 'जवाब हमारी जाँच में सही नहीं निकला, इसलिए उसे छोड़ दिया गया।',
    AiProblem.paused => 'गेटवे अभी अनुरोध नहीं ले रहा है।',
    AiProblem.codeShape =>
      'यह एक्सेस कोड नहीं है। कोड में चार-चार अक्षरों और अंकों के सात समूह होते हैं।',
    AiProblem.codeRefused => 'गेटवे ने एक्सेस कोड स्वीकार नहीं किया। हो सकता है कि उसकी अवधि खत्म हो गई हो या उसे हटा दिया गया हो।',
    AiProblem.codeNotSaved => 'कोड इस डिवाइस पर सुरक्षित नहीं रखा जा सका, इसलिए कनेक्ट नहीं हुआ।',
    AiProblem.codeUnreadable =>
      'सेव किया हुआ एक्सेस कोड पढ़ा नहीं जा सका। डिसकनेक्ट करके उसे फिर से डालें।',
    AiProblem.codeStuck => 'एक्सेस कोड इस डिवाइस से हटाया नहीं जा सका। फिर कोशिश करें।',
    AiProblem.trialUsed => 'आपके 10 मुफ़्त अनुरोध पूरे हो गए हैं।',
    AiProblem.trialEnded => 'यह मुफ़्त ट्रायल खत्म हो गया है।',
    AiProblem.trialClosed => 'अभी कोई मुफ़्त ट्रायल उपलब्ध नहीं है।',
    AiProblem.keyShape => 'यह Sarvam API key नहीं लगती। पूरी key कॉपी करके यहाँ पेस्ट करें।',
    AiProblem.keyRefused =>
      'Sarvam ने आपकी key स्वीकार नहीं की। इसे अपने Sarvam डैशबोर्ड में जाँचें।',
    AiProblem.noCredits => 'आपके Sarvam अकाउंट में क्रेडिट नहीं बचे हैं।',
    AiProblem.keyNotSaved => 'Key इस डिवाइस पर सुरक्षित नहीं रखी जा सकी, इसलिए सेव नहीं हुई।',
    AiProblem.keyUnreadable => 'सेव की हुई key पढ़ी नहीं जा सकी। उसे मिटाकर फिर से डालें।',
    AiProblem.keyStuck => 'Key इस डिवाइस से मिटाई नहीं जा सकी। फिर कोशिश करें।',
    AiProblem.lockedPdf => 'इस PDF में पासवर्ड है। बिना पासवर्ड वाली कॉपी सेव करके उसे शेयर करें।',
    AiProblem.tooLarge =>
      'फ़ाइलें बहुत बड़ी हैं। हर फ़ाइल 5 MB तक और सब मिलाकर 20 MB तक हो सकती हैं।',
    AiProblem.tooManyPages => 'पेज बहुत ज़्यादा हैं। एक बार में 10 तक भेजें।',
    AiProblem.unsupportedFile =>
      'इस तरह की फ़ाइल पढ़ी नहीं जा सकती। PNG या JPEG इमेज, PDF, CSV या Excel फ़ाइल लें।',
    AiProblem.noTable => 'इस फ़ाइल में तारीख और रकम के कॉलम नहीं मिले। स्टेटमेंट फिर से CSV या Excel में डाउनलोड करें, या PDF लें।',
    AiProblem.oldExcel =>
      'यह Excel फ़ाइल यहाँ नहीं खुल सकती। इसे CSV में, या बिना पासवर्ड के .xlsx में सेव करें।',
    AiProblem.unreadable =>
      'Sarvam इसे पढ़ नहीं सका। ज़्यादा साफ़ स्क्रीनशॉट आज़माएँ, या खुद टाइप करें।',
    AiProblem.tooSlow => 'अपलोड में बहुत समय लगा। तेज़ कनेक्शन पर फिर कोशिश करें।',
  };
  @override
  String get connect => 'Sarvam कनेक्ट करें';
  @override
  String get checkAndConnect => 'जाँचें और कनेक्ट करें';
  @override
  String get checkConnection => 'कनेक्शन जाँचें';
  @override
  String get checkingGateway => 'जाँच हो रही है। गेटवे बंद पड़ा हो, तो एक मिनट लग सकता है।';
  @override
  String get codeLabel => 'एक्सेस कोड';
  @override
  String codeDetail(String host) =>
      'गेटवे चलाने वाले से मिला कोड डालें। जाँच के लिए इसे एक बार $host को भेजा जाता है। और कुछ नहीं भेजा '
      'जाता, और जब तक आप चालू न करें, असिस्टेंट बंद रहता है।';
  @override
  String get codeKeptOnDevice =>
      'कोड इस फ़ोन के सुरक्षित स्टोरेज में रखा जाता है। जिसके पास यह कोड होगा, वह गेटवे के Sarvam क्रेडिट '
      'इस्तेमाल कर सकता है, इसलिए इसे किसी को न दें।';
  @override
  String get codeKeptInPage => 'यह पेज बंद करने पर कोड मिट जाता है।';
  @override
  String get disconnect => 'डिसकनेक्ट करें';
  @override
  String get disconnectTitle => 'Sarvam डिसकनेक्ट करें?';
  @override
  String get disconnectDetail =>
      'इससे असिस्टेंट बंद हो जाएगा और एक्सेस कोड इस डिवाइस से मिट जाएगा। फिर कनेक्ट करने के लिए कोड दोबारा '
      'डालना होगा।';
  @override
  String get keepConnected => 'कनेक्ट रहने दें';
  @override
  String get aiTitle => 'Sarvam की मदद कैसे लेंगे?';
  @override
  String get aiBody =>
      'Sarvam पेमेंट के स्क्रीनशॉट पढ़ सकता है, आपका बोला हुआ खर्च लिख सकता है और कैटेगरी या कम खर्च करने के तरीके सुझा सकता है। यह ज़रूरी नहीं है, और इसे सेटिंग में कभी भी बदल सकते हैं।';
  @override
  String get aiPromise =>
      'कुछ भी चुनें, जब तक आप देखकर Send once न दबाएँ, आपके हिसाब, फ़ाइलों या आवाज़ में से कुछ नहीं भेजा जाता। कैटेगरी या योजना के लिए सिर्फ़ वही जाता है जो आप सूची से चुनें। खर्च के बारे में सवाल में सिर्फ़ मोटे तौर पर हिस्से जाते हैं। स्क्रीनशॉट या रिकॉर्डिंग अपने सभी नाम और रकम के साथ जाती है। पेमेंट की तुलना करने या सूची बोलकर सुनने पर नाम और रकम जाते हैं, जो पेमेंट अलर्ट से आए हो सकते हैं। अलर्ट का टेक्स्ट कभी नहीं भेजा जाता। Sarvam उसे कितने समय तक रखता है और उससे अपने मॉडल को सिखा सकता है या नहीं, यह उसके नियमों और Sarvam अकाउंट की सेटिंग पर निर्भर है।';
  @override
  String get trialTitle => 'मुफ़्त आज़माएँ';
  @override
  String trialDetail(String host) =>
      '10 तक अनुरोध, जिनका खर्च PaisaPilot उठाता है। ये $host पर हमारे सर्वर से होकर जाते हैं। अकाउंट नहीं चाहिए।';
  @override
  String trialLeft(int left) => '10 में से $left मुफ़्त अनुरोध बचे हैं।';
  @override
  String get trialUnchecked =>
      'आपका मुफ़्त ट्रायल सेव है। कितने अनुरोध बचे हैं, यह अभी नहीं देखा गया।';
  @override
  String get trialCheck => 'देखें कितने बचे हैं';
  @override
  String get trialOver =>
      'आपका मुफ़्त ट्रायल खत्म हो गया है। अपनी Sarvam key इस्तेमाल करें या ऑफ़लाइन रहें। ऐप की अपनी गाइड चलती रहेगी।';
  @override
  String get trialOverOffline => 'आपका मुफ़्त ट्रायल खत्म हो गया है। ऐप की अपनी गाइड चलती रहेगी।';
  @override
  String get trialStart => 'मुफ़्त ट्रायल शुरू करें';
  @override
  String trialAsks(String host) =>
      'इससे $host से एक बार ट्रायल पास माँगा जाता है। आपके, आपके फ़ोन या आपके हिसाब के बारे में कुछ नहीं भेजा जाता, और Sarvam से संपर्क नहीं होता।';
  @override
  String get trialLimits =>
      'जवाब न आए तब भी अनुरोध गिना जा सकता है। ट्रायल में भारतीय समय के अनुसार आज और अगले 30 दिन शामिल हैं। हमारा साझा बजट पहले भी खत्म हो सकता है। ट्रायल में कुछ भेज सकने वाला पेज खोलने पर ऐप हमारे सर्वर को जगाता है। उस अनुरोध में आपके बारे में कुछ नहीं होता।';
  @override
  String get trialGet => '10 मुफ़्त अनुरोध लें';
  @override
  String get keyTitle => 'अपनी Sarvam key इस्तेमाल करें';
  @override
  String get keyDetail =>
      'संदेश इस फ़ोन से सीधे Sarvam को जाते हैं, हमारे ज़रिए नहीं। खर्च आपके Sarvam अकाउंट से कटता है।';
  @override
  String get keySaved =>
      'आपकी key इस फ़ोन पर सेव है। ऐप खुलने के बाद इसे अभी इस्तेमाल नहीं किया गया।';
  @override
  String get keyWorking => 'आपकी key इस फ़ोन पर सेव है। पिछली बार इसने काम किया था।';
  @override
  String get keySource => 'indus.sarvam.ai के अपने डैशबोर्ड में API key बनाएँ और यहाँ पेस्ट करें।';
  @override
  String get keyKept =>
      'यह इस फ़ोन के सुरक्षित स्टोरेज में रहती है और सिर्फ़ api.sarvam.ai को, आपके मंज़ूर किए संदेशों के साथ भेजी जाती है। यह हमें कभी नहीं मिलती।';
  @override
  String get keyUntested =>
      'सेव करने पर कुछ नहीं भेजा जाता, इसलिए अभी पता नहीं चलेगा कि यह चलती है या नहीं। यह आपके पहले मंज़ूर किए संदेश से पता चलेगा।';
  @override
  String get keyCaution =>
      'Sarvam में किसी एक key के खर्च की सीमा तय नहीं की जा सकती। इस ऐप के लिए अलग key बनाएँ, ताकि फ़ोन खो जाए तो उसे डैशबोर्ड से हटा सकें।';
  @override
  String get keyLabel => 'Sarvam API key';
  @override
  String get keySave => 'Key सेव करें';
  @override
  String get keyErase => 'Key मिटाएँ';
  @override
  String get keyEraseTitle => 'अपनी Sarvam key मिटाएँ?';
  @override
  String get keyEraseDetail =>
      'इससे key इस फ़ोन से मिट जाएगी और उसका इस्तेमाल बंद हो जाएगा। Sarvam डैशबोर्ड में key तब तक रहेगी जब तक आप उसे वहाँ से न हटाएँ।';
  @override
  String get keyKeep => 'Key रहने दें';
  @override
  String get offlineMode => 'ऑफ़लाइन रहें';
  @override
  String get offlineModeDetail =>
      'कुछ नहीं भेजा जाता। सेव की हुई key, पास या कोड इस फ़ोन पर रहते हैं। हिसाब और ऐप की गाइड काम करते रहेंगे।';
  @override
  String get aiContinue => 'आगे बढ़ें';
  @override
  String get cancel => 'रद्द करें';
  @override
  String get assistant => 'Sarvam असिस्टेंट';
  @override
  String get backupFailed =>
      'iPhone के बैकअप से हिसाब बाहर रखने की पुष्टि नहीं हुई। हिसाब खोलना रोक दिया गया है। फिर कोशिश करें।';
  @override
  String get openDetail => 'स्टोरेज जाँचें और फिर खोलने की कोशिश करें।';
  @override
  String get openFailed => 'आपका हिसाब नहीं खुला';
  @override
  String get lockedBody =>
      'हिसाब खोलने की कुंजी नहीं मिली या बदल गई है। फ़ोन रीस्टोर करने पर ऐसा हो सकता है। हम कुंजी वापस नहीं ला सकते। आपके कहे बिना हम हिसाब नहीं मिटाएँगे।';
  @override
  String get lockedTitle => 'आपका हिसाब नहीं खुल पा रहा है';
  @override
  String get eraseAgain => 'मिटाकर फिर से शुरू करें';
  @override
  String get checking => 'अलर्ट की सेटिंग जाँची जा रही है…';
  @override
  String get manualWarning =>
      'खुद खर्च दर्ज करने का विकल्प चुनने पर किसी भी ऐप के अलर्ट नहीं पढ़े जाएँगे। जिन ऐप के पेमेंट आप खुद जोड़ते हैं, वे “भुगतान का तरीका” में बने रहेंगे। नोटिफ़िकेशन एक्सेस अलग से Android की Settings में जाकर हटाएँ।';
  @override
  String get keepAlerts => 'अलर्ट बंद होने की पुष्टि के बिना आगे बढ़ें';
  @override
  String get manualFailed =>
      'अलर्ट बंद होने की पुष्टि नहीं हुई। फिर कोशिश करें या ध्यान रखें कि पेमेंट अब भी दर्ज हो सकते हैं।';
  @override
  String get captureFailed =>
      'पेमेंट अलर्ट बंद होने की पुष्टि नहीं हुई। आपका हिसाब नहीं मिटाया गया। अलर्ट अभी भी चालू हो सकते हैं।';
  @override
  String get eraseFailed =>
      'हिसाब पूरी तरह नहीं मिट सका। कुछ डेटा मिट चुका हो सकता है। फिर से मिटाएँ या बचा हुआ डेटा देखने के लिए हिसाब दोबारा खोलें।';
  @override
  String get eraseAndroid =>
      'पेमेंट अलर्ट बंद हो जाएँगे। नोटिफ़िकेशन एक्सेस अलग से Android की Settings में जाकर हटाएँ।';
  @override
  String get eraseDetail =>
      'इस फ़ोन से आपका हिसाब, लक्ष्य, योजना, याद रखी गई दुकानें, सेटिंग और सेव की हुई Sarvam key, ट्रायल पास या एक्सेस कोड मिट जाएँगे। इन्हें वापस नहीं लाया जा सकता। Sarvam को भेजे गए संदेश वापस नहीं लिए जा सकते।';
  @override
  String get keep => 'मेरा डेटा रखें';
  @override
  String get eraseTitle => 'सब कुछ मिटाएँ?';
  @override
  String get erase => 'सब कुछ मिटाएँ';
  @override
  String get invalidGoal =>
      'सेव किया हुआ लक्ष्य पढ़ा नहीं जा सका। इसकी जगह नया लक्ष्य रखें। आपके खर्च सुरक्षित हैं।';
  @override
  String get retry => 'फिर कोशिश करें';
  @override
  String get undo => 'वापस लाएँ';

  @override
  String get back => 'वापस';
  @override
  String get saveFailed =>
      'इसे इस फ़ोन पर सेव नहीं किया जा सका। स्टोरेज देखें और फिर से कोशिश करें।';
  @override
  String get savedNotSwitched =>
      'यह इस फ़ोन पर सेव है, लेकिन इसे चालू नहीं किया जा सका। स्टोरेज देखें, फिर इसे दोबारा चुनें।';

  @override
  String get chooseLanguage => 'भाषा चुनें';
  @override
  String get languageCoverage =>
      'ऐप का ज़्यादातर हिस्सा हिन्दी में है: सेटअप, “आज”, लेन-देन, खर्च का फ़ॉर्म, विश्लेषण, लक्ष्य, अलर्ट और सेटिंग। '
      'बचत के सुझाव, फ़ाइलें पढ़ना, आवाज़ और Sarvam की स्क्रीन अभी अंग्रेज़ी में हैं। '
      'हिन्दी पढ़ने वाले किसी व्यक्ति ने ये शब्द अभी जाँचे नहीं हैं।';

  @override
  String step(int number, int total) => '$total में से $number';
  @override
  String startedOver({required bool alerts}) =>
      'इस फ़ोन से सब कुछ मिटा दिया गया।'
      '${alerts ? ' पेमेंट अलर्ट बंद हैं। नोटिफ़िकेशन एक्सेस अलग से Android की Settings में जाकर हटाएँ।' : ''}';
  @override
  String get welcomeFirst => 'आपका हिसाब';
  @override
  String get welcomeSecond => 'आपके ही पास।';
  @override
  String get welcomeBody =>
      'देखें कि पैसा कहाँ जाता है, जो साफ़ न हो उसे जाँचें और तय करें कि कितना बचा सकते हैं।';
  @override
  String get sampleLedger => 'नमूना हिसाब';
  @override
  String get sampleDate => '22 नवंबर';
  @override
  String get sampleTotal => 'उस दिन का खर्च';
  @override
  String get sampleNote => 'यह बनाया हुआ उदाहरण है। आपका हिसाब शुरुआत में खाली रहेगा।';
  @override
  String get localTitle => 'आपका हिसाब एन्क्रिप्ट किया जाता है';
  @override
  String get localBody =>
      'यहाँ यह एन्क्रिप्ट होकर रहता है। कोई अकाउंट, बैंक लॉगिन या ट्रैकिंग नहीं। हमारे पास इसकी कॉपी '
      'नहीं है, इसलिए फ़ोन खो जाए तो हम इसे वापस नहीं ला सकते।';
  @override
  String get offlineTitle => 'इंटरनेट के बिना भी चलता है';
  @override
  String get offlineBody => 'खर्च जोड़ने और कुल निकालने के लिए इंटरनेट कभी नहीं चाहिए।';
  @override
  String get approvalTitle => 'असिस्टेंट के हर संदेश पर आपकी मंज़ूरी ज़रूरी है';
  @override
  String get approvalBody =>
      'Sarvam असिस्टेंट ज़रूरी नहीं है और अभी बंद है। चालू करने पर भी हर संदेश, स्क्रीनशॉट या रिकॉर्डिंग '
      'तभी भेजी जाती है जब आप उसे देखकर Send once दबाएँ।';
  @override
  String get getStarted => 'शुरू करें';

  @override
  String get captureTitle => 'खर्च कैसे जोड़ेंगे?';
  @override
  String get captureBody => 'यहाँ कुछ भी चुनें, खर्च खुद लिखकर हमेशा जोड़ सकते हैं।';
  @override
  String get manualTitle => 'खुद खर्च दर्ज करें';
  @override
  String get manualBody => 'रकम और दुकान का नाम लिखें। किसी अनुमति की ज़रूरत नहीं।';
  @override
  String get manualApps =>
      '“भुगतान का तरीका” में इस फ़ोन पर मिले UPI ऐप दिखते हैं। इनमें UPI लिंक खोलने वाले बैंक ऐप भी हैं।';
  @override
  String get useManual => 'खर्च खुद दर्ज करें';
  @override
  String get manualOnly =>
      'खर्च आप खुद जोड़ेंगे। iPhone में कोई ऐप दूसरे ऐप के अलर्ट नहीं पढ़ सकता, इसलिए PaisaPilot '
      'पेमेंट अपने आप नहीं जोड़ सकता।';
  @override
  String get optional => 'ज़रूरी नहीं';
  @override
  String get alertsBody =>
      'PaisaPilot आपके चुने हुए ऐप के पेमेंट अलर्ट पढ़कर खर्च अपने आप जोड़ सकता है। पढ़ने का काम '
      'इसी फ़ोन पर होता है।';
  @override
  String get alertsDecision =>
      'जब तक आप यहाँ सहमत न हों और Android की Settings में अनुमति न दें, कुछ नहीं पढ़ा जाता।';
  @override
  String get setUpAlerts => 'पेमेंट अलर्ट सेट करें';
  @override
  String get changeLater => 'इसे सेटिंग में कभी भी बदल सकते हैं।';
  @override
  String get continueWithAlerts => 'आगे बढ़ें';
  @override
  String get continueManually => 'खर्च खुद दर्ज करके आगे बढ़ें';

  @override
  String get setGoal => 'बचत का लक्ष्य रखें';
  @override
  String get goalOffer => 'ज़रूरी नहीं। एक लक्ष्य सामने रखें।';
  @override
  String get goalBody =>
      'यह ज़रूरी नहीं है। PaisaPilot आपका लक्ष्य “आज” पर दिखाता है। यह ऐप आपके पैसे ट्रांसफ़र नहीं करता। सिर्फ़ वही रकम गिनी जाती है जो आप बताते हैं कि अलग रख दी है।';
  @override
  String get goalName => 'आप किस चीज़ के लिए पैसे बचा रहे हैं?';
  @override
  String get goalNameError => 'एक छोटा नाम लिखें';
  @override
  String get goalAmount => 'लक्ष्य, रुपये में';
  @override
  String get goalAmountError => '12000 जैसी रकम लिखें, ₹1 करोड़ तक';
  @override
  String get saveGoal => 'लक्ष्य सेव करें';
  @override
  String get skipGoal => 'अभी रहने दें';
  @override
  String get editGoal => 'आपका बचत लक्ष्य';
  @override
  String get removeGoal => 'लक्ष्य हटाएँ';
  @override
  String get goalSaved => 'लक्ष्य सेव हो गया।';
  @override
  String get goalRemoved => 'लक्ष्य हटा दिया गया।';
  @override
  String goalTarget(String amount) => 'लक्ष्य $amount। अभी कुछ अलग नहीं रखा।';
  @override
  String goalProgress(String saved, String target) => '$target में से $saved अलग रखे';
  @override
  String goalReached(String saved, String target) =>
      'लक्ष्य पूरा हुआ: $target में से $saved अलग रखे';
  @override
  String get asideAmount => 'अलग रखी रकम, रुपये में';
  @override
  String get addAside => 'लक्ष्य में जोड़ें';
  @override
  String asideAdded(String amount) => '$amount लक्ष्य में जुड़ गए।';
  @override
  String takeBackAside(String amount, String date) => '$date के $amount हटाएँ';
  @override
  String get takeOutAside => 'मैंने कुछ पैसे निकाले';
  @override
  String asideTakenOut(String amount) => 'लक्ष्य से $amount घटा दिए गए।';
  @override
  String asideTooMuch(String amount) => 'लक्ष्य में इतने पैसे नहीं हैं। अभी $amount हैं।';
  @override
  String asideTakenBack(String amount) => '$amount हटा दिए गए।';

  @override
  String get upiAppsTitle => 'आपके UPI ऐप';
  @override
  String get upiAppsChecking => 'UPI ऐप खोजे जा रहे हैं…';
  @override
  String get upiAppsNone => 'कोई UPI ऐप नहीं मिला। आप पेमेंट खुद जोड़ सकते हैं।';
  @override
  String get upiAppsUnavailable =>
      'यह पता नहीं चल सका कि इस फ़ोन में कौन-से UPI ऐप हैं। आपके चुने हुए ऐप अब भी यहाँ हैं।';
  @override
  String get upiAppsUnsupported =>
      'PaisaPilot यह नहीं देख सकता कि इस फ़ोन में कौन-से पेमेंट ऐप हैं। खर्च जोड़ते समय “भुगतान का तरीका” चुनें।';
  @override
  String get upiAppsPrivacy =>
      'हम Android से सिर्फ़ यह पूछते हैं कि कौन-से ऐप UPI पेमेंट लिंक खोल सकते हैं। PaisaPilot न इन्हें '
      'खोलता है, न आपकी ओर से पेमेंट करता है। यह सूची इसी फ़ोन पर रहती है।';
  @override
  String get appReadsAlerts => 'आप अनुमति दें, तो PaisaPilot इसके पेमेंट अलर्ट पढ़ सकता है।';
  @override
  String get appAlertsUnknown => 'अभी पता नहीं चल रहा कि इसके अलर्ट पढ़े जा रहे हैं या नहीं।';
  @override
  String get appManualOnly => 'इसके अलर्ट नहीं पढ़े जाते। इसके पेमेंट आप खुद जोड़ते हैं।';
  @override
  String get appMissing => 'इस फ़ोन में नहीं मिला। सूची से हटाने के लिए इसे बंद करें।';
  @override
  String bankConsentTitle(String app) => '$app के पेमेंट अलर्ट पढ़ें?';
  @override
  String get bankConsentBody =>
      'बैंक के ऐप बैलेंस, पासवर्ड और ऑफ़र भी भेजते हैं। PaisaPilot इस ऐप का हर नोटिफ़िकेशन इसी फ़ोन '
      'पर देखता है, पेमेंट की दुकान, रकम, समय और रेफ़रेंस रखता है और बाकी छोड़ देता है। आपकी '
      'मंज़ूरी के बिना कुछ नहीं भेजा जाता। इससे सिर्फ़ यही ऐप चालू होता है। अब तक हमने सिर्फ़ बनाए हुए अलर्ट पर '
      'जाँचा है, इसलिए देखते रहें कि क्या दर्ज हो रहा है।';
  @override
  String bankConsentAllow(String app) => '$app के लिए अनुमति दें';
  @override
  String get notNow => 'अभी नहीं';

  @override
  String get alertsTitle => 'पेमेंट अलर्ट';
  @override
  String get alertStalled =>
      'एक अलर्ट सेव नहीं हो पाया। स्टोरेज देखें और छूटे हुए पेमेंट खुद जोड़ें।';
  @override
  String get alertsUnsaved => 'कुछ अलर्ट अभी सेव नहीं हुए। थोड़ी देर फिर कोशिश हो रही है।';
  @override
  String get alertsOff => 'बंद। खर्च आप खुद जोड़ते हैं।';
  @override
  String get alertsDenied => 'बंद। PaisaPilot के पास नोटिफ़िकेशन एक्सेस नहीं है।';
  @override
  String get alertsPaused =>
      'रुका हुआ। अभी आने वाले अलर्ट दर्ज नहीं होंगे, दोबारा चालू करने के बाद भी नहीं।';
  @override
  String get alertsConnecting =>
      'Android के जुड़ने का इंतज़ार है। अगर यह न बदले, तो एक्सेस बंद करके फिर चालू करें।';
  @override
  String alertsOn(String apps) => 'चालू: $apps।';
  @override
  String get alertsUnavailable =>
      'पेमेंट अलर्ट की स्थिति अभी पता नहीं चल रही है। पेमेंट अब भी दर्ज हो सकते हैं। आप खर्च खुद दर्ज कर सकते हैं।';
  @override
  String get retryAlerts => 'पेमेंट अलर्ट फिर से आज़माएँ';
  @override
  String get remindTitle => 'शाम की याद';
  @override
  String get remindDetail =>
      'दिन में एक बार पूछता है कि कोई पेमेंट छूटा तो नहीं। उस पर टैप करके बोलें या लिखें।';
  @override
  String remindAt(String time) => 'हर दिन लगभग $time बजे';
  @override
  String get remindChange => 'समय बदलें';
  @override
  String get remindBlocked => 'पहले फ़ोन की सेटिंग में PaisaPilot को नोटिफ़िकेशन की अनुमति दें।';
  @override
  String get tileTitle => 'क्विक सेटिंग टाइल';
  @override
  String get tileDetail =>
      'किसी भी स्क्रीन के ऊपर से रिकॉर्डर खोलें। आपके शुरू करने तक कुछ रिकॉर्ड नहीं होता।';
  @override
  String get tileAdd => 'टाइल जोड़ें';
  @override
  String get tileAdded => 'टाइल क्विक सेटिंग में है।';
  @override
  String get tileByHand => 'क्विक सेटिंग खोलें, एडिट चुनें और “Add by voice” को अंदर खींचें।';
  @override
  String get findMissing => 'छूटे हुए भुगतान ढूँढें';
  @override
  String get fullStatement => 'पूरा स्टेटमेंट';
  @override
  String recentDays(int days) => 'पिछले $days दिन';
  @override
  String get staleMatches => 'लेन-देन बदल गए हैं। जोड़ने से पहले मिलान फिर से देखें।';
  @override
  String get checkStatementRow => 'इसे पूरे स्टेटमेंट में जाँचें।';
  @override
  String get rowRepeated => 'इस स्टेटमेंट में दोबारा दर्ज है';
  @override
  String recoveryCounts(int gaps, int same, int check, int skipped) =>
      '$gaps शायद छूटे · $same मिले · $check जाँचें · $skipped असफल या लंबित';
  @override
  String get recordedSources => 'पहले से दर्ज';
  @override
  String get possibleGaps => 'शायद छूट गए';
  @override
  String get recoveryHelp =>
      'यहाँ सिर्फ़ दुकानों और सेवाओं के नए सफल भुगतान जोड़ सकते हैं। बाकी लेन-देन पूरे स्टेटमेंट में जाँचें।';
  @override
  String get coverageTitle => 'आज दर्ज हुआ';
  @override
  String get coverageNone => 'आज अभी कोई पेमेंट दर्ज नहीं हुआ।';
  @override
  String get coverageHeld => 'जाँच का इंतज़ार';
  @override
  String get checkBalance => 'बैंक बैलेंस मिलाएँ';
  @override
  String get balanceLeavesOut =>
      'नकद और कार्ड के पेमेंट इसमें नहीं हैं, और अपने आप कुछ नहीं जोड़ा जाता।';
  @override
  String get balanceDetail =>
      'बैंक अभी जो बैलेंस दिखाता है, वह लिखें। PaisaPilot उसे पिछले बैलेंस से मिलाता है। यह इसी डिवाइस पर रहता है।';
  @override
  String get balanceNow => 'अभी का बैलेंस';
  @override
  String get balanceUnclear => '12,450 जैसी रकम लिखें';
  @override
  String get balanceSay => 'बोलें';
  @override
  String get balanceSave => 'बैलेंस सेव करें';
  @override
  String get balancesForget => 'बैलेंस भुला दें';
  @override
  String get balancesForgotten => 'बैलेंस हटा दिए गए।';
  @override
  String coverageTally(int count, String total) => '$count पेमेंट · $total';
  @override
  String balanceFirst(String balance) =>
      'बैलेंस नोट हुआ: $balance। बाद में फिर मिलाएँ, तो पता चलेगा कि क्या छूटा।';
  @override
  String balanceGap(String amount, String since) => '$since से $amount का हिसाब नहीं मिला';
  @override
  String balanceMore(String amount, String since) => '$since से दर्ज रकम से $amount ज़्यादा आए';
  @override
  String balanceFits(String since) => '$since से अब तक का पूरा हिसाब मिल गया';
  @override
  String sourceName(EntrySource source) => switch (source) {
    EntrySource.alert => 'पेमेंट अलर्ट',
    EntrySource.screenshot => 'स्क्रीनशॉट',
    EntrySource.voice => 'बोलकर',
    EntrySource.manual => 'आपने जोड़े',
    EntrySource.statement => 'स्टेटमेंट',
    EntrySource.message => 'मैसेज',
    EntrySource.import => 'बाहर से लाए गए',
  };
  @override
  String get alertsNotRunning => 'पेमेंट अलर्ट बंद हैं। छूटे हुए पेमेंट खुद जोड़ें।';
  @override
  String lastAlert(String when) => 'पिछला पेमेंट अलर्ट दर्ज हुआ: $when।';
  @override
  String unreadAlerts(int count) => count == 1
      ? '1 पेमेंट अलर्ट पढ़ा नहीं जा सका। उसे खुद जोड़ें।'
      : '$count पेमेंट अलर्ट पढ़े नहीं जा सके। उन्हें खुद जोड़ें।';
  @override
  String droppedAlerts(int count) =>
      '$count अलर्ट ${count == 1 ? 'छूट गया' : 'छूट गए'}। देख लें कि कोई पेमेंट रह तो नहीं गया।';
  @override
  String get chooseApps =>
      'जिन ऐप के अलर्ट पढ़ने हैं, उन्हें ऊपर चालू करें। अब तक हमने सिर्फ़ बनाए हुए अलर्ट पर जाँचा है, '
      'इसलिए देखते रहें कि क्या दर्ज हो रहा है।';
  @override
  String get pause => 'रोकें';
  @override
  String get broadAccess =>
      'यह अनुमति देने पर PaisaPilot को आपके फ़ोन के सभी ऐप के नोटिफ़िकेशन दिख सकते हैं, ऐप बंद होने पर भी। हम पहले देखते हैं कि नोटिफ़िकेशन किस ऐप का है और सिर्फ़ आपके चुने हुए ऐप के नोटिफ़िकेशन पढ़ते हैं। दुकान, रकम, समय और रेफ़रेंस इसी फ़ोन पर आपके हिसाब में रखते हैं। नोटिफ़िकेशन का टेक्स्ट कभी स्टोरेज में सेव नहीं होता, न भेजा जाता है। आप अपने पेमेंट के बारे में Sarvam से पूछें, तो ये जानकारियाँ भेजी जा सकती हैं, पर तभी जब आप उन्हें देखकर Send once दबाएँ।';
  @override
  String get openAccess => 'नोटिफ़िकेशन एक्सेस की सेटिंग खोलें';
  @override
  String get changeAccess => 'एक्सेस बदलें या हटाएँ';
  @override
  String get accessHint => 'सेटिंग नहीं खुल पाई। फ़ोन की Settings में “notification access” खोजें।';
  @override
  String get restrictedHint =>
      'फ़ाइल से इंस्टॉल किए गए ऐप के लिए Android इसे रोक सकता है और इसे “restricted setting” कहता है। '
      'अनुमति देने के लिए Settings, Apps, PaisaPilot, फिर तीन बिंदु वाला मेन्यू खोलें और “Allow '
      'restricted settings” पर टैप करें। यह विकल्प शायद तभी दिखे जब Android आपको एक बार रोक चुका हो। '
      'ऐसा तभी करें जब आपको भरोसा हो कि PaisaPilot सही जगह से लिया है।';
  @override
  String get queueNote =>
      'PaisaPilot बंद हो, तो ज़्यादा से ज़्यादा 50 अलर्ट, अपने टेक्स्ट के साथ, 24 घंटे तक इस फ़ोन की '
      'मेमोरी में रुक सकते हैं। ये स्टोरेज में सेव नहीं होते, इसलिए Android ऐप को रोक दे तो मिट जाते हैं। जो छूटे अलर्ट पेमेंट के हो सकते हैं, उनकी सिर्फ़ गिनती यहाँ दिखती है। रोकने या एक्सेस हटने पर ये मिट जाते हैं। फ़ोन दोबारा चालू होने या कनेक्शन टूटने '
      'के बाद हम सिर्फ़ नए अलर्ट पढ़ते हैं। छूटे हुए पेमेंट खुद जोड़ें।';
  @override
  String earlierDropped(int count) =>
      'पुराने वर्शन ने $count छूटे अलर्ट गिने थे। उसमें ऑफ़र और रकम वाले दूसरे अलर्ट भी गिने जाते थे, '
      'इसलिए ज़रूरी नहीं कि कोई पेमेंट छूटा हो। शक हो तो अपने बैंक या पेमेंट ऐप से मिला लें।';
  @override
  String hiddenAlerts(int count) =>
      'Android ने $count अलर्ट का टेक्स्ट PaisaPilot से छिपाया। वह वन-टाइम कोड के साथ ऐसा करता है, और कभी-कभी '
      'पेमेंट को भी कोड समझ लेता है। अपने बैंक या पेमेंट ऐप से मिला लें।';
  @override
  String get clearDropped => 'मैंने देख लिया। गिनती हटाएँ';

  @override
  String get today => 'आज';
  @override
  String get transactions => 'लेन-देन';
  @override
  String get save => 'बचत';
  @override
  String get settings => 'सेटिंग';
  @override
  String get recordedSpend => 'दर्ज खर्च';
  @override
  String get week => 'हफ़्ता';
  @override
  String get month => 'महीना';
  @override
  String get addExpense => 'खर्च जोड़ें';
  @override
  String get addScreenshot => 'स्क्रीनशॉट से जोड़ें';
  @override
  String get addFile => 'PDF, CSV या Excel से जोड़ें';
  @override
  String get addMessage => 'मैसेज से जोड़ें';
  @override
  String get addVoice => 'बोलकर जोड़ें';
  @override
  String get emptyTitle => 'अभी कोई खर्च दर्ज नहीं है';
  @override
  String get emptyBody => 'पहला खर्च जोड़ें, चाहे ₹20 की चाय ही हो। आपका हफ़्ता यहीं से शुरू होगा।';
  @override
  String get recent => 'हाल के लेन-देन';
  @override
  String get viewAll => 'सभी देखें';

  @override
  String get insights => 'विश्लेषण';
  @override
  String get insightsEmptyTitle => 'देखें कि पैसा कहाँ जाता है';
  @override
  String get insightsEmptyBody =>
      'कोई खर्च या बैंक स्टेटमेंट जोड़ें। फिर यहाँ पेमेंट ऐप, कैटेगरी और समय के हिसाब से आपका खर्च दिखेगा।';
  @override
  String get nothingInPeriod => 'इस दौरान कोई खर्च दर्ज नहीं हुआ।';
  @override
  String get askMoney => 'अपने खर्च से पूछें';
  @override
  String get askMoneyDetail =>
      'कहाँ से शुरू करें, क्या बढ़ा और क्या बार-बार हो रहा है। यह पेज अंग्रेज़ी में है।';
  @override
  String get earlierPeriod => 'पहले का';
  @override
  String get laterPeriod => 'बाद का';
  @override
  String get byApp => 'पेमेंट ऐप के हिसाब से';
  @override
  String get byCategory => 'कैटेगरी के हिसाब से';
  @override
  String get topPlaces => 'सबसे ज़्यादा कहाँ गया';
  @override
  String get notKnown => 'पता नहीं';
  @override
  String get nameTheApp =>
      'स्टेटमेंट में अक्सर नहीं लिखा होता कि आपने कौन-सा ऐप इस्तेमाल किया। इसे जोड़ने के लिए “पता नहीं” पर टैप करें, '
      'कोई पेमेंट खोलें और “नाम या जानकारी बदलें” पर टैप करें। एक ही फ़ाइल के सभी पेमेंट के लिए “भुगतान का तरीका” एक साथ चुना जा '
      'सकता है।';
  @override
  String get workedOutHere => 'यह हिसाब इसी डिवाइस पर लगा है, PaisaPilot में दर्ज खर्च से।';
  @override
  String soFar(String period) => '$period, अब तक';
  @override
  String payments(int count) => '$count पेमेंट';
  @override
  String comparedWith(String amount, int way, String before, {required bool sameDays}) {
    final when = sameDays ? '$before के इतने ही दिनों' : before;
    return way == 0 ? '$when के बराबर' : '$when से $amount ${way > 0 ? 'ज़्यादा' : 'कम'}';
  }

  @override
  String get howTotal => 'यह कुल खर्च कैसे निकला';
  @override
  String get notInTotal => 'जो इसमें शामिल नहीं है';
  @override
  String smallRepeats(String shop, int count, String limit, String amount) =>
      '$shop: $limit या उससे कम के $count पेमेंट, कुल $amount।';
  @override
  String grewMost(String category, String amount) => 'सबसे ज़्यादा $category बढ़ा, $amount।';
  @override
  String waitingNotCounted(int count) => '$count एंट्री जाँच के इंतज़ार में हैं और गिनी नहीं गईं।';

  @override
  List<String> get categories => const [
    'खाना',
    'यात्रा',
    'किराना',
    'ख़रीदारी',
    'बिल',
    'स्वास्थ्य',
    'शिक्षा',
    'मनोरंजन',
    'अन्य',
    'बिना कैटेगरी',
  ];
  @override
  String get otherUpi => 'अन्य UPI';
  @override
  String get card => 'कार्ड';
  @override
  String get cash => 'नकद';
  @override
  String get bankTransfer => 'बैंक ट्रांसफ़र';
  @override
  String get otherWay => 'अन्य';
  @override
  String get unknownWay => 'पता नहीं';
  @override
  String get paidViaLabel => 'भुगतान का तरीका';
  @override
  String get anotherApp => 'कोई और ऐप';

  @override
  String get newExpense => 'नया खर्च';
  @override
  String get amountInRupees => 'रकम, रुपये में';
  @override
  String get amountError => '250 या 99.50 जैसी रकम लिखें';
  @override
  String get whereSpent => 'कहाँ खर्च किया?';
  @override
  String get whereError => 'दुकान का नाम या कोई नोट लिखें';
  @override
  String get category => 'कैटेगरी';
  @override
  String get saveExpense => 'खर्च सेव करें';
  @override
  String added(String amount) => '$amount जोड़ दिया गया।';
  @override
  String optionalLabel(String label) => '$label (वैकल्पिक)';
  @override
  String get editTitle => 'लेन-देन बदलें';
  @override
  String get name => 'नाम';
  @override
  String get nameError => 'नाम लिखें';
  @override
  String alsoForOthers(int count) => 'इसके साथ जोड़े गए बाकी $count पेमेंट के लिए भी यही चुनें';
  @override
  String get alsoForOthersNote => 'सिर्फ़ उनके लिए जिनमें भुगतान का तरीका नहीं लिखा है।';
  @override
  String get fixedByAlert => 'रकम और दिन पेमेंट अलर्ट से आए हैं, इसलिए वे नहीं बदलेंगे।';
  @override
  String get fixedByRecords => 'रकम और दिन एक से ज़्यादा रिकॉर्ड से आए हैं, इसलिए वे नहीं बदलेंगे।';
  @override
  String get saveChanges => 'बदलाव सेव करें';

  @override
  String get review => 'समीक्षा';
  @override
  String get nothingToCheck => 'जाँचने के लिए कुछ नहीं है';
  @override
  String get allIncluded => 'जो भी पेमेंट हम पढ़ सके, वे सब कुल खर्च में शामिल हैं।';
  @override
  String get onlyYou => 'इन्हें सिर्फ़ आप तय कर सकते हैं। चाहें तो बाद के लिए छोड़ दें।';
  @override
  String get searchHint => 'दुकान या रकम खोजें';
  @override
  String get all => 'सभी';
  @override
  String get expenses => 'खर्च';
  @override
  String get refunds => 'रिफ़ंड';
  @override
  String get noMatches => 'ऐसा कोई लेन-देन नहीं मिला';
  @override
  String get clearSearch => 'खोज और फ़िल्टर हटाएँ';
  @override
  String get whenPaid => 'तारीख';
  @override
  String get chooseDates => 'तारीखें चुनें';
  @override
  String get resetFilters => 'फ़िल्टर हटाएँ';
  @override
  String cameBack(String amount) =>
      '$amount दूसरे भुगतानों के वापस आए, इसलिए इन हिस्सों का जोड़ कुल से ज़्यादा है।';
  @override
  String spent(String amount) => '$amount खर्च';
  @override
  String get recorded => 'दर्ज';
  @override
  String get samePayment => 'वही पेमेंट';
  @override
  String get duplicate => 'डुप्लिकेट';
  @override
  String get pending => 'बाकी है';
  @override
  String get failed => 'विफल';
  @override
  String get needsCategory => 'खर्च में शामिल, कैटेगरी चुननी है';
  @override
  String get maybeDuplicate => 'शायद डुप्लिकेट, खर्च में शामिल नहीं';
  @override
  String get maybeFailed => 'शायद पूरा नहीं हुआ, खर्च में शामिल नहीं';
  @override
  String get refundAlone => 'रिफ़ंड की खरीदारी नहीं मिली, शामिल नहीं';

  @override
  String get entryRemoved => 'यह एंट्री हटा दी गई है।';
  @override
  String get notTransaction => 'यह लेन-देन नहीं है';
  @override
  String newIn(String version) => 'v$version में नया';
  @override
  String get newShops =>
      'जिस बैंक डेबिट में किसी कारोबार का साफ़ नाम हो, जैसे गैराज, दवा की दुकान या किराना, वह अब बिना पूछे खर्च में जुड़ता है। किसी व्यक्ति के नाम वाला डेबिट अब भी पूछता है। इससे पुराने जोड़ बढ़ सकते हैं।';
  @override
  String get newRefunds =>
      'रिफ़ंड अब अपनी खरीद से मिलाया जाता है, और दो बार बताया गया पेमेंट एक ही बार गिना जाता है। जिस दिन खर्च से ज़्यादा रिफ़ंड आया, उस दिन का जोड़ माइनस में दिखता है। इससे पुराने जोड़ घट सकते हैं।';
  @override
  String get newMissing =>
      'बैंक स्टेटमेंट खोलने के बाद अब आप पिछले 7 या 30 दिनों के वे पेमेंट ढूँढ सकते हैं जो आपके हिसाब में नहीं हैं। क्या जोड़ना है, यह आप चुनते हैं, और जोड़ा हुआ एक बार में वापस हटा सकते हैं।';
  @override
  String get newPlace =>
      'जो पेमेंट अपने-आप पढ़ा गया, उसमें अब आप लिख सकते हैं कि खर्च कहाँ किया। यह ज़रूरी नहीं है, और अगली बार वही नाम फिर सुझाया जाता है।';
  @override
  String get newFood =>
      'खाने की और जगहों को अब अपने-आप कैटेगरी मिलती है। जिस दुकान के लिए आपने हमेशा एक ही कैटेगरी चुनी है, उसके बैंक डेबिट अब बिना पूछे जुड़ते हैं। इससे पुराने जोड़ बढ़ सकते हैं।';
  @override
  String get newAdverts => 'PaisaPilot अब वाउचर और इनाम के विज्ञापनों को पेमेंट नहीं समझता।';
  @override
  String get newDiscard =>
      'अगर समीक्षा में रखा कोई अलर्ट असल में पेमेंट था ही नहीं, तो उसे खोलें और “$notTransaction” दबाएँ। इसे वापस भी लिया जा सकता है।';
  @override
  String get newOpening =>
      'ऐप खुलते समय अब करीब एक सेकंड तक पूरी स्क्रीन पर उसका लोगो दिखता है। फ़ोन में एनिमेशन बंद हों, तो ऐप सीधे खुलता है।';
  @override
  String get gotIt => 'ठीक है';

  @override
  String get privacyPolicy => 'प्राइवेसी पॉलिसी';
  @override
  String get inEnglish => 'यह पेज अंग्रेज़ी में है।';
  @override
  String get consentTitle => 'PaisaPilot को पेमेंट अलर्ट पढ़ने दें?';
  @override
  List<String> get alertsDisclosure => const [
    'आप जिन ऐप को चालू करते हैं, PaisaPilot उनके नोटिफ़िकेशन से पेमेंट की जानकारी इकट्ठा करता है, ताकि आपके पेमेंट अपने आप जुड़ सकें। ऐप बंद हो या इस्तेमाल में न हो, तब भी यह काम चलता है।',
    'Android का नोटिफ़िकेशन एक्सेस बहुत व्यापक है। इससे इस फ़ोन के हर ऐप के नोटिफ़िकेशन PaisaPilot तक पहुँचते हैं। PaisaPilot पहले देखता है कि नोटिफ़िकेशन किस ऐप का है, और अगर आपने वह ऐप चालू नहीं किया है तो उसे छोड़ देता है।',
    'यह दुकान या व्यक्ति, रकम, समय, रेफ़रेंस और पेमेंट ऐप को इसी फ़ोन पर आपके एन्क्रिप्टेड हिसाब में रखता है। नोटिफ़िकेशन का टेक्स्ट कभी स्टोरेज में सेव नहीं होता, न भेजा जाता है। ऐप बंद हो, तो ज़्यादा से ज़्यादा 50 अलर्ट 24 घंटे तक फ़ोन की मेमोरी में रुक सकते हैं।',
    'अलर्ट पढ़ने से कुछ भी शेयर नहीं होता। अगर आप Sarvam चालू करके उससे अपने पेमेंट के बारे में पूछते हैं, तो अलर्ट से आई जानकारी, जैसे नाम और रकम, उसे भेजी जा सकती है। पहले वह आपको दिखती है, और तभी जाती है जब आप Send once दबाएँ।',
    'आप मना करके पेमेंट खुद जोड़ सकते हैं। इसे सेटिंग में कभी भी बंद भी कर सकते हैं।',
  ];
  @override
  String get agree => 'सहमत हूँ, आगे बढ़ें';
  @override
  String get privacyNewsTitle => 'PaisaPilot आपके डेटा का क्या करता है';
  @override
  String get privacyNewsBody =>
      'हमने इसे और साफ़ लिखा है। अपडेट ने कुछ भी चालू नहीं किया, और आपका हिसाब वैसा ही है जैसा आपने छोड़ा था।';
  @override
  String get alertsStillRead =>
      'आपने पहले जो ऐप चालू किए थे, PaisaPilot उनके अलर्ट अभी भी पढ़ रहा है। यहाँ आपके जवाब देने तक यह चलता रहेगा।';
  @override
  String get privacyNewsSarvam =>
      'Sarvam को सिर्फ़ वही मिलता है जो आप देखकर भेजते हैं। पहले हम कहते थे कि वह फ़ाइलें 45 दिन रखता है। स्क्रीनशॉट और PDF वाले उसके पेज पर यही डिफ़ॉल्ट है। उसका एक और पेज कहता है कि जब तक अकाउंट का मालिक अवधि तय न करे, डेटा बिना अंतिम तारीख के रखा जाता है। उसकी प्राइवेसी पॉलिसी कहती है कि अकाउंट मना न करे तो वह मिली हुई चीज़ों से अपने मॉडल को सिखाता है। मुफ़्त ट्रायल का अकाउंट हमारा है, और हमने अभी पक्का नहीं किया है कि उसमें ये बातें कैसे तय हैं। इसलिए हम वादा नहीं कर सकते कि Sarvam कोई चीज़ कब मिटाएगा, या उससे मॉडल को नहीं सिखाएगा।';
  @override
  String get privacyNewsReadBack =>
      'Sarvam से अपनी सूची बोलकर सुनना अब बंद रहता है, जब तक आप किसी रिकॉर्डिंग के लिए उसे चालू न करें।';
  @override
  String get keepReading => 'सहमत हूँ, अलर्ट पढ़ते रहें';
  @override
  String get turnAlertsOff => 'अलर्ट बंद करें';
  @override
  String get alertsOffNote =>
      'अलर्ट बंद करने पर पढ़ना तुरंत रुक जाता है और आपकी एंट्री बनी रहती हैं। Android का एक्सेस भी वापस लेने के लिए PaisaPilot की सेटिंग खोलें और “$changeAccess” दबाएँ।';
  @override
  String get alertsNowOff => 'पेमेंट अलर्ट बंद हैं।';
  @override
  String get alertsStillOn => 'हम पक्का नहीं कर पाए कि अलर्ट बंद हो गए हैं। फिर कोशिश करें।';
  @override
  String get newPrivacy =>
      'सेटिंग में अब प्राइवेसी पॉलिसी है। उसमें लिखा है कि ऐप क्या पढ़ता, रखता और भेजता है। इसे इंटरनेट के बिना भी पढ़ सकते हैं।';
  @override
  String get refundTitle => 'इस रिफ़ंड की खरीदारी नहीं मिली';
  @override
  String get refundDetail =>
      'हमें पहले की ऐसी कोई एक खरीदारी नहीं मिली जिसका यह रिफ़ंड हो। खरीदारी और रेफ़रेंस जाँच लें। आपका कुल खर्च नहीं बदला है।';
  @override
  String get whichOrder => 'यह किस ऑर्डर का रिफ़ंड है?';
  @override
  String get leaveOut => 'इसे शामिल न करें';
  @override
  String takenOff(String category) => '$category के खर्च से घटा दिया गया।';
  @override
  String get isDuplicate => 'यह पहले से शामिल पेमेंट का दूसरा रिकॉर्ड है।';
  @override
  String get isMerged => 'यह उसी पेमेंट का एक और रिकॉर्ड है। इसे एक ही बार गिना गया है।';
  @override
  String get isPending => 'जब तक पेमेंट पूरा न हो, इसे शामिल नहीं किया जाएगा।';
  @override
  String get isFailed => 'पेमेंट विफल हुआ, इसलिए शामिल नहीं है।';
  @override
  String get importedByYou => 'आपने इंपोर्ट किया';
  @override
  String get oneOff => 'एक बार की खरीदारी';
  @override
  String get oneOffCostly =>
      'यह यहाँ की आम कीमत से तीन गुना से भी ज़्यादा थी, इसलिए इसे बचत के सुझावों से अपने-आप बाहर रखा गया है।';
  @override
  String get oneOffDurable =>
      'यह लंबे समय तक चलने वाली चीज़ लगती है, इसलिए इसे बचत के सुझावों से अपने-आप बाहर रखा गया है।';
  @override
  String get oneOffChosen => 'आपने इस खरीदारी को बचत के सुझावों से बाहर रखा है।';
  @override
  String get oneOffNot => 'यह खरीदारी बचत के सुझावों में गिनी जा सकती है।';
  @override
  String get stillSpending => 'यह खर्च में शामिल रहेगी।';
  @override
  String get oneOffOut => 'बचत के सुझावों से बाहर रखा गया।';
  @override
  String get oneOffIn => 'अब बचत के सुझावों में गिनी जा सकती है।';
  @override
  String get oneOrTwoExpenses => 'एक खर्च या दो?';
  @override
  String get oneOrTwoRefunds => 'एक रिफ़ंड या दो?';
  @override
  String anotherRecord(String amount, String merchant, String day, String? time) =>
      'एक और रिकॉर्ड में $merchant पर $amount का पेमेंट है, $day${time == null ? '' : ', $time'}। जब तक आप तय नहीं करते, इसे शामिल नहीं किया जाएगा।';
  @override
  String get markDuplicate => 'डुप्लिकेट मानें';
  @override
  String get leaveRecordOut => 'यह रिकॉर्ड शामिल न करें।';
  @override
  String get keepBothExpenses => 'दोनों खर्च रखें';
  @override
  String get keepBothRefunds => 'दोनों रिफ़ंड रखें';
  @override
  String get refundNeedsPurchase => 'इस रिफ़ंड की खरीदारी अभी नहीं मिली है।';
  @override
  String get keepSeparate => 'इसे अलग लेन-देन रखें।';
  @override
  String weekTotal(String amount) => 'हफ़्ते का कुल $amount';
  @override
  String savedWeekTotal(String amount) => 'सेव हो गया। हफ़्ते का कुल $amount।';
  @override
  String get whatFor => 'यह खर्च किसलिए था?';
  @override
  String get alreadyCounted =>
      'यह “बिना कैटेगरी” के रूप में कुल खर्च में शामिल है। सही कैटेगरी चुनें।';
  @override
  String get pickedByName => 'नाम देखकर इसी फ़ोन पर चुनी गई। गलत हो तो बदल दें।';
  @override
  String get pickedByRule => 'आपने इसे याद रखने को कहा था, इसलिए चुनी गई।';
  @override
  String get chosenByYou => 'आपने चुनी है।';
  @override
  String always(String merchant) => '$merchant के लिए हमेशा यही कैटेगरी चुनें';
  @override
  String get alwaysNote =>
      'इनके पुराने और नए, बाकी पेमेंट में भी यही कैटेगरी लगेगी, सिवाय उनके जिनकी कैटेगरी आपने खुद चुनी है। यह सिर्फ़ इसी फ़ोन पर याद रहेगा।';
  @override
  String get saveCategory => 'कैटेगरी सेव करें';
  @override
  String savedIn(String category) => '$category में सेव हो गया।';

  @override
  String filesWaiting(int count) => '$count फ़ाइलें इंतज़ार में';
  @override
  String get filesWaitingNote =>
      'आपकी मंज़ूरी के बिना कुछ नहीं भेजा जाता। इन्हें पढ़वाएँ, या खुद लिखें।';
  @override
  String checkEntries(int count) => '$count एंट्री जाँचें';
  @override
  String afterRefund(String amount) => '$amount का रिफ़ंड घटाकर';

  @override
  String whatWas(String amount) => '$amount किसलिए थे?';
  @override
  String get askPrivate => 'एक पेमेंट के बारे में बताना बाकी है';
  @override
  String get askType => 'लिखें';
  @override
  String askAlways(String category) => 'हमेशा $category';
  @override
  String get askUnsure => 'इससे कोई कैटेगरी नहीं मिली। एक चुनें, या सब देखने के लिए टैप करें।';
  @override
  String get askNotSaved => 'अभी सेव नहीं हुआ। पूरा करने के लिए टैप करें।';
  @override
  String get askWaiting => 'एक पेमेंट अलर्ट इंतज़ार में है';
  @override
  String get askWaitingBody => 'इसे सेव करने के लिए PaisaPilot खोलें।';
  @override
  String get amountHidden => 'रकम छिपी है';
  @override
  String asideThisWeek(String amount) => 'इस हफ़्ते $amount अलग रखे';
  @override
  String get widgetNoGoal => 'PaisaPilot में लक्ष्य बनाएँ';
  @override
  String get askTitle => 'नए पेमेंट के बारे में पूछें';
  @override
  String get askDetail =>
      'जब किसी अलर्ट का पेमेंट PaisaPilot खुद कैटेगरी में न रख पाए, तो एक नोटिफ़िकेशन पूछता है कि वह किसलिए था। उसमें रकम और दुकान का नाम होता है। लॉक स्क्रीन पर ये नहीं दिखते, जब तक आपका फ़ोन वहाँ सब कुछ दिखाने पर सेट न हो। PaisaPilot बंद हो तो वह सिर्फ़ बताता है कि एक अलर्ट इंतज़ार में है।';
  @override
  String get widgetsTitle => 'होम स्क्रीन विजेट';
  @override
  String get widgetsDetail =>
      'PaisaPilot खोले बिना आज का खर्च, बचत का लक्ष्य और जाँचने वाली एंट्री देखें।';
  @override
  String get widgetsAmounts => 'विजेट पर रकम दिखाएँ';
  @override
  String get widgetsAmountsDetail =>
      'होम स्क्रीन देखने वाला कोई भी इन्हें पढ़ सकता है। सिर्फ़ दिखाए गए जोड़ एन्क्रिप्टेड लेजर के बाहर रखे जाते हैं, जब तक आप इसे बंद न करें या सब कुछ मिटा न दें।';
  @override
  String get widgetToday => '“आज” जोड़ें';
  @override
  String get widgetSavings => '“बचत” जोड़ें';
  @override
  String get widgetQuick => '“झटपट जोड़ें” लगाएँ';
  @override
  String get widgetsByHand => 'होम स्क्रीन की खाली जगह को दबाकर रखें, विजेट चुनें, फिर PaisaPilot।';
}
