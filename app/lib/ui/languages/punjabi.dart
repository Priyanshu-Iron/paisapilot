// ignore_for_file: annotate_overrides
import '../../domain/calendar.dart';
import '../../domain/entry.dart';
import '../../domain/setup.dart';
import 'safety_in_english.dart';

/// No Punjabi reader has checked this yet. Names of months and days are from CLDR.
class Punjabi extends SafetyInEnglish {
  const Punjabi();

  AppLanguage get language => AppLanguage.punjabi;
  DateNames get dates => const DateNames(
    months: [
      'ਜਨਵਰੀ',
      'ਫ਼ਰਵਰੀ',
      'ਮਾਰਚ',
      'ਅਪ੍ਰੈਲ',
      'ਮਈ',
      'ਜੂਨ',
      'ਜੁਲਾਈ',
      'ਅਗਸਤ',
      'ਸਤੰਬਰ',
      'ਅਕਤੂਬਰ',
      'ਨਵੰਬਰ',
      'ਦਸੰਬਰ',
    ],
    short: ['ਜਨ', 'ਫ਼ਰ', 'ਮਾਰਚ', 'ਅਪ੍ਰੈ', 'ਮਈ', 'ਜੂਨ', 'ਜੁਲਾ', 'ਅਗ', 'ਸਤੰ', 'ਅਕਤੂ', 'ਨਵੰ', 'ਦਸੰ'],
    weekdays: ['ਸੋਮ', 'ਮੰਗਲ', 'ਬੁੱਧ', 'ਵੀਰ', 'ਸ਼ੁੱਕਰ', 'ਸ਼ਨੀ', 'ਐਤ'],
  );

