// ignore_for_file: annotate_overrides
import '../../domain/calendar.dart';
import '../../domain/entry.dart';
import '../../domain/setup.dart';
import 'safety_in_english.dart';

/// No Kannada reader has checked this yet. Names of months and days are from CLDR.
class Kannada extends SafetyInEnglish {
  const Kannada();

  AppLanguage get language => AppLanguage.kannada;
  DateNames get dates => const DateNames(
    months: [
      'ಜನವರಿ',
      'ಫೆಬ್ರವರಿ',
      'ಮಾರ್ಚ್',
      'ಏಪ್ರಿಲ್',
      'ಮೇ',
      'ಜೂನ್',
      'ಜುಲೈ',
      'ಆಗಸ್ಟ್',
      'ಸೆಪ್ಟೆಂಬರ್',
      'ಅಕ್ಟೋಬರ್',
      'ನವೆಂಬರ್',
      'ಡಿಸೆಂಬರ್',
    ],
    short: [
      'ಜನ',
      'ಫೆಬ್ರ',
      'ಮಾರ್ಚ್',
      'ಏಪ್ರಿ',
      'ಮೇ',
      'ಜೂನ್',
      'ಜುಲೈ',
      'ಆಗ',
      'ಸೆಪ್ಟೆಂ',
      'ಅಕ್ಟೋ',
      'ನವೆಂ',
      'ಡಿಸೆಂ',
    ],
    weekdays: ['ಸೋಮ', 'ಮಂಗಳ', 'ಬುಧ', 'ಗುರು', 'ಶುಕ್ರ', 'ಶನಿ', 'ಭಾನು'],
  );

