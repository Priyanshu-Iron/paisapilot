import '../../assistant/gateway.dart' show AiProblem;
import '../strings.dart';

/// The words that stay in English in a language nobody has checked: consent, access, keys,
/// erasing, recovery and Settings. A wrong word there could mislead someone.
///
/// Everything else is left out, so a language that misses an everyday text doesn’t compile.
abstract class SafetyInEnglish extends Strings {
  const SafetyInEnglish();

  @override
  String get findMissing => Strings.english.findMissing;
  @override
  String get fullStatement => Strings.english.fullStatement;
  @override
  String recentDays(int days) => Strings.english.recentDays(days);
  @override
  String get staleMatches => Strings.english.staleMatches;
  @override
  String get checkStatementRow => Strings.english.checkStatementRow;
  @override
  String get rowRepeated => Strings.english.rowRepeated;
  @override
  String recoveryCounts(int gaps, int same, int check, int skipped) =>
      Strings.english.recoveryCounts(gaps, same, check, skipped);
  @override
  String get recordedSources => Strings.english.recordedSources;
  @override
  String get possibleGaps => Strings.english.possibleGaps;
  @override
  String get recoveryHelp => Strings.english.recoveryHelp;

  @override
  Strings get safety => Strings.english;

  @override
  String get savedNotSwitched => Strings.english.savedNotSwitched;
  @override
  String get erase => Strings.english.erase;
  @override
  String get eraseTitle => Strings.english.eraseTitle;
  @override
  String get keep => Strings.english.keep;
  @override
  String get eraseDetail => Strings.english.eraseDetail;
  @override
  String get eraseAndroid => Strings.english.eraseAndroid;
  @override
  String get eraseFailed => Strings.english.eraseFailed;
  @override
  String get captureFailed => Strings.english.captureFailed;
  @override
  String get manualFailed => Strings.english.manualFailed;
  @override
  String get keepAlerts => Strings.english.keepAlerts;
  @override
  String get manualWarning => Strings.english.manualWarning;
  @override
  String get checking => Strings.english.checking;
  @override
  String get eraseAgain => Strings.english.eraseAgain;
  @override
  String get lockedTitle => Strings.english.lockedTitle;
  @override
  String get lockedBody => Strings.english.lockedBody;
  @override
  String get openFailed => Strings.english.openFailed;
  @override
  String get openDetail => Strings.english.openDetail;
  @override
  String get backupFailed => Strings.english.backupFailed;
  @override
  String get assistant => Strings.english.assistant;
  @override
  String get assistantOff => Strings.english.assistantOff;
  @override
  String get assistantConsent => Strings.english.assistantConsent;
  @override
  String assistantNotSetUp(String host) => Strings.english.assistantNotSetUp(host);
  @override
  String get assistantSwitchedOff => Strings.english.assistantSwitchedOff;
  @override
  String get assistantUnchecked => Strings.english.assistantUnchecked;
  @override
  String get assistantWorking => Strings.english.assistantWorking;
  @override
  String assistantTrouble(AiProblem problem) => Strings.english.assistantTrouble(problem);
  @override
  String assistantProblem(AiProblem problem) => Strings.english.assistantProblem(problem);
  @override
  String get connect => Strings.english.connect;
  @override
  String get checkAndConnect => Strings.english.checkAndConnect;
  @override
  String get checkConnection => Strings.english.checkConnection;
  @override
  String get checkingGateway => Strings.english.checkingGateway;
  @override
  String get codeLabel => Strings.english.codeLabel;
  @override
  String codeDetail(String host) => Strings.english.codeDetail(host);
  @override
  String get codeKeptOnDevice => Strings.english.codeKeptOnDevice;
  @override
  String get codeKeptInPage => Strings.english.codeKeptInPage;
  @override
  String get disconnect => Strings.english.disconnect;
  @override
  String get disconnectTitle => Strings.english.disconnectTitle;
  @override
  String get disconnectDetail => Strings.english.disconnectDetail;
  @override
  String get keepConnected => Strings.english.keepConnected;
  @override
  String get aiTitle => Strings.english.aiTitle;
  @override
  String get aiBody => Strings.english.aiBody;
  @override
  String get aiPromise => Strings.english.aiPromise;
  @override
  String get trialTitle => Strings.english.trialTitle;
  @override
  String trialDetail(String host) => Strings.english.trialDetail(host);
  @override
  String trialLeft(int left) => Strings.english.trialLeft(left);
  @override
  String get trialUnchecked => Strings.english.trialUnchecked;
  @override
  String get trialCheck => Strings.english.trialCheck;
  @override
  String get trialOver => Strings.english.trialOver;
  @override
  String get trialOverOffline => Strings.english.trialOverOffline;
  @override
  String get trialStart => Strings.english.trialStart;
  @override
  String trialAsks(String host) => Strings.english.trialAsks(host);
  @override
  String get trialLimits => Strings.english.trialLimits;
  @override
  String get trialGet => Strings.english.trialGet;
  @override
  String get keyTitle => Strings.english.keyTitle;
  @override
  String get keyDetail => Strings.english.keyDetail;
  @override
  String get keySaved => Strings.english.keySaved;
  @override
  String get keyWorking => Strings.english.keyWorking;
  @override
  String get keySource => Strings.english.keySource;
  @override
  String get keyKept => Strings.english.keyKept;
  @override
  String get keyUntested => Strings.english.keyUntested;
  @override
  String get keyCaution => Strings.english.keyCaution;
  @override
  String get keyLabel => Strings.english.keyLabel;
  @override
  String get keySave => Strings.english.keySave;
  @override
  String get keyErase => Strings.english.keyErase;
  @override
  String get keyEraseTitle => Strings.english.keyEraseTitle;
  @override
  String get keyEraseDetail => Strings.english.keyEraseDetail;
  @override
  String get keyKeep => Strings.english.keyKeep;
  @override
  String get offlineMode => Strings.english.offlineMode;
  @override
  String get offlineModeDetail => Strings.english.offlineModeDetail;
  @override
  String get aiContinue => Strings.english.aiContinue;
  @override
  String get yourData => Strings.english.yourData;
  @override
  String get iosBackup => Strings.english.iosBackup;
  @override
  String get androidBackup => Strings.english.androidBackup;
  @override
  String startedOver({required bool alerts}) => Strings.english.startedOver(alerts: alerts);
  @override
  String get alertsBody => Strings.english.alertsBody;
  @override
  String get alertsDecision => Strings.english.alertsDecision;
  @override
  String get setUpAlerts => Strings.english.setUpAlerts;
  @override
  String get upiAppsTitle => Strings.english.upiAppsTitle;
  @override
  String get upiAppsChecking => Strings.english.upiAppsChecking;
  @override
  String get upiAppsNone => Strings.english.upiAppsNone;
  @override
  String get upiAppsUnavailable => Strings.english.upiAppsUnavailable;
  @override
  String get upiAppsUnsupported => Strings.english.upiAppsUnsupported;
  @override
  String get upiAppsPrivacy => Strings.english.upiAppsPrivacy;
  @override
  String get appReadsAlerts => Strings.english.appReadsAlerts;
  @override
  String get appAlertsUnknown => Strings.english.appAlertsUnknown;
  @override
  String get appManualOnly => Strings.english.appManualOnly;
  @override
  String get appMissing => Strings.english.appMissing;
  @override
  String bankConsentTitle(String app) => Strings.english.bankConsentTitle(app);
  @override
  String get bankConsentBody => Strings.english.bankConsentBody;
  @override
  String bankConsentAllow(String app) => Strings.english.bankConsentAllow(app);
  @override
  String get notNow => Strings.english.notNow;
  @override
  String get alertsTitle => Strings.english.alertsTitle;
  @override
  String get alertsOff => Strings.english.alertsOff;
  @override
  String get alertsDenied => Strings.english.alertsDenied;
  @override
  String get alertsPaused => Strings.english.alertsPaused;
  @override
  String get alertsConnecting => Strings.english.alertsConnecting;
  @override
  String alertsOn(String apps) => Strings.english.alertsOn(apps);
  @override
  String get alertsUnavailable => Strings.english.alertsUnavailable;
  @override
  String get retryAlerts => Strings.english.retryAlerts;
  @override
  String get remindTitle => Strings.english.remindTitle;
  @override
  String get remindDetail => Strings.english.remindDetail;
  @override
  String remindAt(String time) => Strings.english.remindAt(time);
  @override
  String get remindChange => Strings.english.remindChange;
  @override
  String get remindBlocked => Strings.english.remindBlocked;
  @override
  String get tileTitle => Strings.english.tileTitle;
  @override
  String get tileDetail => Strings.english.tileDetail;
  @override
  String get tileAdd => Strings.english.tileAdd;
  @override
  String get tileAdded => Strings.english.tileAdded;
  @override
  String get tileByHand => Strings.english.tileByHand;
  @override
  String get chooseApps => Strings.english.chooseApps;
  @override
  String get pause => Strings.english.pause;
  @override
  String get broadAccess => Strings.english.broadAccess;
  @override
  String get openAccess => Strings.english.openAccess;
  @override
  String get changeAccess => Strings.english.changeAccess;
  @override
  String get accessHint => Strings.english.accessHint;
  @override
  String get restrictedHint => Strings.english.restrictedHint;
  @override
  String get queueNote => Strings.english.queueNote;
  @override
  String earlierDropped(int count) => Strings.english.earlierDropped(count);
  @override
  String hiddenAlerts(int count) => Strings.english.hiddenAlerts(count);
  @override
  String get clearDropped => Strings.english.clearDropped;
  @override
  String get askTitle => Strings.english.askTitle;
  @override
  String get askDetail => Strings.english.askDetail;
  @override
  String get widgetsTitle => Strings.english.widgetsTitle;
  @override
  String get widgetsDetail => Strings.english.widgetsDetail;
  @override
  String get widgetsAmounts => Strings.english.widgetsAmounts;
  @override
  String get widgetsAmountsDetail => Strings.english.widgetsAmountsDetail;
  @override
  String get widgetToday => Strings.english.widgetToday;
  @override
  String get widgetSavings => Strings.english.widgetSavings;
  @override
  String get widgetQuick => Strings.english.widgetQuick;
  @override
  String get widgetsByHand => Strings.english.widgetsByHand;
  @override
  String get privacyPolicy => Strings.english.privacyPolicy;
  @override
  String get consentTitle => Strings.english.consentTitle;
  @override
  List<String> get alertsDisclosure => Strings.english.alertsDisclosure;
  @override
  String get agree => Strings.english.agree;
  @override
  String get privacyNewsTitle => Strings.english.privacyNewsTitle;
  @override
  String get privacyNewsBody => Strings.english.privacyNewsBody;
  @override
  String get alertsStillRead => Strings.english.alertsStillRead;
  @override
  String get privacyNewsSarvam => Strings.english.privacyNewsSarvam;
  @override
  String get privacyNewsReadBack => Strings.english.privacyNewsReadBack;
  @override
  String get keepReading => Strings.english.keepReading;
  @override
  String get turnAlertsOff => Strings.english.turnAlertsOff;
  @override
  String get alertsOffNote => Strings.english.alertsOffNote;
  @override
  String get alertsNowOff => Strings.english.alertsNowOff;
  @override
  String get alertsStillOn => Strings.english.alertsStillOn;
}