  String get conflictSummary => 'ਜਾਣਕਾਰੀ ਮੇਲ ਨਹੀਂ ਖਾਂਦੀ, ਖਰਚੇ ਵਿੱਚ ਸ਼ਾਮਲ ਨਹੀਂ';
  String get shakySummary => 'ਸਾਫ਼ ਨਹੀਂ ਪੜ੍ਹਿਆ ਗਿਆ, ਅਜੇ ਸ਼ਾਮਲ ਨਹੀਂ';
  String get shakyTitle => 'ਕੀ ਇਹ ਸਹੀ ਹੈ?';
  String get shakyHelp =>
      'ਇਸਦਾ ਕੁਝ ਹਿੱਸਾ ਸਾਫ਼ ਨਹੀਂ ਸੀ, ਇਸ ਲਈ ਇਹ ਕੁੱਲ ਖਰਚੇ ਵਿੱਚ ਸ਼ਾਮਲ ਨਹੀਂ ਹੈ। ਰਕਮ ਅਤੇ ਦਿਨ ਦੇਖ ਲਓ।';
  String get shakyRight => 'ਹਾਂ, ਸ਼ਾਮਲ ਕਰੋ';
  String get shakyFix => 'ਬਦਲੋ';
  String get shakyRemove => 'ਹਟਾਓ';
  String get unclearType => 'ਕਿਸਮ ਚੁਣੋ, ਖਰਚੇ ਵਿੱਚ ਸ਼ਾਮਲ ਨਹੀਂ';
  String get transaction => 'ਲੈਣ-ਦੇਣ';
  String get partyUnknown => 'ਨਾਮ ਨਹੀਂ ਮਿਲਿਆ';
  String get chooseType => 'ਕੀ ਹੋਇਆ ਸੀ?';
  String get changeType => 'ਲੈਣ-ਦੇਣ ਦੀ ਕਿਸਮ ਬਦਲੋ';
  String get typeHelp => 'ਆਪਣੀ ਪੇਮੈਂਟ ਐਪ ਵਿੱਚ ਦੇਖੋ। ਸਿਰਫ਼ ਖਰੀਦਦਾਰੀ ਹੀ ਖਰਚੇ ਵਿੱਚ ਜੁੜਦੀ ਹੈ।';
  String get conflictHelp =>
      'ਜਾਣਕਾਰੀ ਮੇਲ ਨਹੀਂ ਖਾਂਦੀ। ਪੇਮੈਂਟ ਐਪ ਵਿੱਚ ਰਕਮ ਅਤੇ ਰੈਫ਼ਰੈਂਸ ਦੇਖੋ। ਸਿਰਫ਼ ਉਹੀ ਚੁਣੋ ਜਿਸਦਾ ਤੁਹਾਨੂੰ '
      'ਪੱਕਾ ਪਤਾ ਹੈ।';
  String get receivedMoney => 'ਪੈਸੇ ਆਏ';
  String get transferMoney => 'ਪੈਸੇ ਭੇਜੇ ਜਾਂ ਉਧਾਰ ਮੋੜਿਆ';
  String get purchase => 'ਖਰੀਦਦਾਰੀ';
  String get outgoing => 'ਪੈਸੇ ਗਏ';
  String get refundType => 'ਰਿਫੰਡ';
  String get notSpent => 'ਖਰਚੇ ਵਿੱਚ ਸ਼ਾਮਲ ਨਹੀਂ';
  String get gotMoney => 'ਮੈਨੂੰ ਪੈਸੇ ਮਿਲੇ';
  String get sentMoney => 'ਮੈਂ ਪੈਸੇ ਭੇਜੇ ਜਾਂ ਉਧਾਰ ਮੋੜਿਆ (ਖਰਚਾ ਨਹੀਂ)';
  String get bought => 'ਮੈਂ ਖਰੀਦਦਾਰੀ ਕੀਤੀ';
  String get wentThrough => 'ਕੀ ਪੇਮੈਂਟ ਹੋ ਗਈ ਸੀ?';
  String get checkStatus => 'ਆਪਣੀ ਪੇਮੈਂਟ ਐਪ ਵਿੱਚ ਸਟੇਟਸ ਦੇਖੋ।';
  String get succeeded => 'ਹਾਂ, ਹੋ ਗਈ ਸੀ';
  String get didFail => 'ਪੇਮੈਂਟ ਫੇਲ੍ਹ ਹੋ ਗਈ';
  String get later => 'ਬਾਅਦ ਵਿੱਚ ਤੈਅ ਕਰੋ';
  String get typeSaved => 'ਸੇਵ ਹੋ ਗਿਆ। ਤੁਹਾਡਾ ਕੁੱਲ ਖਰਚਾ ਅੱਪਡੇਟ ਹੋ ਗਿਆ ਹੈ।';
  String get paymentRef => 'ਰੈਫ਼ਰੈਂਸ';
  String get fromAlert => 'ਪੇਮੈਂਟ ਅਲਰਟ ਤੋਂ';
  String get fromScreenshot => 'ਸਕ੍ਰੀਨਸ਼ਾਟ ਤੋਂ ਪੜ੍ਹਿਆ ਗਿਆ';
  String get fromVoice => 'ਬੋਲ ਕੇ ਦੱਸਿਆ ਗਿਆ';
  String get fromStatement => 'ਸਟੇਟਮੈਂਟ ਤੋਂ ਪੜ੍ਹਿਆ ਗਿਆ';
  String get fromMessage => 'ਮੈਸੇਜ ਤੋਂ ਪੜ੍ਹਿਆ ਗਿਆ';
  String reportedBy(String name) => '$name ਨੇ ਦੱਸਿਆ';
  String get edit => 'ਐਡਿਟ ਕਰੋ';
  String get recordedAs => 'ਰਿਕਾਰਡ ਵਿੱਚ ਨਾਮ:';
  String get back => 'ਪਿੱਛੇ ਜਾਓ';
  String get saveFailed =>
      'ਇਹ ਇਸ ਫ਼ੋਨ ਵਿੱਚ ਸੇਵ ਨਹੀਂ ਹੋ ਸਕਿਆ, ਇਸ ਲਈ ਕੁਝ ਨਹੀਂ ਬਦਲਿਆ। ਸਟੋਰੇਜ ਦੇਖੋ ਅਤੇ ਫਿਰ ਕੋਸ਼ਿਸ਼ ਕਰੋ।';
  String get undo => 'ਅਣਕੀਤਾ ਕਰੋ';
  String get retry => 'ਫਿਰ ਕੋਸ਼ਿਸ਼ ਕਰੋ';
  String get invalidGoal =>
      'ਸੇਵ ਕੀਤਾ ਟੀਚਾ ਪੜ੍ਹਿਆ ਨਹੀਂ ਜਾ ਸਕਿਆ। ਇਸਦੀ ਥਾਂ ਨਵਾਂ ਟੀਚਾ ਰੱਖੋ। ਤੁਹਾਡੀਆਂ ਐਂਟਰੀਆਂ ’ਤੇ ਕੋਈ ਅਸਰ '
      'ਨਹੀਂ ਪਿਆ।';
  String get cancel => 'ਰੱਦ ਕਰੋ';
  String get chooseLanguage => 'ਭਾਸ਼ਾ ਚੁਣੋ';
  String get languageCoverage =>
      'ਰੋਜ਼ ਵਰਤਣ ਵਾਲੀਆਂ ਸਕ੍ਰੀਨਾਂ ਪੰਜਾਬੀ ਵਿੱਚ ਹਨ: ਅੱਜ, ਲੈਣ-ਦੇਣ, ਵਿਸ਼ਲੇਸ਼ਣ, ਖਰਚੇ ਦਾ ਫਾਰਮ ਅਤੇ ਟੀਚੇ। '
      'ਬੱਚਤ, ਫ਼ਾਈਲਾਂ ਪੜ੍ਹਨਾ, Sarvam ਅਤੇ ਸੈਟਿੰਗਾਂ ਅਜੇ ਅੰਗਰੇਜ਼ੀ ਵਿੱਚ ਹਨ। ਐਕਸੈਸ, ਤੁਹਾਡੀ Sarvam ਚਾਬੀ '
      'ਅਤੇ ਡਾਟਾ ਮਿਟਾਉਣ ਬਾਰੇ ਮੈਸੇਜ ਵੀ ਅੰਗਰੇਜ਼ੀ ਵਿੱਚ ਹਨ। ਪੰਜਾਬੀ ਪੜ੍ਹਨ ਵਾਲੇ ਕਿਸੇ ਵਿਅਕਤੀ ਨੇ ਇਹ ਸ਼ਬਦ '
      'ਅਜੇ ਨਹੀਂ ਜਾਂਚੇ।';
  String step(int number, int total) => '$total ਵਿੱਚੋਂ $number';
  String get welcomeFirst => 'ਤੁਹਾਡਾ ਹਿਸਾਬ';
  String get welcomeSecond => 'ਤੁਹਾਡੇ ਹੀ ਕੋਲ।';
  String get welcomeBody =>
      'ਦੇਖੋ ਕਿ ਪੈਸਾ ਕਿੱਥੇ ਜਾਂਦਾ ਹੈ, ਜੋ ਸਾਫ਼ ਨਾ ਹੋਵੇ ਉਹ ਜਾਂਚੋ ਅਤੇ ਪਲਾਨ ਕਰੋ ਕਿ ਕਿੰਨਾ ਬਚਾ ਸਕਦੇ ਹੋ।';
  String get sampleLedger => 'ਨਮੂਨੇ ਦਾ ਹਿਸਾਬ';
  String get sampleDate => '22 ਨਵੰਬਰ';
  String get sampleTotal => 'ਉਸ ਦਿਨ ਦਾ ਖਰਚਾ';
  String get sampleNote => 'ਇਹ ਬਣਾਈ ਹੋਈ ਮਿਸਾਲ ਹੈ। ਤੁਹਾਡਾ ਆਪਣਾ ਹਿਸਾਬ ਸ਼ੁਰੂ ਵਿੱਚ ਖਾਲੀ ਹੋਵੇਗਾ।';
  String get localTitle => 'ਤੁਹਾਡਾ ਹਿਸਾਬ ਐਨਕ੍ਰਿਪਟ ਹੋ ਕੇ ਰਹਿੰਦਾ ਹੈ';
  String get localBody =>
      'ਹਿਸਾਬ ਇੱਥੇ ਹੀ ਐਨਕ੍ਰਿਪਟ ਹੋ ਕੇ ਰਹਿੰਦਾ ਹੈ। ਕੋਈ ਅਕਾਊਂਟ, ਬੈਂਕ ਲੌਗਇਨ ਜਾਂ ਟ੍ਰੈਕਿੰਗ ਨਹੀਂ। ਸਾਡੇ ਕੋਲ '
      'ਇਸਦੀ ਕਾਪੀ ਨਹੀਂ ਹੈ, ਇਸ ਲਈ ਫ਼ੋਨ ਗੁਆਚ ਜਾਵੇ ਤਾਂ ਅਸੀਂ ਇਹ ਵਾਪਸ ਨਹੀਂ ਲਿਆ ਸਕਦੇ।';
  String get offlineTitle => 'ਐਪ ਇੰਟਰਨੈੱਟ ਤੋਂ ਬਿਨਾਂ ਚੱਲਦੀ ਹੈ';
  String get offlineBody => 'ਖਰਚਾ ਜੋੜਨ ਜਾਂ ਕੁੱਲ ਕੱਢਣ ਲਈ ਕਦੇ ਇੰਟਰਨੈੱਟ ਨਹੀਂ ਚਾਹੀਦਾ।';
  String get approvalTitle => 'ਅਸਿਸਟੈਂਟ ਦੇ ਹਰ ਮੈਸੇਜ ਲਈ ਤੁਹਾਡੀ ਮਨਜ਼ੂਰੀ ਲੱਗਦੀ ਹੈ';
  String get approvalBody =>
      'Sarvam ਅਸਿਸਟੈਂਟ ਜ਼ਰੂਰੀ ਨਹੀਂ ਹੈ ਅਤੇ ਇਸ ਵੇਲੇ ਬੰਦ ਹੈ। ਚਾਲੂ ਕਰਨ ’ਤੇ ਵੀ ਹਰ ਮੈਸੇਜ, ਸਕ੍ਰੀਨਸ਼ਾਟ '
      'ਜਾਂ ਰਿਕਾਰਡਿੰਗ ਉਦੋਂ ਹੀ ਭੇਜੀ ਜਾਂਦੀ ਹੈ ਜਦੋਂ ਤੁਸੀਂ ਉਸਨੂੰ ਦੇਖ ਕੇ “Send once” ਦਬਾਉਂਦੇ ਹੋ।';
  String get getStarted => 'ਸ਼ੁਰੂ ਕਰੋ';
  String get captureTitle => 'ਖਰਚੇ ਕਿਵੇਂ ਜੋੜੋਗੇ?';
  String get captureBody => 'ਇੱਥੇ ਜੋ ਮਰਜ਼ੀ ਚੁਣੋ, ਖਰਚਾ ਆਪ ਲਿਖ ਕੇ ਹਮੇਸ਼ਾ ਜੋੜ ਸਕਦੇ ਹੋ।';
  String get manualTitle => 'ਆਪ ਲਿਖੋ';
  String get manualBody => 'ਰਕਮ ਅਤੇ ਦੁਕਾਨ ਦਾ ਨਾਮ ਲਿਖੋ। ਕਿਸੇ ਇਜਾਜ਼ਤ ਦੀ ਲੋੜ ਨਹੀਂ।';
  String get manualApps =>
      '“ਪੇਮੈਂਟ ਦਾ ਤਰੀਕਾ” ਵਿੱਚ ਇਸ ਫ਼ੋਨ ’ਤੇ ਮਿਲੀਆਂ UPI ਐਪਾਂ ਦਿਸਦੀਆਂ ਹਨ। ਇਨ੍ਹਾਂ ਵਿੱਚ UPI ਲਿੰਕ ਖੋਲ੍ਹਣ '
      'ਵਾਲੀਆਂ ਬੈਂਕ ਐਪਾਂ ਵੀ ਹਨ।';
  String get useManual => 'ਆਪ ਲਿਖ ਕੇ ਜੋੜੋ';
  String get manualOnly =>
      'ਖਰਚੇ ਤੁਸੀਂ ਆਪ ਜੋੜੋਗੇ। iPhone ਕਿਸੇ ਐਪ ਨੂੰ ਦੂਜੀਆਂ ਐਪਾਂ ਦੇ ਅਲਰਟ ਪੜ੍ਹਨ ਨਹੀਂ ਦਿੰਦਾ, ਇਸ ਲਈ '
      'PaisaPilot ਆਪਣੇ-ਆਪ ਪੇਮੈਂਟਾਂ ਨਹੀਂ ਜੋੜ ਸਕਦੀ।';
  String get optional => 'ਜ਼ਰੂਰੀ ਨਹੀਂ';
  String get changeLater => 'ਇਹ ਸੈਟਿੰਗਾਂ ਵਿੱਚ ਕਦੇ ਵੀ ਬਦਲ ਸਕਦੇ ਹੋ।';
  String get continueWithAlerts => 'ਅੱਗੇ ਵਧੋ';
  String get continueManually => 'ਆਪ ਲਿਖ ਕੇ ਅੱਗੇ ਵਧੋ';
  String get setGoal => 'ਬੱਚਤ ਦਾ ਟੀਚਾ ਰੱਖੋ';
  String get goalOffer => 'ਜ਼ਰੂਰੀ ਨਹੀਂ। ਇੱਕ ਟੀਚਾ ਸਾਹਮਣੇ ਰੱਖੋ।';
  String get goalBody =>
      'ਇਹ ਜ਼ਰੂਰੀ ਨਹੀਂ ਹੈ। PaisaPilot ਟੀਚਾ “ਅੱਜ” ਸਕ੍ਰੀਨ ’ਤੇ ਦਿਖਾਉਂਦੀ ਹੈ। ਇਹ ਤੁਹਾਡੇ ਪੈਸੇ ਕਿਤੇ ਨਹੀਂ ਭੇਜਦੀ। ਸਿਰਫ਼ ਉਹੀ ਰਕਮ ਗਿਣੀ ਜਾਂਦੀ ਹੈ ਜੋ ਤੁਸੀਂ ਦੱਸਦੇ ਹੋ ਕਿ ਵੱਖ ਰੱਖੀ ਹੈ।';
  String get goalName => 'ਤੁਸੀਂ ਕਿਸ ਚੀਜ਼ ਲਈ ਪੈਸੇ ਬਚਾ ਰਹੇ ਹੋ?';
  String get goalNameError => 'ਛੋਟਾ ਜਿਹਾ ਨਾਮ ਲਿਖੋ';
  String get goalAmount => 'ਟੀਚਾ (ਰੁਪਏ ਵਿੱਚ)';
  String get goalAmountError => '12000 ਵਰਗੀ ਰਕਮ ਲਿਖੋ, ₹1 ਕਰੋੜ ਤੱਕ';
  String get saveGoal => 'ਟੀਚਾ ਸੇਵ ਕਰੋ';
  String get skipGoal => 'ਅਜੇ ਰਹਿਣ ਦਿਓ';
  String get editGoal => 'ਤੁਹਾਡਾ ਬੱਚਤ ਦਾ ਟੀਚਾ';
  String get removeGoal => 'ਟੀਚਾ ਹਟਾਓ';
  String get goalSaved => 'ਟੀਚਾ ਸੇਵ ਹੋ ਗਿਆ।';
  String get goalRemoved => 'ਟੀਚਾ ਹਟਾ ਦਿੱਤਾ ਗਿਆ।';
  String goalTarget(String amount) => 'ਟੀਚਾ $amount। ਅਜੇ ਕੁਝ ਵੱਖ ਨਹੀਂ ਰੱਖਿਆ।';
  String goalProgress(String saved, String target) => '$target ਵਿੱਚੋਂ $saved ਵੱਖ ਰੱਖੇ';
  String goalReached(String saved, String target) =>
      'ਟੀਚਾ ਪੂਰਾ ਹੋਇਆ: $target ਵਿੱਚੋਂ $saved ਵੱਖ ਰੱਖੇ';
  String get asideAmount => 'ਵੱਖ ਰੱਖੀ ਰਕਮ (ਰੁਪਏ ਵਿੱਚ)';
  String get addAside => 'ਟੀਚੇ ਵਿੱਚ ਜੋੜੋ';
  String asideAdded(String amount) => 'ਟੀਚੇ ਵਿੱਚ $amount ਜੋੜੇ ਗਏ।';
  String takeBackAside(String amount, String date) => '$date ਦੇ $amount ਹਟਾਓ';
  String get takeOutAside => 'ਕੁਝ ਪੈਸੇ ਕੱਢੇ';
  String asideTakenOut(String amount) => 'ਟੀਚੇ ਵਿੱਚੋਂ $amount ਘਟਾਏ ਗਏ।';
  String asideTooMuch(String amount) => 'ਟੀਚੇ ਵਿੱਚ ਇੰਨੇ ਪੈਸੇ ਨਹੀਂ ਹਨ। ਹੁਣ $amount ਹਨ।';
  String asideTakenBack(String amount) => '$amount ਹਟਾ ਦਿੱਤੇ ਗਏ।';
  String get alertStalled =>
      'ਇੱਕ ਅਲਰਟ ਸੇਵ ਨਹੀਂ ਹੋ ਸਕਿਆ। ਸਟੋਰੇਜ ਦੇਖੋ ਅਤੇ ਰਹਿ ਗਈਆਂ ਪੇਮੈਂਟਾਂ ਆਪ ਜੋੜੋ।';
  String get alertsUnsaved => 'ਕੁਝ ਅਲਰਟ ਅਜੇ ਸੇਵ ਨਹੀਂ ਹੋਏ। ਥੋੜ੍ਹੀ ਦੇਰ ਲਈ ਫਿਰ ਕੋਸ਼ਿਸ਼ ਹੋ ਰਹੀ ਹੈ।';
  String get coverageTitle => 'ਅੱਜ ਦਰਜ ਹੋਇਆ';
  String get coverageNone => 'ਅੱਜ ਅਜੇ ਕੋਈ ਪੇਮੈਂਟ ਦਰਜ ਨਹੀਂ ਹੋਈ।';
  String get coverageHeld => 'ਜਾਂਚ ਦੀ ਉਡੀਕ ਵਿੱਚ';
  String get checkBalance => 'ਬੈਂਕ ਬੈਲੈਂਸ ਮਿਲਾਓ';
  String get balanceLeavesOut =>
      'ਨਕਦ ਅਤੇ ਕਾਰਡ ਦੀਆਂ ਪੇਮੈਂਟਾਂ ਇਸ ਵਿੱਚ ਨਹੀਂ ਹਨ, ਅਤੇ ਆਪਣੇ-ਆਪ ਕੁਝ ਨਹੀਂ ਜੋੜਿਆ ਜਾਂਦਾ।';
  String get balanceDetail =>
      'ਤੁਹਾਡਾ ਬੈਂਕ ਹੁਣ ਜੋ ਬੈਲੈਂਸ ਦਿਖਾਉਂਦਾ ਹੈ, ਉਹ ਲਿਖੋ। PaisaPilot ਇਸਨੂੰ ਪਿਛਲੇ ਬੈਲੈਂਸ ਨਾਲ ਮਿਲਾਉਂਦੀ '
      'ਹੈ। ਇਹ ਇਸੇ ਡਿਵਾਈਸ ’ਤੇ ਰਹਿੰਦਾ ਹੈ।';
  String get balanceNow => 'ਹੁਣ ਦਾ ਬੈਲੈਂਸ';
  String get balanceUnclear => '12,450 ਵਰਗੀ ਰਕਮ ਲਿਖੋ';
  String get balanceSay => 'ਬੋਲ ਕੇ ਦੱਸੋ';
  String get balanceSave => 'ਬੈਲੈਂਸ ਸੇਵ ਕਰੋ';
  String get balancesForget => 'ਬੈਲੈਂਸ ਮਿਟਾਓ';
  String get balancesForgotten => 'ਬੈਲੈਂਸ ਮਿਟਾ ਦਿੱਤੇ ਗਏ।';
  String coverageTally(int count, String total) =>
      '$count ${count == 1 ? 'ਪੇਮੈਂਟ' : 'ਪੇਮੈਂਟਾਂ'} · $total';
  String balanceFirst(String balance) =>
      'ਬੈਲੈਂਸ ਨੋਟ ਹੋ ਗਿਆ: $balance। ਬਾਅਦ ਵਿੱਚ ਫਿਰ ਮਿਲਾਓ, ਤਾਂ ਪਤਾ ਲੱਗੇਗਾ ਕਿ ਕੀ ਰਹਿ ਗਿਆ।';
  String balanceGap(String amount, String since) => '$since ਤੋਂ $amount ਦਾ ਹਿਸਾਬ ਨਹੀਂ ਮਿਲਿਆ';
  String balanceMore(String amount, String since) =>
      '$since ਤੋਂ ਜਿੰਨਾ ਦਰਜ ਹੋਇਆ, ਉਸ ਨਾਲੋਂ $amount ਵੱਧ ਆਏ';
  String balanceFits(String since) => '$since ਤੋਂ ਹੁਣ ਤੱਕ ਦਾ ਸਾਰਾ ਹਿਸਾਬ ਮਿਲ ਗਿਆ';
  String sourceName(EntrySource source) => switch (source) {
    EntrySource.alert => 'ਪੇਮੈਂਟ ਅਲਰਟ',
    EntrySource.screenshot => 'ਸਕ੍ਰੀਨਸ਼ਾਟ',
    EntrySource.voice => 'ਬੋਲ ਕੇ',
    EntrySource.manual => 'ਤੁਸੀਂ ਜੋੜੇ',
    EntrySource.statement => 'ਸਟੇਟਮੈਂਟ',
    EntrySource.message => 'ਮੈਸੇਜ',
    EntrySource.import => 'ਇੰਪੋਰਟ ਕੀਤੇ',
  };
  String get alertsNotRunning => 'ਪੇਮੈਂਟ ਅਲਰਟ ਬੰਦ ਹਨ। ਰਹਿ ਗਈਆਂ ਪੇਮੈਂਟਾਂ ਆਪ ਜੋੜੋ।';
  String lastAlert(String when) => 'ਆਖਰੀ ਪੇਮੈਂਟ ਅਲਰਟ ਦਰਜ ਹੋਇਆ: $when।';
  String unreadAlerts(int count) => count == 1
      ? '1 ਪੇਮੈਂਟ ਅਲਰਟ ਪੜ੍ਹਿਆ ਨਹੀਂ ਜਾ ਸਕਿਆ। ਉਸਨੂੰ ਆਪ ਜੋੜੋ।'
      : '$count ਪੇਮੈਂਟ ਅਲਰਟ ਪੜ੍ਹੇ ਨਹੀਂ ਜਾ ਸਕੇ। ਉਨ੍ਹਾਂ ਨੂੰ ਆਪ ਜੋੜੋ।';
  String droppedAlerts(int count) =>
      '$count ਅਲਰਟ ${count == 1 ? 'ਛੁੱਟ ਗਿਆ' : 'ਛੁੱਟ ਗਏ'}। ਦੇਖ ਲਓ ਕਿ ਕੋਈ ਪੇਮੈਂਟ ਰਹਿ ਤਾਂ ਨਹੀਂ ਗਈ।';
  String get today => 'ਅੱਜ';
  String get transactions => 'ਲੈਣ-ਦੇਣ';
  String get save => 'ਬੱਚਤ';
  String get settings => 'ਸੈਟਿੰਗਾਂ';
  String get recordedSpend => 'ਦਰਜ ਖਰਚਾ';
  String get week => 'ਹਫ਼ਤਾ';
  String get month => 'ਮਹੀਨਾ';
  String get addExpense => 'ਖਰਚਾ ਜੋੜੋ';
  String get addScreenshot => 'ਸਕ੍ਰੀਨਸ਼ਾਟ ਤੋਂ ਜੋੜੋ';
  String get addFile => 'PDF, CSV ਜਾਂ Excel ਤੋਂ ਜੋੜੋ';
  String get addMessage => 'ਮੈਸੇਜ ਤੋਂ ਜੋੜੋ';
  String get addVoice => 'ਬੋਲ ਕੇ ਜੋੜੋ';
  String get emptyTitle => 'ਅਜੇ ਕੋਈ ਖਰਚਾ ਦਰਜ ਨਹੀਂ ਹੈ';
  String get emptyBody =>
      'ਪਹਿਲਾ ਖਰਚਾ ਜੋੜੋ, ਭਾਵੇਂ ₹20 ਦੀ ਚਾਹ ਹੀ ਹੋਵੇ। ਤੁਹਾਡਾ ਹਫ਼ਤਾ ਇੱਥੋਂ ਸ਼ੁਰੂ ਹੁੰਦਾ ਹੈ।';
  String get recent => 'ਤਾਜ਼ਾ ਲੈਣ-ਦੇਣ';
  String get viewAll => 'ਸਾਰੇ ਦੇਖੋ';
  String get insights => 'ਵਿਸ਼ਲੇਸ਼ਣ';
  String get insightsEmptyTitle => 'ਦੇਖੋ ਕਿ ਪੈਸਾ ਕਿੱਥੇ ਜਾਂਦਾ ਹੈ';
  String get insightsEmptyBody =>
      'ਕੋਈ ਖਰਚਾ ਜਾਂ ਬੈਂਕ ਸਟੇਟਮੈਂਟ ਜੋੜੋ। ਫਿਰ ਇੱਥੇ ਪੇਮੈਂਟ ਐਪ, ਕੈਟੇਗਰੀ ਅਤੇ ਸਮੇਂ ਦੇ ਹਿਸਾਬ ਨਾਲ ਤੁਹਾਡਾ '
      'ਖਰਚਾ ਦਿਸੇਗਾ।';
  String get nothingInPeriod => 'ਇਸ ਸਮੇਂ ਦੌਰਾਨ ਕੋਈ ਖਰਚਾ ਦਰਜ ਨਹੀਂ ਹੋਇਆ।';
  String get askMoney => 'ਆਪਣੇ ਖਰਚੇ ਨੂੰ ਪੁੱਛੋ';
  String get askMoneyDetail =>
      'ਕਿੱਥੋਂ ਸ਼ੁਰੂ ਕਰੀਏ, ਕੀ ਵਧਿਆ ਅਤੇ ਕੀ ਵਾਰ-ਵਾਰ ਹੋ ਰਿਹਾ ਹੈ। ਇਹ ਪੇਜ ਅੰਗਰੇਜ਼ੀ ਵਿੱਚ ਹੈ।';
  String get earlierPeriod => 'ਪਿਛਲਾ';
  String get laterPeriod => 'ਅਗਲਾ';
  String get byApp => 'ਪੇਮੈਂਟ ਐਪ ਦੇ ਹਿਸਾਬ ਨਾਲ';
  String get byCategory => 'ਕੈਟੇਗਰੀ ਦੇ ਹਿਸਾਬ ਨਾਲ';
  String get topPlaces => 'ਸਭ ਤੋਂ ਵੱਧ ਕਿੱਥੇ ਗਿਆ';
  String get notKnown => 'ਪਤਾ ਨਹੀਂ';
  String get nameTheApp =>
      'ਸਟੇਟਮੈਂਟ ਵਿੱਚ ਅਕਸਰ ਨਹੀਂ ਲਿਖਿਆ ਹੁੰਦਾ ਕਿ ਤੁਸੀਂ ਕਿਹੜੀ ਐਪ ਵਰਤੀ। ਇਹ ਜੋੜਨ ਲਈ “ਪਤਾ ਨਹੀਂ” ਦਬਾਓ, '
      'ਕੋਈ ਪੇਮੈਂਟ ਖੋਲ੍ਹੋ ਅਤੇ “ਐਡਿਟ ਕਰੋ” ਦਬਾਓ। ਇੱਕੋ ਫ਼ਾਈਲ ਦੀਆਂ ਸਾਰੀਆਂ ਪੇਮੈਂਟਾਂ ਲਈ “ਪੇਮੈਂਟ ਦਾ '
      'ਤਰੀਕਾ” ਇੱਕੋ ਵਾਰ ਚੁਣ ਸਕਦੇ ਹੋ।';
  String get workedOutHere =>
      'ਇਹ ਹਿਸਾਬ ਇਸੇ ਡਿਵਾਈਸ ’ਤੇ ਲਾਇਆ ਗਿਆ ਹੈ, PaisaPilot ਵਿੱਚ ਦਰਜ ਜਾਣਕਾਰੀ ਤੋਂ।';
  String soFar(String period) => '$period, ਹੁਣ ਤੱਕ';
  String payments(int count) => count == 1 ? '1 ਪੇਮੈਂਟ' : '$count ਪੇਮੈਂਟਾਂ';
  String comparedWith(String amount, int way, String before, {required bool sameDays}) {
    final when = sameDays ? '$before ਦੇ ਇਨ੍ਹਾਂ ਹੀ ਦਿਨਾਂ' : before;
    return way == 0 ? '$when ਦੇ ਬਰਾਬਰ' : '$when ਨਾਲੋਂ $amount ${way > 0 ? 'ਵੱਧ' : 'ਘੱਟ'}';
  }