  String get conflictSummary => 'ವಿವರಗಳು ಹೊಂದುತ್ತಿಲ್ಲ, ಖರ್ಚಿಗೆ ಸೇರಿಲ್ಲ';
  String get shakySummary => 'ಸರಿಯಾಗಿ ಓದಲು ಆಗಲಿಲ್ಲ, ಇನ್ನೂ ಖರ್ಚಿಗೆ ಸೇರಿಲ್ಲ';
  String get shakyTitle => 'ಇದು ಸರಿಯಾಗಿದೆಯೇ?';
  String get shakyHelp =>
      'ಇದರ ಸ್ವಲ್ಪ ಭಾಗ ಸ್ಪಷ್ಟವಾಗಿರಲಿಲ್ಲ, ಹಾಗಾಗಿ ಇದು ಖರ್ಚಿಗೆ ಸೇರಿಲ್ಲ. ಮೊತ್ತ ಮತ್ತು ದಿನ ಪರಿಶೀಲಿಸಿ.';
  String get shakyRight => 'ಹೌದು, ಖರ್ಚಿಗೆ ಸೇರಿಸಿ';
  String get shakyFix => 'ಬದಲಿಸಿ';
  String get shakyRemove => 'ತೆಗೆದುಹಾಕಿ';
  String get unclearType => 'ವಿಧ ಆಯ್ಕೆ ಮಾಡಿ, ಖರ್ಚಿಗೆ ಸೇರಿಲ್ಲ';
  String get transaction => 'ವಹಿವಾಟು';
  String get partyUnknown => 'ಹೆಸರು ಸಿಕ್ಕಿಲ್ಲ';
  String get chooseType => 'ಏನಾಯಿತು?';
  String get changeType => 'ವಹಿವಾಟಿನ ವಿಧ ಬದಲಿಸಿ';
  String get typeHelp => 'ನಿಮ್ಮ ಪೇಮೆಂಟ್ ಆ್ಯಪ್‌ನಲ್ಲಿ ನೋಡಿ. ಖರೀದಿ ಮಾತ್ರ ಖರ್ಚಿಗೆ ಸೇರುತ್ತದೆ.';
  String get conflictHelp =>
      'ವಿವರಗಳು ಹೊಂದುತ್ತಿಲ್ಲ. ಪೇಮೆಂಟ್ ಆ್ಯಪ್‌ನಲ್ಲಿ ಮೊತ್ತ ಮತ್ತು ರೆಫರೆನ್ಸ್ ನೋಡಿ. ನಿಮಗೆ '
      'ಖಚಿತವಾಗಿರುವುದನ್ನು ಮಾತ್ರ ಆಯ್ಕೆ ಮಾಡಿ.';
  String get receivedMoney => 'ಹಣ ಬಂದಿದೆ';
  String get transferMoney => 'ಹಣ ಕಳುಹಿಸಿದ್ದು ಅಥವಾ ಮರಳಿಸಿದ್ದು';
  String get purchase => 'ಖರೀದಿ';
  String get outgoing => 'ಹಣ ಕೊಟ್ಟಿದ್ದು';
  String get refundType => 'ರಿಫಂಡ್';
  String get notSpent => 'ಖರ್ಚಿಗೆ ಸೇರಿಲ್ಲ';
  String get gotMoney => 'ನನಗೆ ಹಣ ಬಂತು';
  String get sentMoney => 'ನಾನು ಹಣ ಕಳುಹಿಸಿದೆ ಅಥವಾ ಮರಳಿಸಿದೆ (ಖರ್ಚಲ್ಲ)';
  String get bought => 'ನಾನು ಖರೀದಿ ಮಾಡಿದೆ';
  String get wentThrough => 'ಈ ಪೇಮೆಂಟ್ ಪೂರ್ಣವಾಯಿತೇ?';
  String get checkStatus => 'ನಿಮ್ಮ ಪೇಮೆಂಟ್ ಆ್ಯಪ್‌ನಲ್ಲಿ ಸ್ಟೇಟಸ್ ನೋಡಿ.';
  String get succeeded => 'ಹೌದು, ಪೂರ್ಣವಾಯಿತು';
  String get didFail => 'ಪೇಮೆಂಟ್ ವಿಫಲವಾಯಿತು';
  String get later => 'ನಂತರ ನಿರ್ಧರಿಸಿ';
  String get typeSaved => 'ಸೇವ್ ಆಗಿದೆ. ನಿಮ್ಮ ಒಟ್ಟು ಖರ್ಚು ಅಪ್‌ಡೇಟ್ ಆಗಿದೆ.';
  String get paymentRef => 'ರೆಫರೆನ್ಸ್';
  String get fromAlert => 'ಪೇಮೆಂಟ್ ಅಲರ್ಟ್‌ನಿಂದ';
  String get fromScreenshot => 'ಸ್ಕ್ರೀನ್‌ಶಾಟ್‌ನಿಂದ ಓದಿದ್ದು';
  String get fromVoice => 'ಮಾತಿನಲ್ಲಿ ಹೇಳಿದ್ದು';
  String get fromStatement => 'ಸ್ಟೇಟ್‌ಮೆಂಟ್‌ನಿಂದ ಓದಿದ್ದು';
  String get fromMessage => 'ಮೆಸೇಜ್‌ನಿಂದ ಓದಿದ್ದು';
  String reportedBy(String name) => '$name ತಿಳಿಸಿದೆ';
  String get edit => 'ವಿವರ ಬದಲಿಸಿ';
  String get recordedAs => 'ದಾಖಲಾದ ಹೆಸರು:';
  String get back => 'ಹಿಂದೆ';
  String get saveFailed =>
      'ಇದನ್ನು ಈ ಫೋನ್‌ನಲ್ಲಿ ಸೇವ್ ಮಾಡಲು ಆಗಲಿಲ್ಲ, ಹಾಗಾಗಿ ಏನೂ ಬದಲಾಗಿಲ್ಲ. ಸ್ಟೋರೇಜ್ ನೋಡಿ, ಮತ್ತೆ '
      'ಪ್ರಯತ್ನಿಸಿ.';
  String get undo => 'ಹಿಂದಿನಂತೆ ಮಾಡಿ';
  String get retry => 'ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ';
  String get invalidGoal =>
      'ಸೇವ್ ಮಾಡಿದ ಗುರಿಯನ್ನು ಓದಲು ಆಗಲಿಲ್ಲ. ಅದರ ಬದಲು ಹೊಸ ಗುರಿ ಇಡಿ. ನಿಮ್ಮ ಎಂಟ್ರಿಗಳು ಹಾಗೆಯೇ ಇವೆ.';
  String get cancel => 'ರದ್ದು ಮಾಡಿ';
  String get chooseLanguage => 'ಭಾಷೆ ಆಯ್ಕೆ ಮಾಡಿ';
  String get languageCoverage =>
      'ಕನ್ನಡದಲ್ಲಿ ದಿನನಿತ್ಯದ ಸ್ಕ್ರೀನ್‌ಗಳಿವೆ: ಇಂದು, ವಹಿವಾಟು, ವಿಶ್ಲೇಷಣೆ, ಖರ್ಚಿನ ಫಾರ್ಮ್ ಮತ್ತು '
      'ಗುರಿಗಳು. ಉಳಿತಾಯ, ಫೈಲ್ ಓದುವುದು, Sarvam ಮತ್ತು ಸೆಟ್ಟಿಂಗ್‌ಗಳು ಇನ್ನೂ ಇಂಗ್ಲಿಷ್‌ನಲ್ಲಿವೆ. '
      'ಆ್ಯಕ್ಸೆಸ್, ನಿಮ್ಮ Sarvam ಕೀ ಮತ್ತು ಡೇಟಾ ಅಳಿಸುವ ಬಗ್ಗೆ ಬರುವ ಮೆಸೇಜ್‌ಗಳೂ ಇಂಗ್ಲಿಷ್‌ನಲ್ಲಿವೆ. '
      'ಕನ್ನಡ ಓದುವ ಯಾರೂ ಈ ಪದಗಳನ್ನು ಇನ್ನೂ ಪರಿಶೀಲಿಸಿಲ್ಲ.';
  String step(int number, int total) => '$total ರಲ್ಲಿ $number';
  String get welcomeFirst => 'ನಿಮ್ಮ ಲೆಕ್ಕ';
  String get welcomeSecond => 'ನಿಮ್ಮ ಬಳಿಯೇ.';
  String get welcomeBody =>
      'ಹಣ ಎಲ್ಲಿ ಹೋಗುತ್ತಿದೆ ನೋಡಿ, ಸ್ಪಷ್ಟವಿಲ್ಲದ್ದನ್ನು ಪರಿಶೀಲಿಸಿ ಮತ್ತು ಎಷ್ಟು ಉಳಿಸಬಹುದು ಎಂದು ಪ್ಲಾನ್ '
      'ಮಾಡಿ.';
  String get sampleLedger => 'ಮಾದರಿ ಲೆಕ್ಕ';
  String get sampleDate => '22 ನವೆಂ';
  String get sampleTotal => 'ಆ ದಿನದ ಖರ್ಚು';
  String get sampleNote => 'ಇದು ಕಲ್ಪಿತ ಉದಾಹರಣೆ. ನಿಮ್ಮ ಲೆಕ್ಕ ಮೊದಲಿಗೆ ಖಾಲಿ ಇರುತ್ತದೆ.';
  String get localTitle => 'ನಿಮ್ಮ ಲೆಕ್ಕ ಎನ್‌ಕ್ರಿಪ್ಟ್ ಆಗಿದೆ';
  String get localBody =>
      'ಅದು ಇಲ್ಲಿ ಎನ್‌ಕ್ರಿಪ್ಟ್ ಆಗಿರುತ್ತದೆ. ಅಕೌಂಟ್, ಬ್ಯಾಂಕ್ ಲಾಗಿನ್ ಅಥವಾ ಟ್ರ್ಯಾಕಿಂಗ್ ಇಲ್ಲ. ನಮ್ಮ ಬಳಿ '
      'ಅದರ ಕಾಪಿ ಇಲ್ಲ, ಹಾಗಾಗಿ ಈ ಫೋನ್ ಕಳೆದುಹೋದರೆ ಲೆಕ್ಕವನ್ನು ಮರಳಿ ತರಲು ನಮ್ಮಿಂದ ಆಗುವುದಿಲ್ಲ.';
  String get offlineTitle => 'ಇಂಟರ್ನೆಟ್ ಇಲ್ಲದೆಯೂ ಕೆಲಸ ಮಾಡುತ್ತದೆ';
  String get offlineBody => 'ಖರ್ಚು ಸೇರಿಸಲು ಮತ್ತು ಒಟ್ಟು ಲೆಕ್ಕ ಹಾಕಲು ಇಂಟರ್ನೆಟ್ ಯಾವತ್ತೂ ಬೇಕಿಲ್ಲ.';
  String get approvalTitle => 'ಅಸಿಸ್ಟೆಂಟ್‌ನ ಪ್ರತಿ ಮೆಸೇಜ್‌ಗೂ ನಿಮ್ಮ ಒಪ್ಪಿಗೆ ಬೇಕು';
  String get approvalBody =>
      'Sarvam ಅಸಿಸ್ಟೆಂಟ್ ಕಡ್ಡಾಯವಲ್ಲ, ಈಗ ಆಫ್ ಆಗಿದೆ. ನೀವು ಅದನ್ನು ಆನ್ ಮಾಡಿದರೂ, ಪ್ರತಿ ಮೆಸೇಜ್, '
      'ಸ್ಕ್ರೀನ್‌ಶಾಟ್ ಅಥವಾ ರೆಕಾರ್ಡಿಂಗ್ ಅನ್ನು ನೀವು ನೋಡಿ “Send once” ಟ್ಯಾಪ್ ಮಾಡಿದ ನಂತರವೇ '
      'ಕಳುಹಿಸಲಾಗುತ್ತದೆ.';
  String get getStarted => 'ಶುರು ಮಾಡಿ';
  String get captureTitle => 'ಖರ್ಚನ್ನು ಹೇಗೆ ಸೇರಿಸುತ್ತೀರಿ?';
  String get captureBody => 'ಇಲ್ಲಿ ಏನೇ ಆಯ್ಕೆ ಮಾಡಿದರೂ, ಖರ್ಚನ್ನು ನೀವೇ ನಮೂದಿಸಿ ಯಾವಾಗಲೂ ಸೇರಿಸಬಹುದು.';
  String get manualTitle => 'ನೀವೇ ನಮೂದಿಸುವುದು';
  String get manualBody => 'ಮೊತ್ತ ಮತ್ತು ಅಂಗಡಿ ಹೆಸರು ನಮೂದಿಸಿ. ಯಾವುದೇ ಅನುಮತಿ ಬೇಕಿಲ್ಲ.';
  String get manualApps =>
      'ಈ ಫೋನ್‌ನಲ್ಲಿ ಸಿಕ್ಕ UPI ಆ್ಯಪ್‌ಗಳು “ಪೇಮೆಂಟ್ ವಿಧಾನ” ಪಟ್ಟಿಯಲ್ಲಿ ಕಾಣುತ್ತವೆ. UPI ಲಿಂಕ್ ತೆರೆಯುವ '
      'ಬ್ಯಾಂಕ್ ಆ್ಯಪ್‌ಗಳೂ ಇದರಲ್ಲಿ ಇರುತ್ತವೆ.';
  String get useManual => 'ನೀವೇ ನಮೂದಿಸಿ';
  String get manualOnly =>
      'ಖರ್ಚನ್ನು ನೀವೇ ಸೇರಿಸುತ್ತೀರಿ. iPhone ನಲ್ಲಿ ಬೇರೆ ಆ್ಯಪ್‌ಗಳ ಅಲರ್ಟ್ ಓದಲು ಆ್ಯಪ್‌ಗಳಿಗೆ ಅವಕಾಶವಿಲ್ಲ, '
      'ಹಾಗಾಗಿ PaisaPilot ಗೆ ನಿಮ್ಮ ಪರವಾಗಿ ಪೇಮೆಂಟ್ ಸೇರಿಸಲು ಆಗುವುದಿಲ್ಲ.';
  String get optional => 'ಕಡ್ಡಾಯವಲ್ಲ';
  String get changeLater => 'ಇದನ್ನು ಸೆಟ್ಟಿಂಗ್‌ಗಳಲ್ಲಿ ಯಾವಾಗ ಬೇಕಾದರೂ ಬದಲಿಸಬಹುದು.';
  String get continueWithAlerts => 'ಮುಂದುವರಿಯಿರಿ';
  String get continueManually => 'ನೀವೇ ನಮೂದಿಸಲು ಮುಂದುವರಿಯಿರಿ';
  String get setGoal => 'ಉಳಿತಾಯದ ಗುರಿ ಇಡಿ';
  String get goalOffer => 'ಕಡ್ಡಾಯವಲ್ಲ. ಒಂದು ಗುರಿ ಕಣ್ಣ ಮುಂದೆ ಇರಲಿ.';
  String get goalBody =>
      'ಕಡ್ಡಾಯವಲ್ಲ. PaisaPilot ಈ ಗುರಿಯನ್ನು “ಇಂದು” ಪುಟದಲ್ಲಿ ತೋರಿಸುತ್ತಿರುತ್ತದೆ. ಈ ಆ್ಯಪ್ ನಿಮ್ಮ ಹಣವನ್ನು ಎಲ್ಲಿಗೂ ಕಳುಹಿಸುವುದಿಲ್ಲ. ತೆಗೆದಿಟ್ಟಿದ್ದೇನೆ ಎಂದು ನೀವು ಹೇಳಿದ ಮೊತ್ತವನ್ನು ಮಾತ್ರ ಲೆಕ್ಕ ಹಾಕುತ್ತದೆ.';
  String get goalName => 'ಯಾವುದಕ್ಕಾಗಿ ಉಳಿಸುತ್ತಿದ್ದೀರಿ?';
  String get goalNameError => 'ಚಿಕ್ಕ ಹೆಸರು ನಮೂದಿಸಿ';
  String get goalAmount => 'ಗುರಿ, ರೂಪಾಯಿಗಳಲ್ಲಿ';
  String get goalAmountError => '12000 ರಂತಹ ಮೊತ್ತ ನಮೂದಿಸಿ, ₹1 ಕೋಟಿವರೆಗೆ';
  String get saveGoal => 'ಗುರಿ ಸೇವ್ ಮಾಡಿ';
  String get skipGoal => 'ಸದ್ಯಕ್ಕೆ ಬೇಡ';
  String get editGoal => 'ನಿಮ್ಮ ಉಳಿತಾಯದ ಗುರಿ';
  String get removeGoal => 'ಗುರಿ ತೆಗೆದುಹಾಕಿ';
  String get goalSaved => 'ಗುರಿ ಸೇವ್ ಆಗಿದೆ.';
  String get goalRemoved => 'ಗುರಿ ತೆಗೆದುಹಾಕಲಾಗಿದೆ.';
  String goalTarget(String amount) => 'ಗುರಿ $amount. ಇನ್ನೂ ಏನೂ ತೆಗೆದಿಟ್ಟಿಲ್ಲ.';
  String goalProgress(String saved, String target) => '$target ರಲ್ಲಿ $saved ತೆಗೆದಿಡಲಾಗಿದೆ';
  String goalReached(String saved, String target) =>
      'ಗುರಿ ತಲುಪಿದೆ: $target ರಲ್ಲಿ $saved ತೆಗೆದಿಡಲಾಗಿದೆ';
  String get asideAmount => 'ತೆಗೆದಿಟ್ಟ ಮೊತ್ತ, ರೂಪಾಯಿಗಳಲ್ಲಿ';
  String get addAside => 'ಗುರಿಗೆ ಸೇರಿಸಿ';
  String asideAdded(String amount) => 'ಗುರಿಗೆ $amount ಸೇರಿಸಲಾಗಿದೆ.';
  String takeBackAside(String amount, String date) => '$date ರ $amount ತೆಗೆದುಹಾಕಿ';
  String get takeOutAside => 'ಸ್ವಲ್ಪ ಹಣ ತೆಗೆದಿದ್ದೇನೆ';
  String asideTakenOut(String amount) => 'ಗುರಿಯಿಂದ $amount ಕಡಿಮೆ ಮಾಡಲಾಗಿದೆ.';
  String asideTooMuch(String amount) => 'ಗುರಿಯಲ್ಲಿ ಅಷ್ಟು ಹಣ ಇಲ್ಲ. ಈಗ $amount ಇದೆ.';
  String asideTakenBack(String amount) => '$amount ತೆಗೆದುಹಾಕಲಾಗಿದೆ.';
  String get alertStalled =>
      'ಒಂದು ಅಲರ್ಟ್ ಸೇವ್ ಮಾಡಲು ಆಗಲಿಲ್ಲ. ಸ್ಟೋರೇಜ್ ನೋಡಿ, ಬಿಟ್ಟುಹೋದ ಪೇಮೆಂಟ್‌ಗಳನ್ನು ನೀವೇ ಸೇರಿಸಿ.';
  String get alertsUnsaved =>
      'ಕೆಲವು ಅಲರ್ಟ್‌ಗಳು ಇನ್ನೂ ಸೇವ್ ಆಗಿಲ್ಲ. ಸ್ವಲ್ಪ ಹೊತ್ತು ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಲಾಗುತ್ತಿದೆ.';
  String get coverageTitle => 'ಇಂದು ದಾಖಲಾಗಿದ್ದು';
  String get coverageNone => 'ಇಂದು ಇನ್ನೂ ಯಾವುದೇ ಪೇಮೆಂಟ್ ದಾಖಲಾಗಿಲ್ಲ.';
  String get coverageHeld => 'ಪರಿಶೀಲನೆಗೆ ಬಾಕಿ';
  String get checkBalance => 'ಬ್ಯಾಂಕ್ ಬ್ಯಾಲೆನ್ಸ್ ಹೋಲಿಸಿ';
  String get balanceLeavesOut =>
      'ನಗದು ಮತ್ತು ಕಾರ್ಡ್ ಪೇಮೆಂಟ್‌ಗಳು ಇದರಲ್ಲಿ ಇಲ್ಲ, ಮತ್ತು ತಾನಾಗಿಯೇ ಏನನ್ನೂ ಸೇರಿಸುವುದಿಲ್ಲ.';
  String get balanceDetail =>
      'ನಿಮ್ಮ ಬ್ಯಾಂಕ್ ಈಗ ತೋರಿಸುವ ಬ್ಯಾಲೆನ್ಸ್ ನಮೂದಿಸಿ. PaisaPilot ಅದನ್ನು ಹಿಂದಿನ ಬ್ಯಾಲೆನ್ಸ್ ಜೊತೆ '
      'ಹೋಲಿಸುತ್ತದೆ. ಅದು ಈ ಡಿವೈಸ್‌ನಲ್ಲೇ ಇರುತ್ತದೆ.';
  String get balanceNow => 'ಈಗಿನ ಬ್ಯಾಲೆನ್ಸ್';
  String get balanceUnclear => '12,450 ರಂತಹ ಮೊತ್ತ ನಮೂದಿಸಿ';
  String get balanceSay => 'ಮಾತಿನಲ್ಲಿ ಹೇಳಿ';
  String get balanceSave => 'ಬ್ಯಾಲೆನ್ಸ್ ಸೇವ್ ಮಾಡಿ';
  String get balancesForget => 'ದಾಖಲಾದ ಬ್ಯಾಲೆನ್ಸ್ ಅಳಿಸಿ';
  String get balancesForgotten => 'ದಾಖಲಾದ ಬ್ಯಾಲೆನ್ಸ್‌ಗಳನ್ನು ಅಳಿಸಲಾಗಿದೆ.';
  String coverageTally(int count, String total) =>
      '$count ${count == 1 ? 'ಪೇಮೆಂಟ್' : 'ಪೇಮೆಂಟ್‌ಗಳು'} · $total';
  String balanceFirst(String balance) =>
      'ಬ್ಯಾಲೆನ್ಸ್ ದಾಖಲಾಗಿದೆ: $balance. ಏನು ಬಿಟ್ಟುಹೋಗಿದೆ ಎಂದು ನೋಡಲು ನಂತರ ಮತ್ತೆ ಹೋಲಿಸಿ.';
  String balanceGap(String amount, String since) => '$since ರಿಂದ $amount ಗೆ ಲೆಕ್ಕ ಸಿಗುತ್ತಿಲ್ಲ';
  String balanceMore(String amount, String since) =>
      '$since ರಿಂದ, ದಾಖಲಾಗಿದ್ದಕ್ಕಿಂತ $amount ಹೆಚ್ಚು ಬಂದಿದೆ';
  String balanceFits(String since) => '$since ರಿಂದ ಎಲ್ಲದಕ್ಕೂ ಲೆಕ್ಕ ಸಿಕ್ಕಿದೆ';
  String sourceName(EntrySource source) => switch (source) {
    EntrySource.alert => 'ಪೇಮೆಂಟ್ ಅಲರ್ಟ್‌ಗಳು',
    EntrySource.screenshot => 'ಸ್ಕ್ರೀನ್‌ಶಾಟ್‌ಗಳು',
    EntrySource.voice => 'ಮಾತಿನಲ್ಲಿ',
    EntrySource.manual => 'ನೀವು ಸೇರಿಸಿದ್ದು',
    EntrySource.statement => 'ಸ್ಟೇಟ್‌ಮೆಂಟ್‌ಗಳು',
    EntrySource.message => 'ಮೆಸೇಜ್‌ಗಳು',
    EntrySource.import => 'ಇಂಪೋರ್ಟ್ ಮಾಡಿದ್ದು',
  };
  String get alertsNotRunning =>
      'ಪೇಮೆಂಟ್ ಅಲರ್ಟ್‌ಗಳು ಆಫ್ ಆಗಿವೆ. ಬಿಟ್ಟುಹೋದ ಪೇಮೆಂಟ್‌ಗಳನ್ನು ನೀವೇ ಸೇರಿಸಿ.';
  String lastAlert(String when) => 'ಕೊನೆಯ ಪೇಮೆಂಟ್ ಅಲರ್ಟ್ ದಾಖಲಾಗಿದ್ದು: $when.';
  String unreadAlerts(int count) => count == 1
      ? '1 ಪೇಮೆಂಟ್ ಅಲರ್ಟ್ ಓದಲು ಆಗಲಿಲ್ಲ. ಆ ಪೇಮೆಂಟ್ ಅನ್ನು ನೀವೇ ಸೇರಿಸಿ.'
      : '$count ಪೇಮೆಂಟ್ ಅಲರ್ಟ್‌ಗಳನ್ನು ಓದಲು ಆಗಲಿಲ್ಲ. ಆ ಪೇಮೆಂಟ್‌ಗಳನ್ನು ನೀವೇ ಸೇರಿಸಿ.';
  String droppedAlerts(int count) => count == 1
      ? '1 ಅಲರ್ಟ್ ತಪ್ಪಿಹೋಗಿದೆ. ಯಾವುದಾದರೂ ಪೇಮೆಂಟ್ ಬಿಟ್ಟುಹೋಗಿದೆಯೇ ನೋಡಿ.'
      : '$count ಅಲರ್ಟ್‌ಗಳು ತಪ್ಪಿಹೋಗಿವೆ. ಯಾವುದಾದರೂ ಪೇಮೆಂಟ್ ಬಿಟ್ಟುಹೋಗಿದೆಯೇ ನೋಡಿ.';
  String get today => 'ಇಂದು';
  String get transactions => 'ವಹಿವಾಟು';
  String get save => 'ಉಳಿತಾಯ';
  String get settings => 'ಸೆಟ್ಟಿಂಗ್‌ಗಳು';
  String get recordedSpend => 'ದಾಖಲಾದ ಖರ್ಚು';
  String get week => 'ವಾರ';
  String get month => 'ತಿಂಗಳು';
  String get addExpense => 'ಖರ್ಚು ಸೇರಿಸಿ';
  String get addScreenshot => 'ಸ್ಕ್ರೀನ್‌ಶಾಟ್‌ನಿಂದ ಸೇರಿಸಿ';
  String get addFile => 'PDF, CSV ಅಥವಾ Excel ನಿಂದ ಸೇರಿಸಿ';
  String get addMessage => 'ಮೆಸೇಜ್‌ನಿಂದ ಸೇರಿಸಿ';
  String get addVoice => 'ಮಾತಿನಲ್ಲಿ ಹೇಳಿ ಸೇರಿಸಿ';
  String get emptyTitle => 'ಇನ್ನೂ ಯಾವುದೇ ಖರ್ಚು ದಾಖಲಾಗಿಲ್ಲ';
  String get emptyBody =>
      'ಮೊದಲ ಖರ್ಚು ಸೇರಿಸಿ, ಅದು ₹20 ರ ಟೀ ಆದರೂ ಸರಿ. ನಿಮ್ಮ ವಾರ ಇಲ್ಲಿಂದ ಶುರುವಾಗುತ್ತದೆ.';
  String get recent => 'ಇತ್ತೀಚಿನ ವಹಿವಾಟು';
  String get viewAll => 'ಎಲ್ಲ ನೋಡಿ';
  String get insights => 'ವಿಶ್ಲೇಷಣೆ';
  String get insightsEmptyTitle => 'ಹಣ ಎಲ್ಲಿ ಹೋಗುತ್ತಿದೆ ನೋಡಿ';
  String get insightsEmptyBody =>
      'ಒಂದು ಖರ್ಚು ಅಥವಾ ಬ್ಯಾಂಕ್ ಸ್ಟೇಟ್‌ಮೆಂಟ್ ಸೇರಿಸಿ. ಆಮೇಲೆ ಈ ಪುಟದಲ್ಲಿ ಪೇಮೆಂಟ್ ಆ್ಯಪ್, ಕೆಟಗರಿ ಮತ್ತು '
      'ಸಮಯದ ಪ್ರಕಾರ ನಿಮ್ಮ ಖರ್ಚು ಕಾಣುತ್ತದೆ.';
  String get nothingInPeriod => 'ಈ ಅವಧಿಯಲ್ಲಿ ಯಾವುದೇ ಖರ್ಚು ದಾಖಲಾಗಿಲ್ಲ.';
  String get askMoney => 'ನಿಮ್ಮ ಖರ್ಚನ್ನು ಕೇಳಿ';
  String get askMoneyDetail =>
      'ಎಲ್ಲಿಂದ ಶುರು ಮಾಡಬೇಕು, ಏನು ಹೆಚ್ಚಾಯಿತು, ಯಾವುದು ಮತ್ತೆ ಮತ್ತೆ ಬರುತ್ತಿದೆ. ಈ ಪುಟ ಇಂಗ್ಲಿಷ್‌ನಲ್ಲಿದೆ.';
  String get earlierPeriod => 'ಹಿಂದಿನ ಅವಧಿ';
  String get laterPeriod => 'ಮುಂದಿನ ಅವಧಿ';
  String get byApp => 'ಪೇಮೆಂಟ್ ಆ್ಯಪ್ ಪ್ರಕಾರ';
  String get byCategory => 'ಕೆಟಗರಿ ಪ್ರಕಾರ';
  String get topPlaces => 'ಹೆಚ್ಚು ಖರ್ಚಾಗಿದ್ದು ಎಲ್ಲಿ';
  String get notKnown => 'ಗೊತ್ತಿಲ್ಲ';
  String get nameTheApp =>
      'ಯಾವ ಆ್ಯಪ್ ಬಳಸಿದಿರಿ ಎಂದು ಸ್ಟೇಟ್‌ಮೆಂಟ್‌ನಲ್ಲಿ ಇರುವುದು ಅಪರೂಪ. ಅದನ್ನು ಸೇರಿಸಲು “ಗೊತ್ತಿಲ್ಲ” '
      'ಟ್ಯಾಪ್ ಮಾಡಿ, ಒಂದು ಪೇಮೆಂಟ್ ತೆರೆಯಿರಿ ಮತ್ತು “ವಿವರ ಬದಲಿಸಿ” ಟ್ಯಾಪ್ ಮಾಡಿ. ಒಂದೇ ಫೈಲ್‌ನ ಎಲ್ಲ '
      'ಪೇಮೆಂಟ್‌ಗಳಿಗೆ “ಪೇಮೆಂಟ್ ವಿಧಾನ” ಒಂದೇ ಬಾರಿಗೆ ಆಯ್ಕೆ ಮಾಡಬಹುದು.';
  String get workedOutHere => 'PaisaPilot ನಲ್ಲಿ ದಾಖಲಾದ ಮಾಹಿತಿಯಿಂದ, ಈ ಡಿವೈಸ್‌ನಲ್ಲೇ ಮಾಡಿದ ಲೆಕ್ಕ.';
  String soFar(String period) => '$period, ಇಲ್ಲಿಯವರೆಗೆ';
  String payments(int count) => count == 1 ? '1 ಪೇಮೆಂಟ್' : '$count ಪೇಮೆಂಟ್‌ಗಳು';
  String comparedWith(String amount, int way, String before, {required bool sameDays}) {
    if (way == 0) return sameDays ? '$before ಅವಧಿಯ ಇದೇ ದಿನಗಳಷ್ಟೇ ಖರ್ಚು' : '$before ಅವಧಿಯಷ್ಟೇ ಖರ್ಚು';
    final than = sameDays ? '$before ಅವಧಿಯ ಇದೇ ದಿನಗಳಿಗಿಂತ' : '$before ಅವಧಿಗಿಂತ';
    return '$than $amount ${way > 0 ? 'ಹೆಚ್ಚು' : 'ಕಡಿಮೆ'}';
  }