  String get howTotal => 'ਇਹ ਕੁੱਲ ਖਰਚਾ ਕਿਵੇਂ ਕੱਢਿਆ ਗਿਆ';
  String get notInTotal => 'ਜੋ ਇਸ ਵਿੱਚ ਸ਼ਾਮਲ ਨਹੀਂ';
  String smallRepeats(String shop, int count, String limit, String amount) =>
      '$shop: $limit ਜਾਂ ਇਸ ਤੋਂ ਘੱਟ ਦੀਆਂ $count ਪੇਮੈਂਟਾਂ, ਕੁੱਲ $amount।';
  String grewMost(String category, String amount) => 'ਸਭ ਤੋਂ ਵੱਧ ਵਾਧਾ: $category, $amount।';
  String waitingNotCounted(int count) => count == 1
      ? '1 ਐਂਟਰੀ ਜਾਂਚ ਦੀ ਉਡੀਕ ਵਿੱਚ ਹੈ ਅਤੇ ਕੁੱਲ ਖਰਚੇ ਵਿੱਚ ਸ਼ਾਮਲ ਨਹੀਂ ਹੈ।'
      : '$count ਐਂਟਰੀਆਂ ਜਾਂਚ ਦੀ ਉਡੀਕ ਵਿੱਚ ਹਨ ਅਤੇ ਕੁੱਲ ਖਰਚੇ ਵਿੱਚ ਸ਼ਾਮਲ ਨਹੀਂ ਹਨ।';
  List<String> get categories => const [
    'ਖਾਣਾ',
    'ਸਫ਼ਰ',
    'ਕਰਿਆਨਾ',
    'ਸ਼ਾਪਿੰਗ',
    'ਬਿੱਲ',
    'ਸਿਹਤ',
    'ਪੜ੍ਹਾਈ',
    'ਮਨੋਰੰਜਨ',
    'ਹੋਰ',
    'ਬਿਨਾਂ ਕੈਟੇਗਰੀ',
  ];
  String get otherUpi => 'ਹੋਰ UPI';
  String get card => 'ਕਾਰਡ';
  String get cash => 'ਨਕਦ';
  String get bankTransfer => 'ਬੈਂਕ ਟ੍ਰਾਂਸਫ਼ਰ';
  String get otherWay => 'ਹੋਰ';
  String get unknownWay => 'ਪਤਾ ਨਹੀਂ';
  String get paidViaLabel => 'ਪੇਮੈਂਟ ਦਾ ਤਰੀਕਾ';
  String get anotherApp => 'ਕੋਈ ਹੋਰ ਐਪ';
  String get newExpense => 'ਨਵਾਂ ਖਰਚਾ';
  String get amountInRupees => 'ਰਕਮ (ਰੁਪਏ ਵਿੱਚ)';
  String get amountError => '250 ਜਾਂ 99.50 ਵਰਗੀ ਰਕਮ ਲਿਖੋ';
  String get whereSpent => 'ਕਿੱਥੇ ਖਰਚ ਕੀਤਾ?';
  String get whereError => 'ਦੁਕਾਨ ਦਾ ਨਾਮ ਜਾਂ ਕੋਈ ਨੋਟ ਲਿਖੋ';
  String get category => 'ਕੈਟੇਗਰੀ';
  String get saveExpense => 'ਖਰਚਾ ਸੇਵ ਕਰੋ';
  String added(String amount) => '$amount ਜੋੜ ਦਿੱਤੇ ਗਏ।';
  String optionalLabel(String label) => '$label (ਜ਼ਰੂਰੀ ਨਹੀਂ)';
  String get editTitle => 'ਲੈਣ-ਦੇਣ ਐਡਿਟ ਕਰੋ';
  String get name => 'ਨਾਮ';
  String get nameError => 'ਨਾਮ ਲਿਖੋ';
  String alsoForOthers(int count) => count == 1
      ? 'ਇਸਦੇ ਨਾਲ ਜੋੜੀ ਗਈ 1 ਹੋਰ ਪੇਮੈਂਟ ਲਈ ਵੀ ਇਹੀ ਵਰਤੋ'
      : 'ਇਸਦੇ ਨਾਲ ਜੋੜੀਆਂ ਗਈਆਂ $count ਹੋਰ ਪੇਮੈਂਟਾਂ ਲਈ ਵੀ ਇਹੀ ਵਰਤੋ';
  String get alsoForOthersNote => 'ਸਿਰਫ਼ ਉਨ੍ਹਾਂ ਲਈ ਜਿਨ੍ਹਾਂ ਵਿੱਚ ਪੇਮੈਂਟ ਦਾ ਤਰੀਕਾ ਨਹੀਂ ਲਿਖਿਆ।';
  String get fixedByAlert => 'ਰਕਮ ਅਤੇ ਦਿਨ ਪੇਮੈਂਟ ਅਲਰਟ ਤੋਂ ਆਏ ਹਨ, ਇਸ ਲਈ ਇਹ ਨਹੀਂ ਬਦਲਣਗੇ।';
  String get fixedByRecords => 'ਰਕਮ ਅਤੇ ਦਿਨ ਇੱਕ ਤੋਂ ਵੱਧ ਰਿਕਾਰਡਾਂ ਤੋਂ ਆਏ ਹਨ, ਇਸ ਲਈ ਇਹ ਨਹੀਂ ਬਦਲਣਗੇ।';
  String get saveChanges => 'ਬਦਲਾਅ ਸੇਵ ਕਰੋ';
  String get review => 'ਜਾਂਚ';
  String get nothingToCheck => 'ਜਾਂਚਣ ਲਈ ਕੁਝ ਨਹੀਂ ਹੈ';
  String get allIncluded =>
      'ਜਿਹੜੀਆਂ ਪੇਮੈਂਟਾਂ ਅਸੀਂ ਪੜ੍ਹ ਸਕੇ, ਉਹ ਸਾਰੀਆਂ ਤੁਹਾਡੇ ਕੁੱਲ ਖਰਚੇ ਵਿੱਚ ਸ਼ਾਮਲ ਹਨ।';
  String get onlyYou => 'ਇਹ ਸਿਰਫ਼ ਤੁਸੀਂ ਹੀ ਤੈਅ ਕਰ ਸਕਦੇ ਹੋ। ਚਾਹੋ ਤਾਂ ਕੋਈ ਵੀ ਬਾਅਦ ਲਈ ਛੱਡ ਦਿਓ।';
  String get searchHint => 'ਦੁਕਾਨ ਜਾਂ ਰਕਮ ਲੱਭੋ';
  String get all => 'ਸਾਰੇ';
  String get expenses => 'ਖਰਚੇ';
  String get refunds => 'ਰਿਫੰਡ';
  String get noMatches => 'ਅਜਿਹਾ ਕੋਈ ਲੈਣ-ਦੇਣ ਨਹੀਂ ਮਿਲਿਆ';
  String get clearSearch => 'ਸਰਚ ਅਤੇ ਫਿਲਟਰ ਹਟਾਓ';
  String get whenPaid => 'ਤਾਰੀਖ';
  String get chooseDates => 'ਤਾਰੀਖਾਂ ਚੁਣੋ';
  String get resetFilters => 'ਫਿਲਟਰ ਹਟਾਓ';
  String cameBack(String amount) =>
      '$amount ਹੋਰ ਪੇਮੈਂਟਾਂ ਦੇ ਵਾਪਸ ਆਏ, ਇਸ ਲਈ ਇਹਨਾਂ ਹਿੱਸਿਆਂ ਦਾ ਜੋੜ ਕੁੱਲ ਤੋਂ ਵੱਧ ਹੈ।';
  String spent(String amount) => '$amount ਖਰਚ ਹੋਏ';
  String get recorded => 'ਦਰਜ';
  String get samePayment => 'ਉਹੀ ਪੇਮੈਂਟ';
  String get duplicate => 'ਡੁਪਲੀਕੇਟ';
  String get pending => 'ਪੈਂਡਿੰਗ';
  String get failed => 'ਫੇਲ੍ਹ';
  String get needsCategory => 'ਖਰਚੇ ਵਿੱਚ ਸ਼ਾਮਲ, ਕੈਟੇਗਰੀ ਚੁਣਨੀ ਹੈ';
  String get maybeDuplicate => 'ਸ਼ਾਇਦ ਡੁਪਲੀਕੇਟ, ਸ਼ਾਮਲ ਨਹੀਂ';
  String get maybeFailed => 'ਸ਼ਾਇਦ ਪੇਮੈਂਟ ਨਹੀਂ ਹੋਈ, ਸ਼ਾਮਲ ਨਹੀਂ';
  String get refundAlone => 'ਰਿਫੰਡ ਦੀ ਖਰੀਦਦਾਰੀ ਨਹੀਂ ਮਿਲੀ, ਸ਼ਾਮਲ ਨਹੀਂ';
  String get entryRemoved => 'ਇਹ ਐਂਟਰੀ ਹਟਾ ਦਿੱਤੀ ਗਈ ਹੈ।';
  @override
  String get notTransaction => 'ਇਹ ਕੋਈ ਲੈਣ-ਦੇਣ ਨਹੀਂ';
  @override
  String newIn(String version) => 'v$version ਵਿੱਚ ਨਵਾਂ';
  @override
  String get newShops =>
      'ਜੇ ਬੈਂਕ ਡੈਬਿਟ ਵਿੱਚ ਕਿਸੇ ਕਾਰੋਬਾਰ ਦਾ ਸਾਫ਼ ਨਾਮ ਹੈ, ਜਿਵੇਂ ਗੈਰੇਜ, ਦਵਾਈਆਂ ਦੀ ਦੁਕਾਨ ਜਾਂ ਕਰਿਆਨੇ ਦੀ ਦੁਕਾਨ, ਤਾਂ ਉਹ ਹੁਣ ਬਿਨਾਂ ਪੁੱਛੇ ਖਰਚ ਵਿੱਚ ਜੁੜਦਾ ਹੈ। ਕਿਸੇ ਵਿਅਕਤੀ ਦੇ ਨਾਮ ਵਾਲਾ ਡੈਬਿਟ ਅਜੇ ਵੀ ਪੁੱਛਦਾ ਹੈ। ਇਸ ਨਾਲ ਪੁਰਾਣੇ ਜੋੜ ਵਧ ਸਕਦੇ ਹਨ।';
  @override
  String get newRefunds =>
      'ਰਿਫੰਡ ਹੁਣ ਆਪਣੀ ਖਰੀਦਦਾਰੀ ਨਾਲ ਮਿਲਾਇਆ ਜਾਂਦਾ ਹੈ, ਅਤੇ ਦੋ ਵਾਰ ਦੱਸਿਆ ਗਿਆ ਭੁਗਤਾਨ ਇੱਕੋ ਵਾਰ ਗਿਣਿਆ ਜਾਂਦਾ ਹੈ। ਜਿਸ ਦਿਨ ਖਰਚ ਨਾਲੋਂ ਰਿਫੰਡ ਵੱਧ ਹੋਵੇ, ਉਸ ਦਿਨ ਦਾ ਜੋੜ ਮਾਈਨਸ ਵਿੱਚ ਦਿਖਦਾ ਹੈ। ਇਸ ਨਾਲ ਪੁਰਾਣੇ ਜੋੜ ਘਟ ਸਕਦੇ ਹਨ।';
  @override
  String get newMissing =>
      'ਬੈਂਕ ਸਟੇਟਮੈਂਟ ਖੋਲ੍ਹਣ ਤੋਂ ਬਾਅਦ ਹੁਣ ਤੁਸੀਂ ਪਿਛਲੇ 7 ਜਾਂ 30 ਦਿਨਾਂ ਦੇ ਉਹ ਭੁਗਤਾਨ ਲੱਭ ਸਕਦੇ ਹੋ ਜੋ ਤੁਹਾਡੇ ਹਿਸਾਬ ਵਿੱਚ ਨਹੀਂ ਹਨ। ਕੀ ਜੋੜਨਾ ਹੈ, ਇਹ ਤੁਸੀਂ ਚੁਣਦੇ ਹੋ, ਅਤੇ ਜੋੜਿਆ ਹੋਇਆ ਇੱਕੋ ਵਾਰ ਵਿੱਚ ਵਾਪਸ ਹਟਾ ਸਕਦੇ ਹੋ।';
  @override
  String get newPlace =>
      'ਜਿਹੜਾ ਭੁਗਤਾਨ ਆਪਣੇ-ਆਪ ਪੜ੍ਹਿਆ ਗਿਆ, ਉਹ ਕਿੱਥੇ ਖਰਚ ਕੀਤਾ, ਇਹ ਹੁਣ ਤੁਸੀਂ ਲਿਖ ਸਕਦੇ ਹੋ। ਇਹ ਜ਼ਰੂਰੀ ਨਹੀਂ ਹੈ, ਅਤੇ ਅਗਲੀ ਵਾਰ ਉਹੀ ਨਾਮ ਫਿਰ ਦਿਖਾਇਆ ਜਾਂਦਾ ਹੈ।';
  @override
  String get newFood =>
      'ਖਾਣ-ਪੀਣ ਦੀਆਂ ਹੋਰ ਥਾਵਾਂ ਨੂੰ ਹੁਣ ਆਪਣੇ-ਆਪ ਕੈਟੇਗਰੀ ਮਿਲਦੀ ਹੈ। ਜੇ ਤੁਸੀਂ ਕਿਸੇ ਦੁਕਾਨ ਲਈ ਹਮੇਸ਼ਾ ਇੱਕੋ ਕੈਟੇਗਰੀ ਚੁਣੀ ਹੈ, ਤਾਂ ਉਸ ਦੇ ਬੈਂਕ ਡੈਬਿਟ ਹੁਣ ਬਿਨਾਂ ਪੁੱਛੇ ਜੁੜਦੇ ਹਨ। ਇਸ ਨਾਲ ਪੁਰਾਣੇ ਜੋੜ ਵਧ ਸਕਦੇ ਹਨ।';
  @override
  String get newAdverts => 'PaisaPilot ਹੁਣ ਵਾਊਚਰਾਂ ਅਤੇ ਇਨਾਮਾਂ ਦੇ ਇਸ਼ਤਿਹਾਰਾਂ ਨੂੰ ਭੁਗਤਾਨ ਨਹੀਂ ਸਮਝਦਾ।';
  @override
  String get newDiscard =>
      'ਜੇ ਜਾਂਚ ਵਿਚਲਾ ਕੋਈ ਅਲਰਟ ਅਸਲ ਵਿੱਚ ਭੁਗਤਾਨ ਸੀ ਹੀ ਨਹੀਂ, ਤਾਂ ਉਸਨੂੰ ਖੋਲ੍ਹੋ ਅਤੇ “$notTransaction” ਦਬਾਓ। ਇਸਨੂੰ ਵਾਪਸ ਵੀ ਲਿਆ ਜਾ ਸਕਦਾ ਹੈ।';
  @override
  String get newOpening =>
      'ਐਪ ਖੁੱਲ੍ਹਣ ਵੇਲੇ ਹੁਣ ਲਗਭਗ ਇੱਕ ਸਕਿੰਟ ਪੂਰੀ ਸਕ੍ਰੀਨ ਉੱਤੇ ਉਸਦਾ ਲੋਗੋ ਦਿਸਦਾ ਹੈ। ਫ਼ੋਨ ਵਿੱਚ ਐਨੀਮੇਸ਼ਨ ਬੰਦ ਹੋਣ ਤਾਂ ਐਪ ਸਿੱਧੀ ਖੁੱਲ੍ਹਦੀ ਹੈ।';
  @override
  String get gotIt => 'ਸਮਝ ਗਏ';
  String get inEnglish => 'ਇਹ ਪੰਨਾ ਅੰਗਰੇਜ਼ੀ ਵਿੱਚ ਹੈ।';
  String get newPrivacy =>
      'ਸੈਟਿੰਗਾਂ ਵਿੱਚ ਹੁਣ ਪ੍ਰਾਈਵੇਸੀ ਪਾਲਿਸੀ ਹੈ। ਐਪ ਕੀ ਪੜ੍ਹਦੀ, ਕੀ ਰੱਖਦੀ ਅਤੇ ਕੀ ਭੇਜਦੀ ਹੈ, ਉਸ ਵਿੱਚ ਲਿਖਿਆ ਹੈ। ਇਹ ਇੰਟਰਨੈੱਟ ਤੋਂ ਬਿਨਾਂ ਵੀ ਪੜ੍ਹੀ ਜਾ ਸਕਦੀ ਹੈ।';
  String get refundTitle => 'ਇਸ ਰਿਫੰਡ ਦੀ ਖਰੀਦਦਾਰੀ ਨਹੀਂ ਮਿਲੀ';
  String get refundDetail =>
      'ਸਾਨੂੰ ਪਹਿਲਾਂ ਦੀ ਅਜਿਹੀ ਕੋਈ ਇੱਕ ਖਰੀਦਦਾਰੀ ਨਹੀਂ ਮਿਲੀ ਜਿਸਦਾ ਇਹ ਰਿਫੰਡ ਹੋਵੇ। ਖਰੀਦਦਾਰੀ ਅਤੇ '
      'ਰੈਫ਼ਰੈਂਸ ਦੇਖ ਲਓ। ਤੁਹਾਡਾ ਕੁੱਲ ਖਰਚਾ ਨਹੀਂ ਬਦਲਿਆ।';
  String get whichOrder => 'ਇਹ ਕਿਹੜੇ ਆਰਡਰ ਦਾ ਰਿਫੰਡ ਹੈ?';
  String get leaveOut => 'ਇਸਨੂੰ ਸ਼ਾਮਲ ਨਾ ਕਰੋ';
  String takenOff(String category) => '$category ਦੇ ਖਰਚੇ ਵਿੱਚੋਂ ਘਟਾ ਦਿੱਤਾ ਗਿਆ।';
  String get isDuplicate => 'ਇਹ ਪਹਿਲਾਂ ਤੋਂ ਸ਼ਾਮਲ ਪੇਮੈਂਟ ਦਾ ਦੂਜਾ ਰਿਕਾਰਡ ਹੈ।';
  String get isMerged => 'ਇਹ ਉਸੇ ਪੇਮੈਂਟ ਦਾ ਇੱਕ ਹੋਰ ਰਿਕਾਰਡ ਹੈ। ਪੇਮੈਂਟ ਇੱਕ ਵਾਰ ਹੀ ਸ਼ਾਮਲ ਕੀਤੀ ਗਈ ਹੈ।';
  String get isPending => 'ਜਦੋਂ ਤੱਕ ਪੇਮੈਂਟ ਪੂਰੀ ਨਹੀਂ ਹੁੰਦੀ, ਇਹ ਸ਼ਾਮਲ ਨਹੀਂ ਹੋਵੇਗੀ।';
  String get isFailed => 'ਪੇਮੈਂਟ ਫੇਲ੍ਹ ਹੋ ਗਈ, ਇਸ ਲਈ ਸ਼ਾਮਲ ਨਹੀਂ ਹੈ।';
  String get importedByYou => 'ਤੁਸੀਂ ਇੰਪੋਰਟ ਕੀਤਾ';
  String get oneOff => 'ਇੱਕ ਵਾਰ ਦੀ ਖਰੀਦਦਾਰੀ';
  String get oneOffCostly =>
      'ਇਸ ’ਤੇ ਇੱਥੋਂ ਦੀ ਆਮ ਕੀਮਤ ਦੇ ਤਿੰਨ ਗੁਣਾ ਤੋਂ ਵੀ ਵੱਧ ਖਰਚ ਹੋਇਆ, ਇਸ ਲਈ ਇਹ ਬੱਚਤ ਦੇ ਸੁਝਾਵਾਂ ਤੋਂ '
      'ਆਪਣੇ-ਆਪ ਬਾਹਰ ਰੱਖੀ ਗਈ ਹੈ।';
  String get oneOffDurable =>
      'ਇਹ ਲੰਮਾ ਸਮਾਂ ਚੱਲਣ ਵਾਲੀ ਚੀਜ਼ ਲੱਗਦੀ ਹੈ, ਇਸ ਲਈ ਇਹ ਬੱਚਤ ਦੇ ਸੁਝਾਵਾਂ ਤੋਂ ਆਪਣੇ-ਆਪ ਬਾਹਰ ਰੱਖੀ ਗਈ ਹੈ।';
  String get oneOffChosen => 'ਤੁਸੀਂ ਇਹ ਖਰੀਦਦਾਰੀ ਬੱਚਤ ਦੇ ਸੁਝਾਵਾਂ ਤੋਂ ਬਾਹਰ ਰੱਖੀ ਹੈ।';
  String get oneOffNot => 'ਇਹ ਖਰੀਦਦਾਰੀ ਬੱਚਤ ਦੇ ਸੁਝਾਵਾਂ ਵਿੱਚ ਗਿਣੀ ਜਾ ਸਕਦੀ ਹੈ।';
  String get stillSpending => 'ਇਹ ਖਰਚੇ ਵਿੱਚ ਸ਼ਾਮਲ ਰਹੇਗੀ।';
  String get oneOffOut => 'ਬੱਚਤ ਦੇ ਸੁਝਾਵਾਂ ਤੋਂ ਬਾਹਰ ਰੱਖੀ ਗਈ।';
  String get oneOffIn => 'ਹੁਣ ਬੱਚਤ ਦੇ ਸੁਝਾਵਾਂ ਵਿੱਚ ਗਿਣੀ ਜਾ ਸਕਦੀ ਹੈ।';
  String get oneOrTwoExpenses => 'ਇੱਕ ਖਰਚਾ ਜਾਂ ਦੋ?';
  String get oneOrTwoRefunds => 'ਇੱਕ ਰਿਫੰਡ ਜਾਂ ਦੋ?';
  String anotherRecord(String amount, String merchant, String day, String? time) =>
      'ਇੱਕ ਹੋਰ ਰਿਕਾਰਡ ਵਿੱਚ ਹੈ: $merchant, $amount, $day${time == null ? '' : ', $time'}। ਜਦੋਂ ਤੱਕ '
      'ਤੁਸੀਂ ਤੈਅ ਨਹੀਂ ਕਰਦੇ, ਇਹ ਐਂਟਰੀ ਕੁੱਲ ਖਰਚੇ ਵਿੱਚ ਸ਼ਾਮਲ ਨਹੀਂ ਹੋਵੇਗੀ।';
  String get markDuplicate => 'ਡੁਪਲੀਕੇਟ ਮੰਨੋ';
  String get leaveRecordOut => 'ਇਹ ਰਿਕਾਰਡ ਸ਼ਾਮਲ ਨਹੀਂ ਹੋਵੇਗਾ।';
  String get keepBothExpenses => 'ਦੋਵੇਂ ਖਰਚੇ ਰੱਖੋ';
  String get keepBothRefunds => 'ਦੋਵੇਂ ਰਿਫੰਡ ਰੱਖੋ';
  String get refundNeedsPurchase => 'ਇਸ ਰਿਫੰਡ ਦੀ ਖਰੀਦਦਾਰੀ ਅਜੇ ਨਹੀਂ ਮਿਲੀ।';
  String get keepSeparate => 'ਇਸਨੂੰ ਵੱਖਰੇ ਲੈਣ-ਦੇਣ ਵਜੋਂ ਰੱਖੋ।';
  String weekTotal(String amount) => 'ਹਫ਼ਤੇ ਦਾ ਕੁੱਲ $amount';
  String savedWeekTotal(String amount) => 'ਸੇਵ ਹੋ ਗਿਆ। ਹਫ਼ਤੇ ਦਾ ਕੁੱਲ $amount।';
  String get whatFor => 'ਇਹ ਖਰਚਾ ਕਿਸ ਲਈ ਸੀ?';
  String get alreadyCounted =>
      'ਇਹ “ਬਿਨਾਂ ਕੈਟੇਗਰੀ” ਵਜੋਂ ਪਹਿਲਾਂ ਹੀ ਕੁੱਲ ਖਰਚੇ ਵਿੱਚ ਸ਼ਾਮਲ ਹੈ। ਸਹੀ ਕੈਟੇਗਰੀ ਚੁਣੋ।';
  String get pickedByName => 'ਨਾਮ ਦੇਖ ਕੇ ਇਸੇ ਫ਼ੋਨ ’ਤੇ ਚੁਣੀ ਗਈ। ਗਲਤ ਹੋਵੇ ਤਾਂ ਬਦਲ ਦਿਓ।';
  String get pickedByRule => 'ਤੁਸੀਂ ਇਹ ਯਾਦ ਰੱਖਣ ਲਈ ਕਿਹਾ ਸੀ, ਇਸ ਲਈ ਚੁਣੀ ਗਈ।';
  String get chosenByYou => 'ਤੁਸੀਂ ਚੁਣੀ ਹੈ।';
  String always(String merchant) => '$merchant ਲਈ ਹਮੇਸ਼ਾ ਇਹੀ ਕੈਟੇਗਰੀ ਵਰਤੋ';
  String get alwaysNote =>
      'ਇਨ੍ਹਾਂ ਦੀਆਂ ਬਾਕੀ ਪੁਰਾਣੀਆਂ ਅਤੇ ਨਵੀਆਂ ਪੇਮੈਂਟਾਂ ਵਿੱਚ ਵੀ ਇਹੀ ਕੈਟੇਗਰੀ ਲੱਗੇਗੀ। ਜਿਨ੍ਹਾਂ ਦੀ '
      'ਕੈਟੇਗਰੀ ਤੁਸੀਂ ਆਪ ਚੁਣੀ ਹੈ, ਉਹ ਨਹੀਂ ਬਦਲਣਗੀਆਂ। ਇਹ ਸਿਰਫ਼ ਇਸੇ ਫ਼ੋਨ ’ਤੇ ਯਾਦ ਰਹਿੰਦਾ ਹੈ।';
  String get saveCategory => 'ਕੈਟੇਗਰੀ ਸੇਵ ਕਰੋ';
  String savedIn(String category) => '$category ਵਿੱਚ ਸੇਵ ਹੋ ਗਿਆ।';
  String filesWaiting(int count) => '$count ${count == 1 ? 'ਫ਼ਾਈਲ' : 'ਫ਼ਾਈਲਾਂ'} ਉਡੀਕ ਵਿੱਚ';
  String get filesWaitingNote =>
      'ਜਦੋਂ ਤੱਕ ਤੁਸੀਂ ਮਨਜ਼ੂਰੀ ਨਹੀਂ ਦਿੰਦੇ, ਕੁਝ ਨਹੀਂ ਭੇਜਿਆ ਜਾਂਦਾ। ਇਨ੍ਹਾਂ ਨੂੰ ਪੜ੍ਹਵਾਓ, ਜਾਂ ਆਪ ਲਿਖੋ।';
  String checkEntries(int count) => '$count ${count == 1 ? 'ਐਂਟਰੀ' : 'ਐਂਟਰੀਆਂ'} ਜਾਂਚੋ';
  String afterRefund(String amount) => '$amount ਦਾ ਰਿਫੰਡ ਘਟਾ ਕੇ';