  String get howTotal => 'ಈ ಒಟ್ಟು ಮೊತ್ತವನ್ನು ಹೇಗೆ ಲೆಕ್ಕ ಹಾಕಲಾಗಿದೆ';
  String get notInTotal => 'ಈ ಒಟ್ಟು ಮೊತ್ತಕ್ಕೆ ಸೇರದವು';
  String smallRepeats(String shop, int count, String limit, String amount) =>
      '$shop: $limit ಅಥವಾ ಅದಕ್ಕಿಂತ ಕಡಿಮೆ ಮೊತ್ತದ $count ಪೇಮೆಂಟ್‌ಗಳು, ಒಟ್ಟು $amount.';
  String grewMost(String category, String amount) => '$category: ಅತಿ ಹೆಚ್ಚು ಏರಿಕೆ, $amount.';
  String waitingNotCounted(int count) => count == 1
      ? '1 ಎಂಟ್ರಿ ಪರಿಶೀಲನೆಗೆ ಬಾಕಿ ಇದೆ, ಖರ್ಚಿಗೆ ಸೇರಿಲ್ಲ.'
      : '$count ಎಂಟ್ರಿಗಳು ಪರಿಶೀಲನೆಗೆ ಬಾಕಿ ಇವೆ, ಖರ್ಚಿಗೆ ಸೇರಿಲ್ಲ.';
  List<String> get categories => const [
    'ಊಟ-ತಿಂಡಿ',
    'ಪ್ರಯಾಣ',
    'ದಿನಸಿ',
    'ಶಾಪಿಂಗ್',
    'ಬಿಲ್‌ಗಳು',
    'ಆರೋಗ್ಯ',
    'ಶಿಕ್ಷಣ',
    'ಮನರಂಜನೆ',
    'ಇತರೆ',
    'ಕೆಟಗರಿ ಇಲ್ಲ',
  ];
  String get otherUpi => 'ಇತರೆ UPI';
  String get card => 'ಕಾರ್ಡ್';
  String get cash => 'ನಗದು';
  String get bankTransfer => 'ಬ್ಯಾಂಕ್ ಟ್ರಾನ್ಸ್‌ಫರ್';
  String get otherWay => 'ಇತರೆ';
  String get unknownWay => 'ಗೊತ್ತಿಲ್ಲ';
  String get paidViaLabel => 'ಪೇಮೆಂಟ್ ವಿಧಾನ';
  String get anotherApp => 'ಬೇರೆ ಆ್ಯಪ್';
  String get newExpense => 'ಹೊಸ ಖರ್ಚು';
  String get amountInRupees => 'ಮೊತ್ತ, ರೂಪಾಯಿಗಳಲ್ಲಿ';
  String get amountError => '250 ಅಥವಾ 99.50 ರಂತಹ ಮೊತ್ತ ನಮೂದಿಸಿ';
  String get whereSpent => 'ಎಲ್ಲಿ ಖರ್ಚು ಮಾಡಿದಿರಿ?';
  String get whereError => 'ಅಂಗಡಿ ಹೆಸರು ಅಥವಾ ಟಿಪ್ಪಣಿ ನಮೂದಿಸಿ';
  String get category => 'ಕೆಟಗರಿ';
  String get saveExpense => 'ಖರ್ಚು ಸೇವ್ ಮಾಡಿ';
  String added(String amount) => '$amount ಸೇರಿಸಲಾಗಿದೆ.';
  String optionalLabel(String label) => '$label (ಕಡ್ಡಾಯವಲ್ಲ)';
  String get editTitle => 'ವಹಿವಾಟು ಬದಲಿಸಿ';
  String get name => 'ಹೆಸರು';
  String get nameError => 'ಹೆಸರು ನಮೂದಿಸಿ';
  String alsoForOthers(int count) => count == 1
      ? 'ಇದರ ಜೊತೆ ಸೇರಿಸಿದ ಇನ್ನೂ 1 ಪೇಮೆಂಟ್‌ಗೂ ಇದನ್ನೇ ಬಳಸಿ'
      : 'ಇದರ ಜೊತೆ ಸೇರಿಸಿದ ಇತರ $count ಪೇಮೆಂಟ್‌ಗಳಿಗೂ ಇದನ್ನೇ ಬಳಸಿ';
  String get alsoForOthersNote => 'ಪೇಮೆಂಟ್ ವಿಧಾನ ಇಲ್ಲದ ಪೇಮೆಂಟ್‌ಗಳಿಗೆ ಮಾತ್ರ.';
  String get fixedByAlert =>
      'ಮೊತ್ತ ಮತ್ತು ದಿನ ಪೇಮೆಂಟ್ ಅಲರ್ಟ್‌ನಿಂದ ಬಂದಿವೆ, ಹಾಗಾಗಿ ಅವು ಬದಲಾಗುವುದಿಲ್ಲ.';
  String get fixedByRecords =>
      'ಮೊತ್ತ ಮತ್ತು ದಿನ ಒಂದಕ್ಕಿಂತ ಹೆಚ್ಚು ದಾಖಲೆಗಳಿಂದ ಬಂದಿವೆ, ಹಾಗಾಗಿ ಅವು ಬದಲಾಗುವುದಿಲ್ಲ.';
  String get saveChanges => 'ಬದಲಾವಣೆ ಸೇವ್ ಮಾಡಿ';
  String get review => 'ಪರಿಶೀಲನೆ';
  String get nothingToCheck => 'ಪರಿಶೀಲಿಸಲು ಏನೂ ಇಲ್ಲ';
  String get allIncluded => 'ನಮಗೆ ಓದಲು ಸಾಧ್ಯವಾದ ಪ್ರತಿ ಪೇಮೆಂಟ್ ನಿಮ್ಮ ಒಟ್ಟು ಖರ್ಚಿನಲ್ಲಿದೆ.';
  String get onlyYou => 'ಇವನ್ನು ನೀವು ಮಾತ್ರ ನಿರ್ಧರಿಸಬಹುದು. ಬೇಕಾದರೆ ಯಾವುದನ್ನಾದರೂ ನಂತರಕ್ಕೆ ಬಿಡಿ.';
  String get searchHint => 'ಅಂಗಡಿ ಅಥವಾ ಮೊತ್ತ ಹುಡುಕಿ';
  String get all => 'ಎಲ್ಲ';
  String get expenses => 'ಖರ್ಚುಗಳು';
  String get refunds => 'ರಿಫಂಡ್‌ಗಳು';
  String get noMatches => 'ಅಂತಹ ವಹಿವಾಟು ಸಿಗಲಿಲ್ಲ';
  String get clearSearch => 'ಹುಡುಕಾಟ ಮತ್ತು ಫಿಲ್ಟರ್ ತೆಗೆಯಿರಿ';
  String get whenPaid => 'ದಿನಾಂಕ';
  String get chooseDates => 'ದಿನಾಂಕಗಳನ್ನು ಆರಿಸಿ';
  String get resetFilters => 'ಫಿಲ್ಟರ್ ತೆಗೆಯಿರಿ';
  String cameBack(String amount) =>
      '$amount ಬೇರೆ ಪೇಮೆಂಟ್‌ಗಳಿಗೆ ವಾಪಸ್ ಬಂದಿದೆ, ಆದ್ದರಿಂದ ಈ ಭಾಗಗಳ ಮೊತ್ತ ಒಟ್ಟಿಗಿಂತ ಹೆಚ್ಚು.';
  String spent(String amount) => '$amount ಖರ್ಚು';
  String get recorded => 'ದಾಖಲಾಗಿದೆ';
  String get samePayment => 'ಅದೇ ಪೇಮೆಂಟ್';
  String get duplicate => 'ಡೂಪ್ಲಿಕೇಟ್';
  String get pending => 'ಪೆಂಡಿಂಗ್';
  String get failed => 'ವಿಫಲ';
  String get needsCategory => 'ಖರ್ಚಿಗೆ ಸೇರಿದೆ, ಕೆಟಗರಿ ಬೇಕು';
  String get maybeDuplicate => 'ಡೂಪ್ಲಿಕೇಟ್ ಇರಬಹುದು, ಖರ್ಚಿಗೆ ಸೇರಿಲ್ಲ';
  String get maybeFailed => 'ಪೇಮೆಂಟ್ ಆಗಿಲ್ಲದಿರಬಹುದು, ಖರ್ಚಿಗೆ ಸೇರಿಲ್ಲ';
  String get refundAlone => 'ರಿಫಂಡ್‌ನ ಖರೀದಿ ಸಿಕ್ಕಿಲ್ಲ, ಖರ್ಚಿನಿಂದ ಕಳೆದಿಲ್ಲ';
  String get entryRemoved => 'ಈ ಎಂಟ್ರಿಯನ್ನು ತೆಗೆದುಹಾಕಲಾಗಿದೆ.';
  @override
  String get notTransaction => 'ಇದು ವಹಿವಾಟು ಅಲ್ಲ';
  @override
  String newIn(String version) => 'v$version ನಲ್ಲಿ ಹೊಸದು';
  @override
  String get newShops =>
      'ಬ್ಯಾಂಕ್ ಡೆಬಿಟ್‌ನಲ್ಲಿ ಗ್ಯಾರೇಜ್, ಔಷಧಿ ಅಂಗಡಿ ಅಥವಾ ಕಿರಾಣಿ ಅಂಗಡಿಯಂತಹ ವ್ಯಾಪಾರದ ಹೆಸರು ಸ್ಪಷ್ಟವಾಗಿದ್ದರೆ, ಅದು ಈಗ ಕೇಳದೆಯೇ ಖರ್ಚಿಗೆ ಸೇರುತ್ತದೆ. ಒಬ್ಬ ವ್ಯಕ್ತಿಯ ಹೆಸರಿಗೆ ಆದ ಡೆಬಿಟ್ ಈಗಲೂ ಕೇಳುತ್ತದೆ. ಹಾಗಾಗಿ ಹಿಂದಿನ ಮೊತ್ತಗಳು ಹೆಚ್ಚಾಗಬಹುದು.';
  @override
  String get newRefunds =>
      'ರಿಫಂಡ್ ಈಗ ಅದರ ಖರೀದಿಯೊಂದಿಗೆ ಹೊಂದಿಸಲ್ಪಡುತ್ತದೆ. ಒಂದೇ ಪೇಮೆಂಟ್ ಎರಡು ಸಲ ವರದಿಯಾದರೆ ಒಂದೇ ಸಲ ಎಣಿಸಲಾಗುತ್ತದೆ. ಖರ್ಚಿಗಿಂತ ರಿಫಂಡ್ ಹೆಚ್ಚಿರುವ ದಿನದ ಮೊತ್ತ ಮೈನಸ್‌ನಲ್ಲಿ ಕಾಣುತ್ತದೆ. ಹಾಗಾಗಿ ಹಿಂದಿನ ಮೊತ್ತಗಳು ಕಡಿಮೆಯಾಗಬಹುದು.';
  @override
  String get newMissing =>
      'ಬ್ಯಾಂಕ್ ಸ್ಟೇಟ್‌ಮೆಂಟ್ ತೆರೆದ ನಂತರ, ಕಳೆದ 7 ಅಥವಾ 30 ದಿನಗಳಲ್ಲಿ ನಿಮ್ಮ ಲೆಕ್ಕದಲ್ಲಿ ಇಲ್ಲದ ಪೇಮೆಂಟ್‌ಗಳನ್ನು ಈಗ ಹುಡುಕಬಹುದು. ಯಾವುದನ್ನು ಸೇರಿಸಬೇಕೆಂದು ನೀವೇ ಆಯ್ಕೆ ಮಾಡುತ್ತೀರಿ. ಸೇರಿಸಿದ್ದನ್ನು ಒಂದೇ ಸಲಕ್ಕೆ ತೆಗೆಯಬಹುದು.';
  @override
  String get newPlace =>
      'ತಾನಾಗಿ ಓದಿದ ಪೇಮೆಂಟ್ ಅನ್ನು ಎಲ್ಲಿ ಖರ್ಚು ಮಾಡಿದಿರಿ ಎಂದು ಈಗ ಬರೆಯಬಹುದು. ಇದು ಕಡ್ಡಾಯವಲ್ಲ. ಮುಂದಿನ ಸಲ ಅದೇ ಹೆಸರನ್ನು ಮತ್ತೆ ತೋರಿಸುತ್ತದೆ.';
  @override
  String get newFood =>
      'ಇನ್ನಷ್ಟು ಊಟದ ಜಾಗಗಳಿಗೆ ಈಗ ತಾನಾಗಿ ಕೆಟಗರಿ ಬರುತ್ತದೆ. ಒಂದು ಅಂಗಡಿಗೆ ಯಾವಾಗಲೂ ಒಂದೇ ಕೆಟಗರಿ ಆಯ್ಕೆ ಮಾಡಿದ್ದರೆ, ಅದರ ಬ್ಯಾಂಕ್ ಡೆಬಿಟ್‌ಗಳು ಈಗ ಕೇಳದೆಯೇ ಸೇರುತ್ತವೆ. ಹಾಗಾಗಿ ಹಿಂದಿನ ಮೊತ್ತಗಳು ಹೆಚ್ಚಾಗಬಹುದು.';
  @override
  String get newAdverts =>
      'PaisaPilot ಈಗ ವೋಚರ್ ಮತ್ತು ಬಹುಮಾನಗಳ ಜಾಹೀರಾತುಗಳನ್ನು ಪಾವತಿ ಎಂದು ತಪ್ಪಾಗಿ ತಿಳಿಯುವುದಿಲ್ಲ.';
  @override
  String get newDiscard =>
      'ಪರಿಶೀಲನೆಯಲ್ಲಿರುವ ಅಲರ್ಟ್ ನಿಜವಾಗಿ ಪಾವತಿಯೇ ಅಲ್ಲದಿದ್ದರೆ, ಅದನ್ನು ತೆರೆದು “$notTransaction” ಒತ್ತಿ. ಅದನ್ನು ಹಿಂಪಡೆಯಲೂಬಹುದು.';
  @override
  String get newOpening =>
      'ಆ್ಯಪ್ ತೆರೆಯುವಾಗ ಈಗ ಸುಮಾರು ಒಂದು ಸೆಕೆಂಡ್ ಇಡೀ ಪರದೆಯಲ್ಲಿ ಅದರ ಲೋಗೋ ಕಾಣಿಸುತ್ತದೆ. ಫೋನ್‌ನಲ್ಲಿ ಅನಿಮೇಶನ್‌ಗಳು ಆಫ್ ಆಗಿದ್ದರೆ ಆ್ಯಪ್ ನೇರವಾಗಿ ತೆರೆಯುತ್ತದೆ.';
  @override
  String get gotIt => 'ತಿಳಿಯಿತು';
  String get inEnglish => 'ಈ ಪುಟ ಇಂಗ್ಲಿಷ್‌ನಲ್ಲಿದೆ.';
  String get newPrivacy =>
      'ಸೆಟ್ಟಿಂಗ್‌ಗಳಲ್ಲಿ ಈಗ ಗೌಪ್ಯತಾ ನೀತಿ ಇದೆ. ಆ್ಯಪ್ ಏನನ್ನು ಓದುತ್ತದೆ, ಏನನ್ನು ಇಟ್ಟುಕೊಳ್ಳುತ್ತದೆ, ಏನನ್ನು ಕಳುಹಿಸುತ್ತದೆ ಎಂದು ಅದರಲ್ಲಿದೆ. ಇಂಟರ್ನೆಟ್ ಇಲ್ಲದೆಯೂ ಓದಬಹುದು.';
  String get refundTitle => 'ಈ ರಿಫಂಡ್‌ನ ಖರೀದಿ ಸಿಕ್ಕಿಲ್ಲ';
  String get refundDetail =>
      'ಈ ರಿಫಂಡ್ ಹಿಂದಿನ ಯಾವ ಖರೀದಿಯದ್ದು ಎಂದು ಗುರುತಿಸಲು ಆಗಲಿಲ್ಲ. ಖರೀದಿ ಮತ್ತು ರೆಫರೆನ್ಸ್ '
      'ಪರಿಶೀಲಿಸಿ. ನಿಮ್ಮ ಒಟ್ಟು ಖರ್ಚು ಬದಲಾಗಿಲ್ಲ.';
  String get whichOrder => 'ಇದು ಯಾವ ಆರ್ಡರ್‌ನ ರೀಫಂಡ್?';
  String get leaveOut => 'ಖರ್ಚಿನಿಂದ ಕಳೆಯಬೇಡಿ';
  String takenOff(String category) => '$category ಖರ್ಚಿನಿಂದ ಕಳೆಯಲಾಗಿದೆ.';
  String get isDuplicate => 'ಈಗಾಗಲೇ ಖರ್ಚಿಗೆ ಸೇರಿದ ಪೇಮೆಂಟ್‌ನ ಎರಡನೇ ದಾಖಲೆ ಇದು.';
  String get isMerged => 'ಅದೇ ಪೇಮೆಂಟ್‌ನ ಇನ್ನೊಂದು ದಾಖಲೆ ಇದು. ಅದು ಒಮ್ಮೆ ಮಾತ್ರ ಖರ್ಚಿಗೆ ಸೇರಿದೆ.';
  String get isPending => 'ಪೇಮೆಂಟ್ ಪೂರ್ಣವಾಗದ ಹೊರತು ಖರ್ಚಿಗೆ ಸೇರುವುದಿಲ್ಲ.';
  String get isFailed => 'ಪೇಮೆಂಟ್ ವಿಫಲವಾಗಿದೆ, ಹಾಗಾಗಿ ಖರ್ಚಿಗೆ ಸೇರಿಲ್ಲ.';
  String get importedByYou => 'ನೀವು ಇಂಪೋರ್ಟ್ ಮಾಡಿದ್ದು';
  String get oneOff => 'ಒಂದು ಬಾರಿಯ ಖರೀದಿ';
  String get oneOffCostly =>
      'ಇದರ ಬೆಲೆ ಇಲ್ಲಿನ ಸಾಮಾನ್ಯ ಬೆಲೆಯ ಮೂರು ಪಟ್ಟಿಗಿಂತ ಹೆಚ್ಚಿತ್ತು, ಹಾಗಾಗಿ ಇದನ್ನು ಉಳಿತಾಯದ ಸಲಹೆಗಳಿಂದ '
      'ತಾನಾಗಿಯೇ ಕೈಬಿಡಲಾಗಿದೆ.';
  String get oneOffDurable =>
      'ಇದು ತುಂಬಾ ಕಾಲ ಬಾಳಿಕೆ ಬರುವ ವಸ್ತುವಿನ ಖರೀದಿಯಂತೆ ಕಾಣುತ್ತದೆ, ಹಾಗಾಗಿ ಇದನ್ನು ಉಳಿತಾಯದ ಸಲಹೆಗಳಿಂದ '
      'ತಾನಾಗಿಯೇ ಕೈಬಿಡಲಾಗಿದೆ.';
  String get oneOffChosen => 'ಈ ಖರೀದಿಯನ್ನು ಉಳಿತಾಯದ ಸಲಹೆಗಳಿಂದ ಕೈಬಿಡಲು ನೀವು ಆಯ್ಕೆ ಮಾಡಿದ್ದೀರಿ.';
  String get oneOffNot => 'ಈ ಖರೀದಿಯನ್ನು ಉಳಿತಾಯದ ಸಲಹೆಗಳಿಗೆ ಪರಿಗಣಿಸಬಹುದು.';
  String get stillSpending => 'ಆದರೂ ಇದು ಖರ್ಚಿಗೆ ಸೇರುತ್ತದೆ.';
  String get oneOffOut => 'ಉಳಿತಾಯದ ಸಲಹೆಗಳಿಂದ ಕೈಬಿಡಲಾಗಿದೆ.';
  String get oneOffIn => 'ಈಗ ಉಳಿತಾಯದ ಸಲಹೆಗಳಿಗೆ ಪರಿಗಣಿಸಬಹುದು.';
  String get oneOrTwoExpenses => 'ಒಂದು ಖರ್ಚೋ, ಎರಡೋ?';
  String get oneOrTwoRefunds => 'ಒಂದು ರಿಫಂಡೋ, ಎರಡೋ?';
  String anotherRecord(String amount, String merchant, String day, String? time) =>
      'ಇನ್ನೊಂದು ದಾಖಲೆಯಲ್ಲಿ $merchant, $amount, $day${time == null ? '' : ', $time'} ಎಂದಿದೆ. ನೀವು '
      'ನಿರ್ಧರಿಸುವವರೆಗೆ ಈ ದಾಖಲೆ ಖರ್ಚಿಗೆ ಸೇರುವುದಿಲ್ಲ.';
  String get markDuplicate => 'ಇದು ಡೂಪ್ಲಿಕೇಟ್';
  String get leaveRecordOut => 'ಈ ದಾಖಲೆಯನ್ನು ಖರ್ಚಿಗೆ ಸೇರಿಸಬೇಡಿ.';
  String get keepBothExpenses => 'ಎರಡೂ ಖರ್ಚು ಇರಲಿ';
  String get keepBothRefunds => 'ಎರಡೂ ರಿಫಂಡ್ ಇರಲಿ';
  String get refundNeedsPurchase => 'ಈ ರಿಫಂಡ್‌ಗೆ ಹೊಂದುವ ಖರೀದಿ ಇನ್ನೂ ಬೇಕು.';
  String get keepSeparate => 'ಇದನ್ನು ಬೇರೆ ವಹಿವಾಟಾಗಿ ಇಡಿ.';
  String weekTotal(String amount) => 'ವಾರದ ಒಟ್ಟು ಖರ್ಚು $amount';
  String savedWeekTotal(String amount) => 'ಸೇವ್ ಆಗಿದೆ. ವಾರದ ಒಟ್ಟು ಖರ್ಚು $amount.';
  String get whatFor => 'ಈ ಖರ್ಚು ಯಾವುದಕ್ಕೆ?';
  String get alreadyCounted =>
      'ಇದು “ಕೆಟಗರಿ ಇಲ್ಲ” ಎಂದು ಈಗಾಗಲೇ ನಿಮ್ಮ ಒಟ್ಟು ಖರ್ಚಿನಲ್ಲಿದೆ. ಸರಿಯಾದ ಕೆಟಗರಿ ಆಯ್ಕೆ ಮಾಡಿ.';
  String get pickedByName => 'ಹೆಸರು ನೋಡಿ ಈ ಫೋನ್‌ನಲ್ಲೇ ಆಯ್ಕೆ ಮಾಡಿದ್ದು. ತಪ್ಪಿದ್ದರೆ ಬದಲಿಸಿ.';
  String get pickedByRule => 'ನೆನಪಿಡಲು ನೀವು ಹೇಳಿದ್ದರಿಂದ ಆಯ್ಕೆ ಮಾಡಿದ್ದು.';
  String get chosenByYou => 'ನೀವು ಆಯ್ಕೆ ಮಾಡಿದ್ದು.';
  String always(String merchant) => '$merchant ಗೆ ಯಾವಾಗಲೂ ಇದೇ ಕೆಟಗರಿ ಬಳಸಿ';
  String get alwaysNote =>
      'ಇವರ ಹಳೆಯ ಮತ್ತು ಹೊಸ ಇತರ ಪೇಮೆಂಟ್‌ಗಳಿಗೂ ಇದೇ ಕೆಟಗರಿ ಬರುತ್ತದೆ. ನೀವೇ ಆಯ್ಕೆ ಮಾಡಿದ ಕೆಟಗರಿ '
      'ಬದಲಾಗುವುದಿಲ್ಲ. ಇದು ಈ ಫೋನ್‌ನಲ್ಲಿ ಮಾತ್ರ ನೆನಪಿರುತ್ತದೆ.';
  String get saveCategory => 'ಕೆಟಗರಿ ಸೇವ್ ಮಾಡಿ';
  String savedIn(String category) => '$category ಅಡಿಯಲ್ಲಿ ಸೇವ್ ಆಗಿದೆ.';
  String filesWaiting(int count) => count == 1 ? '1 ಫೈಲ್ ಬಾಕಿ ಇದೆ' : '$count ಫೈಲ್‌ಗಳು ಬಾಕಿ ಇವೆ';
  String get filesWaitingNote =>
      'ನೀವು ಒಪ್ಪಿಗೆ ಕೊಡುವವರೆಗೆ ಏನನ್ನೂ ಕಳುಹಿಸುವುದಿಲ್ಲ. ಅವನ್ನು ಓದಿಸಿ, ಅಥವಾ ವಿವರಗಳನ್ನು ನೀವೇ ನಮೂದಿಸಿ.';
  String checkEntries(int count) =>
      count == 1 ? '1 ಎಂಟ್ರಿ ಪರಿಶೀಲಿಸಿ' : '$count ಎಂಟ್ರಿಗಳನ್ನು ಪರಿಶೀಲಿಸಿ';
  String afterRefund(String amount) => '$amount ರಿಫಂಡ್ ಕಳೆದ ನಂತರ';

  String whatWas(String amount) => '$amount ಯಾವುದಕ್ಕಾಗಿ?';
  String get askPrivate => 'ಒಂದು ಪೇಮೆಂಟ್‌ಗೆ ನಿಮ್ಮ ಉತ್ತರ ಬೇಕು';
  String get askType => 'ಬರೆಯಿರಿ';
  String askAlways(String category) => 'ಯಾವಾಗಲೂ $category';
  String get askUnsure =>
      'ಇದಕ್ಕೆ ಯಾವ ವರ್ಗವೂ ಹೊಂದಲಿಲ್ಲ. ಒಂದನ್ನು ಆರಿಸಿ, ಅಥವಾ ಎಲ್ಲವನ್ನೂ ನೋಡಲು ಟ್ಯಾಪ್ ಮಾಡಿ.';
  String get askNotSaved => 'ಇನ್ನೂ ಸೇವ್ ಆಗಿಲ್ಲ. ಮುಗಿಸಲು ಟ್ಯಾಪ್ ಮಾಡಿ.';
  String get askWaiting => 'ಒಂದು ಪೇಮೆಂಟ್ ಅಲರ್ಟ್ ಕಾಯುತ್ತಿದೆ';
  String get askWaitingBody => 'ಅದನ್ನು ಸೇವ್ ಮಾಡಲು PaisaPilot ತೆರೆಯಿರಿ.';
  String get amountHidden => 'ಮೊತ್ತ ಮರೆಮಾಡಲಾಗಿದೆ';
  String asideThisWeek(String amount) => 'ಈ ವಾರ $amount ತೆಗೆದಿಡಲಾಗಿದೆ';
  String get widgetNoGoal => 'PaisaPilot ನಲ್ಲಿ ಗುರಿ ಇಡಿ';
}