  String whatWas(String amount) => '$amount ਕਿਸ ਲਈ ਸਨ?';
  String get askPrivate => 'ਇੱਕ ਪੇਮੈਂਟ ਬਾਰੇ ਤੁਹਾਡਾ ਜਵਾਬ ਚਾਹੀਦਾ ਹੈ';
  String get askType => 'ਲਿਖੋ';
  String askAlways(String category) => 'ਹਮੇਸ਼ਾ $category';
  String get askUnsure => 'ਇਸ ਨਾਲ ਕੋਈ ਕੈਟੇਗਰੀ ਨਹੀਂ ਮਿਲੀ। ਇੱਕ ਚੁਣੋ, ਜਾਂ ਸਭ ਵੇਖਣ ਲਈ ਟੈਪ ਕਰੋ।';
  String get askNotSaved => 'ਅਜੇ ਸੇਵ ਨਹੀਂ ਹੋਇਆ। ਪੂਰਾ ਕਰਨ ਲਈ ਟੈਪ ਕਰੋ।';
  String get askWaiting => 'ਇੱਕ ਪੇਮੈਂਟ ਅਲਰਟ ਉਡੀਕ ਵਿੱਚ ਹੈ';
  String get askWaitingBody => 'ਇਸਨੂੰ ਸੇਵ ਕਰਨ ਲਈ PaisaPilot ਖੋਲ੍ਹੋ।';
  String get amountHidden => 'ਰਕਮ ਲੁਕਾਈ ਹੋਈ ਹੈ';
  String asideThisWeek(String amount) => 'ਇਸ ਹਫ਼ਤੇ $amount ਵੱਖ ਰੱਖੇ';
  String get widgetNoGoal => 'PaisaPilot ਵਿੱਚ ਟੀਚਾ ਰੱਖੋ';
}
