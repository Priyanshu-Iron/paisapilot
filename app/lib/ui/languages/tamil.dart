// ignore_for_file: annotate_overrides
import '../../domain/calendar.dart';
import '../../domain/entry.dart';
import '../../domain/setup.dart';
import 'safety_in_english.dart';

/// No Tamil reader has checked this yet. Names of months and days are from CLDR.
class Tamil extends SafetyInEnglish {
  const Tamil();

  AppLanguage get language => AppLanguage.tamil;
  DateNames get dates => const DateNames(
    months: [
      'ஜனவரி',
      'பிப்ரவரி',
      'மார்ச்',
      'ஏப்ரல்',
      'மே',
      'ஜூன்',
      'ஜூலை',
      'ஆகஸ்ட்',
      'செப்டம்பர்',
      'அக்டோபர்',
      'நவம்பர்',
      'டிசம்பர்',
    ],
    short: [
      'ஜன.',
      'பிப்.',
      'மார்.',
      'ஏப்.',
      'மே',
      'ஜூன்',
      'ஜூலை',
      'ஆக.',
      'செப்.',
      'அக்.',
      'நவ.',
      'டிச.',
    ],
    weekdays: ['திங்.', 'செவ்.', 'புத.', 'வியா.', 'வெள்.', 'சனி', 'ஞாயி.'],
  );

  String get conflictSummary => 'விவரங்கள் பொருந்தவில்லை, செலவில் சேர்க்கவில்லை';
  String get shakySummary => 'தெளிவாகப் படிக்க முடியவில்லை, இன்னும் மொத்தத்தில் சேர்க்கவில்லை';
  String get shakyTitle => 'இதைச் சரியாகப் படித்தோமா?';
  String get shakyHelp =>
      'இதில் சில விவரங்கள் தெளிவாக இல்லை, அதனால் மொத்தத்தில் சேர்க்கவில்லை. தொகையையும் தேதியையும் '
      'சரிபார்க்கவும்.';
  String get shakyRight => 'ஆம், மொத்தத்தில் சேர்';
  String get shakyFix => 'மாற்று';
  String get shakyRemove => 'நீக்கு';
  String get unclearType => 'வகையைத் தேர்ந்தெடுக்கவும், செலவில் சேர்க்கவில்லை';
  String get transaction => 'பரிவர்த்தனை';
  String get partyUnknown => 'பெயர் கிடைக்கவில்லை';
  String get chooseType => 'என்ன நடந்தது?';
  String get changeType => 'பரிவர்த்தனை வகையை மாற்று';
  String get typeHelp => 'உங்கள் பேமெண்ட் ஆப்பில் பார்க்கவும். பர்ச்சேஸ் மட்டுமே செலவில் சேரும்.';
  String get conflictHelp =>
      'விவரங்கள் பொருந்தவில்லை. பேமெண்ட் ஆப்பில் தொகையையும் ரெஃபரன்ஸ் எண்ணையும் சரிபார்க்கவும். '
      'உங்களுக்கு உறுதியாகத் தெரிந்ததை மட்டும் தேர்ந்தெடுக்கவும்.';
  String get receivedMoney => 'பணம் வந்தது';
  String get transferMoney => 'அனுப்பிய அல்லது திருப்பிக் கொடுத்த பணம்';
  String get purchase => 'பர்ச்சேஸ்';
  String get outgoing => 'பணம் சென்றது';
  String get refundType => 'ரீஃபண்ட்';
  String get notSpent => 'செலவில் சேராது';
  String get gotMoney => 'எனக்குப் பணம் வந்தது';
  String get sentMoney => 'பணம் அனுப்பினேன் அல்லது திருப்பிக் கொடுத்தேன் (செலவு அல்ல)';
  String get bought => 'இது ஒரு பர்ச்சேஸ்';
  String get wentThrough => 'இந்த பேமெண்ட் வெற்றியடைந்ததா?';
  String get checkStatus => 'உங்கள் பேமெண்ட் ஆப்பில் நிலையைப் பார்க்கவும்.';
  String get succeeded => 'ஆம், வெற்றியடைந்தது';
  String get didFail => 'பேமெண்ட் தோல்வியடைந்தது';
  String get later => 'பிறகு முடிவு செய்';
  String get typeSaved => 'சேவ் ஆனது. உங்கள் மொத்தமும் அப்டேட் ஆகிவிட்டது.';
  String get paymentRef => 'ரெஃபரன்ஸ் எண்';
  String get fromAlert => 'பேமெண்ட் அலர்ட்டில் இருந்து';
  String get fromScreenshot => 'ஸ்க்ரீன்ஷாட்டில் இருந்து படித்தது';
  String get fromVoice => 'குரலில் சொன்னது';
  String get fromStatement => 'ஸ்டேட்மென்ட்டில் இருந்து படித்தது';
  String get fromMessage => 'மெசேஜில் இருந்து படித்தது';
  String reportedBy(String name) => '$name தெரிவித்தது';
  String get edit => 'திருத்து';
  String get recordedAs => 'பதிவான பெயர்:';
  String get back => 'பின்செல்';
  String get saveFailed =>
      'இதை இந்த ஃபோனில் சேவ் செய்ய முடியவில்லை, அதனால் எதுவும் மாறவில்லை. ஸ்டோரேஜைப் '
      'பார்த்துவிட்டு மீண்டும் முயற்சி செய்யவும்.';
  String get undo => 'பழையபடி மாற்று';
  String get retry => 'மீண்டும் முயற்சி செய்';
  String get invalidGoal =>
      'சேவ் செய்த இலக்கைப் படிக்க முடியவில்லை. அதற்குப் பதிலாகப் புதிய இலக்கை அமைக்கவும். உங்கள் '
      'பதிவுகள் அப்படியே உள்ளன.';
  String get cancel => 'ரத்து செய்';
  String get chooseLanguage => 'மொழியைத் தேர்ந்தெடுக்கவும்';
  String get languageCoverage =>
      'தினமும் பயன்படுத்தும் திரைகள் தமிழில் உள்ளன: “இன்று”, “பதிவுகள்”, “அலசல்”, செலவு '
      'சேர்க்கும் படிவம், இலக்குகள். “சேமிப்பு”, ஃபைல்களைப் படிப்பது, Sarvam, “செட்டிங்ஸ்” ஆகியவை '
      'இன்னும் ஆங்கிலத்தில் உள்ளன. அனுமதி, உங்கள் Sarvam கீ, டேட்டாவை அழிப்பது பற்றிய செய்திகளும் '
      'ஆங்கிலத்தில்தான் உள்ளன. தமிழ் படிக்கும் யாரும் இந்தச் சொற்களை இன்னும் சரிபார்க்கவில்லை.';
  String step(int number, int total) => 'படி $number / $total';
  String get welcomeFirst => 'உங்கள் செலவுக் கணக்கு';
  String get welcomeSecond => 'உங்களிடமே இருக்கும்.';
  String get welcomeBody =>
      'பணம் எங்கே போகிறது என்று பாருங்கள், தெளிவில்லாததைச் சரிபாருங்கள், எவ்வளவு சேமிக்கலாம் '
      'என்று திட்டமிடுங்கள்.';
  String get sampleLedger => 'மாதிரிக் கணக்கு';
  String get sampleDate => '22 நவ.';
  String get sampleTotal => 'அன்றைய செலவு';
  String get sampleNote => 'இது ஒரு கற்பனை உதாரணம். உங்கள் செலவுக் கணக்கு காலியாகத் தொடங்கும்.';
  String get localTitle => 'உங்கள் செலவுக் கணக்கு என்க்ரிப்ட் செய்யப்பட்டுள்ளது';
  String get localBody =>
      'இது இந்த ஃபோனில் என்க்ரிப்ட் ஆகி இருக்கும். அக்கவுண்ட், பேங்க் லாகின், டிராக்கிங் எதுவும் '
      'இல்லை. எங்களிடம் இதன் நகல் இல்லை, அதனால் ஃபோன் தொலைந்தால் எங்களால் மீட்டுத் தர முடியாது.';
  String get offlineTitle => 'இன்டர்நெட் இல்லாமலும் வேலை செய்யும்';
  String get offlineBody =>
      'செலவுகளைச் சேர்க்கவும் மொத்தத்தைக் கணக்கிடவும் இன்டர்நெட் ஒருபோதும் தேவையில்லை.';
  String get approvalTitle =>
      'அசிஸ்டன்ட்டுக்கு அனுப்பும் ஒவ்வொரு செய்திக்கும் உங்கள் ஒப்புதல் தேவை';
  String get approvalBody =>
      'Sarvam அசிஸ்டன்ட் கட்டாயமில்லை, இப்போது ஆஃபில் உள்ளது. நீங்கள் ஆன் செய்தாலும், ஒவ்வொரு '
      'செய்தியும் ஸ்க்ரீன்ஷாட்டும் ரெக்கார்டிங்கும் நீங்கள் பார்த்து “Send once” தட்டிய பிறகு '
      'மட்டுமே அனுப்பப்படும்.';
  String get getStarted => 'தொடங்கு';
  String get captureTitle => 'செலவுகளை எப்படிச் சேர்ப்பீர்கள்?';
  String get captureBody =>
      'இங்கே எதைத் தேர்ந்தெடுத்தாலும், செலவை எப்போதும் நீங்களே டைப் செய்து சேர்க்கலாம்.';
  String get manualTitle => 'நீங்களே சேர்ப்பது';
  String get manualBody =>
      'தொகையையும் கடையின் பெயரையும் டைப் செய்யவும். எந்த அனுமதியும் தேவையில்லை.';
  String get manualApps =>
      '“பணம் செலுத்திய முறை” பட்டியலில் இந்த ஃபோனில் உள்ள UPI ஆப்கள் இருக்கும். UPI லிங்க்கைத் '
      'திறக்கும் பேங்க் ஆப்களும் அதில் இருக்கும்.';
  String get useManual => 'நானே சேர்க்கிறேன்';
  String get manualOnly =>
      'செலவுகளை நீங்களே சேர்க்க வேண்டும். மற்ற ஆப்களின் அலர்ட்களைப் படிக்க iPhone எந்த ஆப்பையும் '
      'அனுமதிப்பதில்லை, அதனால் PaisaPilot ஆப்பால் பேமெண்ட்களைத் தானாகச் சேர்க்க முடியாது.';
  String get optional => 'கட்டாயமில்லை';
  String get changeLater => 'இதை எப்போது வேண்டுமானாலும் “செட்டிங்ஸ்” பகுதியில் மாற்றலாம்.';
  String get continueWithAlerts => 'தொடர்';
  String get continueManually => 'நானே சேர்க்கிறேன், தொடர்';
  String get setGoal => 'சேமிப்பு இலக்கை அமை';
  String get goalOffer => 'கட்டாயமில்லை. ஒரு இலக்கைக் கண்முன் வைத்திருங்கள்.';
  String get goalBody =>
      'கட்டாயமில்லை. PaisaPilot உங்கள் இலக்கை “இன்று” பக்கத்தில் காட்டும். உங்கள் பணத்தை அது எங்கும் அனுப்பாது. நீங்கள் எடுத்து வைத்ததாகச் சொல்லும் தொகை மட்டுமே கணக்கிடப்படும்.';
  String get goalName => 'எதற்காகச் சேமிக்கிறீர்கள்?';
  String get goalNameError => 'ஒரு சிறிய பெயரை டைப் செய்யவும்';
  String get goalAmount => 'இலக்குத் தொகை (ரூபாயில்)';
  String get goalAmountError => '12000 போன்ற தொகையை டைப் செய்யவும், ₹1 கோடி வரை';
  String get saveGoal => 'இலக்கை சேவ் செய்';
  String get skipGoal => 'இப்போது வேண்டாம்';
  String get editGoal => 'உங்கள் சேமிப்பு இலக்கு';
  String get removeGoal => 'இலக்கை நீக்கு';
  String get goalSaved => 'இலக்கு சேவ் ஆனது.';
  String get goalRemoved => 'இலக்கு நீக்கப்பட்டது.';
  String goalTarget(String amount) => 'இலக்கு $amount. இதுவரை எதுவும் எடுத்து வைக்கவில்லை.';
  String goalProgress(String saved, String target) => '$target இல் $saved எடுத்து வைத்துள்ளீர்கள்';
  String goalReached(String saved, String target) =>
      'இலக்கை எட்டிவிட்டீர்கள்: $target இல் $saved எடுத்து வைத்துள்ளீர்கள்';
  String get asideAmount => 'எடுத்து வைத்த தொகை (ரூபாயில்)';
  String get addAside => 'இலக்கில் சேர்';
  String asideAdded(String amount) => 'இலக்கில் $amount சேர்க்கப்பட்டது.';
  String takeBackAside(String amount, String date) => '$date அன்று சேர்த்த $amount ஐ நீக்கு';
  String get takeOutAside => 'கொஞ்சம் பணம் எடுத்தேன்';
  String asideTakenOut(String amount) => 'இலக்கிலிருந்து $amount குறைக்கப்பட்டது.';
  String asideTooMuch(String amount) => 'இலக்கில் அவ்வளவு பணம் இல்லை. இப்போது $amount உள்ளது.';
  String asideTakenBack(String amount) => '$amount நீக்கப்பட்டது.';
  String get alertStalled =>
      'ஒரு அலர்ட்டை சேவ் செய்ய முடியவில்லை. ஸ்டோரேஜைப் பார்க்கவும். விடுபட்ட பேமெண்ட்களை நீங்களே '
      'சேர்க்கவும்.';
  String get alertsUnsaved =>
      'சில அலர்ட்கள் இன்னும் சேவ் ஆகவில்லை. சிறிது நேரம் மீண்டும் முயற்சி செய்கிறோம்.';
  String get coverageTitle => 'இன்று பதிவானவை';
  String get coverageNone => 'இன்று இன்னும் எந்த பேமெண்ட்டும் பதிவாகவில்லை.';
  String get coverageHeld => '“சரிபார்க்க” பகுதியில் உள்ளவை';
  String get checkBalance => 'பேங்க் பேலன்ஸைச் சரிபார்';
  String get balanceLeavesOut =>
      'கேஷ், கார்டு பேமெண்ட்கள் இதில் இல்லை. எதுவும் தானாகச் சேர்க்கப்படாது.';
  String get balanceDetail =>
      'உங்கள் பேங்க் இப்போது காட்டும் பேலன்ஸை டைப் செய்யவும். PaisaPilot அதை முந்தைய பேலன்ஸுடன் '
      'ஒப்பிடும். அது இந்த ஃபோனிலேயே இருக்கும்.';
  String get balanceNow => 'இப்போதைய பேலன்ஸ்';
  String get balanceUnclear => '12,450 போன்ற தொகையை டைப் செய்யவும்';
  String get balanceSay => 'குரலில் சொல்';
  String get balanceSave => 'பேலன்ஸை சேவ் செய்';
  String get balancesForget => 'சேவ் செய்த பேலன்ஸை நீக்கு';
  String get balancesForgotten => 'சேவ் செய்த பேலன்ஸ் விவரங்கள் நீக்கப்பட்டன.';
  String coverageTally(int count, String total) =>
      '$count ${count == 1 ? 'பேமெண்ட்' : 'பேமெண்ட்கள்'} · $total';
  String balanceFirst(String balance) =>
      'பேலன்ஸ் குறிக்கப்பட்டது: $balance. எது விடுபட்டது என்று தெரிந்துகொள்ள, பிறகு மீண்டும் '
      'சரிபார்க்கவும்.';
  String balanceGap(String amount, String since) =>
      '$since முதல் $amount எதற்குச் சென்றது என்று தெரியவில்லை';
  String balanceMore(String amount, String since) =>
      '$since முதல் பதிவானதை விட $amount அதிகமாக வந்துள்ளது';
  String balanceFits(String since) => '$since முதல் எல்லாம் சரியாகப் பொருந்துகிறது';
  String sourceName(EntrySource source) => switch (source) {
    EntrySource.alert => 'பேமெண்ட் அலர்ட்கள்',
    EntrySource.screenshot => 'ஸ்க்ரீன்ஷாட்கள்',
    EntrySource.voice => 'குரல்',
    EntrySource.manual => 'நீங்கள் சேர்த்தவை',
    EntrySource.statement => 'ஸ்டேட்மென்ட்கள்',
    EntrySource.message => 'மெசேஜ்கள்',
    EntrySource.import => 'இம்போர்ட் செய்தவை',
  };
  String get alertsNotRunning =>
      'பேமெண்ட் அலர்ட்கள் ஆஃபில் உள்ளன. விடுபட்ட பேமெண்ட்களை நீங்களே சேர்க்கவும்.';
  String lastAlert(String when) => 'கடைசியாகப் பதிவான பேமெண்ட் அலர்ட்: $when.';
  String unreadAlerts(int count) => count == 1
      ? '1 பேமெண்ட் அலர்ட்டைப் படிக்க முடியவில்லை. அதை நீங்களே சேர்க்கவும்.'
      : '$count பேமெண்ட் அலர்ட்களைப் படிக்க முடியவில்லை. அவற்றை நீங்களே சேர்க்கவும்.';
  String droppedAlerts(int count) =>
      '${count == 1 ? '1 அலர்ட் விடுபட்டது' : '$count அலர்ட்கள் விடுபட்டன'}. பேமெண்ட் ஏதும் '
      'விடுபட்டுள்ளதா என்று பார்க்கவும்.';
  String get today => 'இன்று';
  String get transactions => 'பதிவுகள்';
  String get save => 'சேமிப்பு';
  String get settings => 'செட்டிங்ஸ்';
  String get recordedSpend => 'பதிவான செலவு';
  String get week => 'வாரம்';
  String get month => 'மாதம்';
  String get addExpense => 'செலவைச் சேர்';
  String get addScreenshot => 'ஸ்க்ரீன்ஷாட்டில் இருந்து சேர்';
  String get addFile => 'PDF, CSV அல்லது Excel ஃபைலில் இருந்து சேர்';
  String get addMessage => 'மெசேஜில் இருந்து சேர்';
  String get addVoice => 'குரல் மூலம் சேர்';
  String get emptyTitle => 'இன்னும் எந்தச் செலவும் பதிவாகவில்லை';
  String get emptyBody =>
      'முதல் செலவைச் சேர்க்கவும், அது ₹20 டீயாக இருந்தாலும் சரி. உங்கள் வாரம் இங்கிருந்து '
      'தொடங்கும்.';
  String get recent => 'சமீபத்திய பதிவுகள்';
  String get viewAll => 'எல்லாவற்றையும் பார்';
  String get insights => 'அலசல்';
  String get insightsEmptyTitle => 'பணம் எங்கே போகிறது என்று பாருங்கள்';
  String get insightsEmptyBody =>
      'ஒரு செலவையோ பேங்க் ஸ்டேட்மென்ட்டையோ சேர்க்கவும். பிறகு இந்தப் பக்கம் உங்கள் செலவை பேமெண்ட் '
      'ஆப், கேட்டகரி, காலம் வாரியாகக் காட்டும்.';
  String get nothingInPeriod => 'இந்தக் காலத்தில் எந்தச் செலவும் பதிவாகவில்லை.';
  String get askMoney => 'உங்கள் செலவைக் கேளுங்கள்';
  String get askMoneyDetail =>
      'எங்கே தொடங்குவது, எது கூடியது, எது திரும்பத் திரும்ப வருகிறது. இந்தப் பக்கம் ஆங்கிலத்தில் உள்ளது.';
  String get earlierPeriod => 'முந்தையது';
  String get laterPeriod => 'அடுத்தது';
  String get byApp => 'பேமெண்ட் ஆப் வாரியாக';
  String get byCategory => 'கேட்டகரி வாரியாக';
  String get topPlaces => 'அதிகம் செலவான இடங்கள்';
  String get notKnown => 'தெரியவில்லை';
  String get nameTheApp =>
      'எந்த ஆப்பைப் பயன்படுத்தினீர்கள் என்பது ஸ்டேட்மென்ட்டில் பெரும்பாலும் இருக்காது. அதைச் '
      'சேர்க்க, “தெரியவில்லை” என்பதைத் தட்டி, ஒரு பேமெண்ட்டைத் திறந்து, “திருத்து” என்பதைத் '
      'தட்டவும். ஒரே ஃபைலில் இருந்து வந்த எல்லா பேமெண்ட்களுக்கும் “பணம் செலுத்திய முறை” என்பதை '
      'ஒரே முறையில் தேர்ந்தெடுக்கலாம்.';
  String get workedOutHere => 'PaisaPilot பதிவு செய்தவற்றை வைத்து, இந்த ஃபோனிலேயே கணக்கிடப்பட்டது.';
  String soFar(String period) => '$period, இதுவரை';
  String payments(int count) => count == 1 ? '1 பேமெண்ட்' : '$count பேமெண்ட்கள்';
  String comparedWith(String amount, int way, String before, {required bool sameDays}) {
    final when = sameDays ? '$before காலத்தின் இதே நாட்களை' : '$before காலத்தை';
    return way == 0
        ? '$when விட அதிகமும் இல்லை, குறைவும் இல்லை'
        : '$when விட $amount ${way > 0 ? 'அதிகம்' : 'குறைவு'}';
  }

  String get howTotal => 'இந்த மொத்தம் எப்படிக் கணக்கிடப்பட்டது';
  String get notInTotal => 'இந்த மொத்தத்தில் சேராதவை';
  String smallRepeats(String shop, int count, String limit, String amount) =>
      '$shop: $limit அல்லது அதற்குக் குறைவான $count பேமெண்ட்கள், மொத்தம் $amount.';
  String grewMost(String category, String amount) =>
      'அதிகமாக உயர்ந்த செலவு $category: $amount கூடுதல்.';
  String waitingNotCounted(int count) => count == 1
      ? '1 பதிவு “சரிபார்க்க” பகுதியில் உள்ளது. அது மொத்தத்தில் சேர்க்கப்படவில்லை.'
      : '$count பதிவுகள் “சரிபார்க்க” பகுதியில் உள்ளன. அவை மொத்தத்தில் சேர்க்கப்படவில்லை.';
  List<String> get categories => const [
    'உணவு',
    'பயணம்',
    'மளிகை',
    'ஷாப்பிங்',
    'பில்கள்',
    'உடல்நலம்',
    'கல்வி',
    'பொழுதுபோக்கு',
    'மற்றவை',
    'கேட்டகரி இல்லை',
  ];
  String get otherUpi => 'மற்ற UPI';
  String get card => 'கார்டு';
  String get cash => 'கேஷ்';
  String get bankTransfer => 'பேங்க் டிரான்ஸ்ஃபர்';
  String get otherWay => 'வேறு முறை';
  String get unknownWay => 'தெரியவில்லை';
  String get paidViaLabel => 'பணம் செலுத்திய முறை';
  String get anotherApp => 'வேறு ஆப்';
  String get newExpense => 'புதிய செலவு';
  String get amountInRupees => 'தொகை (ரூபாயில்)';
  String get amountError => '250 அல்லது 99.50 போன்ற தொகையை டைப் செய்யவும்';
  String get whereSpent => 'எங்கே செலவு செய்தீர்கள்?';
  String get whereError => 'கடையின் பெயரை அல்லது ஒரு குறிப்பை டைப் செய்யவும்';
  String get category => 'கேட்டகரி';
  String get saveExpense => 'செலவை சேவ் செய்';
  String added(String amount) => '$amount சேர்க்கப்பட்டது.';
  String optionalLabel(String label) => '$label (கட்டாயமில்லை)';
  String get editTitle => 'பரிவர்த்தனையைத் திருத்து';
  String get name => 'பெயர்';
  String get nameError => 'பெயரை டைப் செய்யவும்';
  String alsoForOthers(int count) =>
      'இதனுடன் சேர்க்கப்பட்ட '
      '${count == 1 ? 'மற்ற 1 பேமெண்ட்டுக்கும்' : 'மற்ற $count பேமெண்ட்களுக்கும்'} இதையே '
      'பயன்படுத்து';
  String get alsoForOthersNote =>
      'எப்படிப் பணம் செலுத்தப்பட்டது என்ற விவரம் இல்லாதவற்றுக்கு மட்டும்.';
  String get fixedByAlert =>
      'தொகையும் தேதியும் பேமெண்ட் அலர்ட்டில் இருந்து வந்தவை, அதனால் அவற்றை மாற்ற முடியாது.';
  String get fixedByRecords =>
      'தொகையும் தேதியும் ஒன்றுக்கு மேற்பட்ட பதிவுகளில் இருந்து வந்தவை, அதனால் அவற்றை மாற்ற '
      'முடியாது.';
  String get saveChanges => 'மாற்றங்களை சேவ் செய்';
  String get review => 'சரிபார்க்க';
  String get nothingToCheck => 'சரிபார்க்க எதுவும் இல்லை';
  String get allIncluded =>
      'எங்களால் படிக்க முடிந்த ஒவ்வொரு பேமெண்ட்டும் உங்கள் மொத்தத்தில் உள்ளது.';
  String get onlyYou =>
      'இவற்றை நீங்கள் மட்டுமே முடிவு செய்ய முடியும். எதையும் பிறகு பார்த்துக்கொள்ளலாம்.';
  String get searchHint => 'கடை, தொகை தேடவும்';
  String get all => 'எல்லாம்';
  String get expenses => 'செலவுகள்';
  String get refunds => 'ரீஃபண்ட்கள்';
  String get noMatches => 'பொருந்தும் பதிவுகள் இல்லை';
  String get clearSearch => 'தேடலையும் ஃபில்டர்களையும் நீக்கு';
  String get whenPaid => 'தேதி';
  String get chooseDates => 'தேதிகளைத் தேர்வுசெய்யுங்கள்';
  String get resetFilters => 'ஃபில்டர்களை நீக்கு';
  String cameBack(String amount) =>
      '$amount வேறு பேமெண்ட்களுக்காகத் திரும்ப வந்தது, அதனால் இந்தப் பகுதிகளின் கூட்டுத்தொகை மொத்தத்தை விட அதிகம்.';
  String spent(String amount) => '$amount செலவு';
  String get recorded => 'பதிவானது';
  String get samePayment => 'அதே பேமெண்ட்';
  String get duplicate => 'டூப்ளிகேட்';
  String get pending => 'பெண்டிங்';
  String get failed => 'தோல்வி';
  String get needsCategory => 'மொத்தத்தில் சேர்ந்தது, கேட்டகரி தேவை';
  String get maybeDuplicate => 'டூப்ளிகேட்டாக இருக்கலாம், மொத்தத்தில் சேர்க்கவில்லை';
  String get maybeFailed => 'வெற்றியடையாமல் இருக்கலாம், மொத்தத்தில் சேர்க்கவில்லை';
  String get refundAlone => 'பர்ச்சேஸ் இல்லாத ரீஃபண்ட், செலவில் இருந்து கழிக்கவில்லை';
  String get entryRemoved => 'இந்தப் பதிவு நீக்கப்பட்டது.';
  @override
  String get notTransaction => 'இது பரிவர்த்தனை அல்ல';
  @override
  String newIn(String version) => 'v$version இல் புதியவை';
  @override
  String get newShops =>
      'வங்கி டெபிட்டில் கேரேஜ், மருந்துக் கடை, மளிகைக் கடை போன்ற ஒரு வணிகத்தின் பெயர் தெளிவாக இருந்தால், அது இனி கேட்காமலே செலவில் சேரும். ஒரு நபரின் பெயருக்கான டெபிட் இப்போதும் கேட்கும். அதனால் பழைய மொத்தம் கூடலாம்.';
  @override
  String get newRefunds =>
      'ரீஃபண்ட் இப்போது அதன் வாங்குதலுடன் பொருத்தப்படும். ஒரே பேமெண்ட் இரண்டு முறை தெரிவிக்கப்பட்டால் ஒரு முறை மட்டுமே கணக்கிடப்படும். செலவை விட ரீஃபண்ட் அதிகமான நாளின் மொத்தம் மைனஸில் காட்டப்படும். அதனால் பழைய மொத்தம் குறையலாம்.';
  @override
  String get newMissing =>
      'வங்கி ஸ்டேட்மெண்ட்டைத் திறந்த பிறகு, கடந்த 7 அல்லது 30 நாட்களில் உங்கள் கணக்கில் இல்லாத பேமெண்ட்களை இப்போது தேடலாம். எதைச் சேர்ப்பது என்பதை நீங்களே தேர்ந்தெடுக்கலாம். சேர்த்ததை ஒரே முறையில் நீக்கலாம்.';
  @override
  String get newPlace =>
      'தானாகப் படிக்கப்பட்ட பேமெண்ட்டை எங்கே செலவு செய்தீர்கள் என்று இப்போது எழுதலாம். இது கட்டாயமில்லை. அடுத்த முறை அதே பெயர் மீண்டும் காட்டப்படும்.';
  @override
  String get newFood =>
      'மேலும் பல உணவுக் கடைகளுக்கு இப்போது தானாகவே கேட்டகரி கிடைக்கும். ஒரு கடைக்கு எப்போதும் ஒரே கேட்டகரியைத் தேர்ந்தெடுத்திருந்தால், அதன் வங்கி டெபிட்கள் இனி கேட்காமலே சேரும். அதனால் பழைய மொத்தம் கூடலாம்.';
  @override
  String get newAdverts =>
      'வவுச்சர், பரிசு விளம்பரங்களை PaisaPilot இனி கட்டணம் என்று தவறாக எடுத்துக்கொள்ளாது.';
  @override
  String get newDiscard =>
      '“$review” பகுதியில் உள்ள ஓர் அறிவிப்பு உண்மையில் கட்டணமே இல்லை என்றால், அதைத் திறந்து “$notTransaction” என்பதைத் தட்டவும். அதைத் திரும்பப் பெறவும் முடியும்.';
  @override
  String get newOpening =>
      'ஆப் திறக்கும்போது இப்போது சுமார் ஒரு நொடி முழுத் திரையிலும் அதன் லோகோ தெரியும். போனில் அனிமேஷன்கள் நிறுத்தப்பட்டிருந்தால் ஆப் நேரடியாகத் திறக்கும்.';
  @override
  String get gotIt => 'புரிந்தது';
  String get inEnglish => 'இந்தப் பக்கம் ஆங்கிலத்தில் உள்ளது.';
  String get newPrivacy =>
      'செட்டிங்ஸில் இப்போது தனியுரிமைக் கொள்கை உள்ளது. ஆப் எதைப் படிக்கிறது, எதை வைத்திருக்கிறது, எதை அனுப்புகிறது என்று அதில் உள்ளது. இணையம் இல்லாமலும் படிக்கலாம்.';
  String get refundTitle => 'இந்த ரீஃபண்டுக்கான பர்ச்சேஸ் கிடைக்கவில்லை';
  String get refundDetail =>
      'இந்த ரீஃபண்ட் முந்தைய எந்த பர்ச்சேஸுக்கானது என்று எங்களால் கண்டுபிடிக்க முடியவில்லை. '
      'பர்ச்சேஸையும் ரெஃபரன்ஸ் எண்ணையும் சரிபார்க்கவும். உங்கள் மொத்தம் மாறவில்லை.';
  String get whichOrder => 'இது எந்த ஆர்டருக்கான ரீஃபண்ட்?';
  String get leaveOut => 'செலவில் இருந்து கழிக்க வேண்டாம்';
  String takenOff(String category) => '“$category” செலவில் இருந்து கழிக்கப்பட்டது.';
  String get isDuplicate => 'ஏற்கனவே மொத்தத்தில் உள்ள ஒரு பேமெண்ட்டின் இரண்டாவது பதிவு இது.';
  String get isMerged =>
      'இது அதே பேமெண்ட்டின் இன்னொரு பதிவு. ஒருமுறை மட்டுமே மொத்தத்தில் சேர்க்கப்பட்டுள்ளது.';
  String get isPending => 'பேமெண்ட் வெற்றியடைந்தால் மட்டுமே மொத்தத்தில் சேரும்.';
  String get isFailed => 'பேமெண்ட் தோல்வியடைந்ததால், மொத்தத்தில் சேர்க்கவில்லை.';
  String get importedByYou => 'நீங்கள் இம்போர்ட் செய்தது';
  String get oneOff => 'ஒருமுறை பர்ச்சேஸ்';
  String get oneOffCostly =>
      'இதன் விலை இங்கே வழக்கமாக ஆகும் விலையைப் போல மூன்று மடங்குக்கும் அதிகம், அதனால் சேமிப்பு '
      'யோசனைகளில் இருந்து தானாக விலக்கப்பட்டது.';
  String get oneOffDurable =>
      'இது நீண்ட நாள் பயன்படும் பொருள் போலத் தெரிகிறது, அதனால் சேமிப்பு யோசனைகளில் இருந்து தானாக '
      'விலக்கப்பட்டது.';
  String get oneOffChosen =>
      'இந்த பர்ச்சேஸை சேமிப்பு யோசனைகளில் இருந்து விலக்க நீங்கள் தேர்ந்தெடுத்தீர்கள்.';
  String get oneOffNot => 'இந்த பர்ச்சேஸ் சேமிப்பு யோசனைகளில் சேர்க்கப்படலாம்.';
  String get stillSpending => 'இது செலவாகவே கணக்கிடப்படும்.';
  String get oneOffOut => 'சேமிப்பு யோசனைகளில் இருந்து விலக்கப்பட்டது.';
  String get oneOffIn => 'சேமிப்பு யோசனைகளில் சேர்க்கப்படலாம்.';
  String get oneOrTwoExpenses => 'ஒரு செலவா, இரண்டா?';
  String get oneOrTwoRefunds => 'ஒரு ரீஃபண்டா, இரண்டா?';
  String anotherRecord(String amount, String merchant, String day, String? time) =>
      '$merchant, $amount என்று இன்னொரு பதிவு உள்ளது ($day${time == null ? '' : ', $time'}). '
      'நீங்கள் முடிவு செய்யும் வரை இந்தப் பதிவு மொத்தத்தில் சேராது.';
  String get markDuplicate => 'டூப்ளிகேட் என்று குறி';
  String get leaveRecordOut => 'இந்தப் பதிவைச் சேர்க்க வேண்டாம்.';
  String get keepBothExpenses => 'இரண்டு செலவுகளும் இருக்கட்டும்';
  String get keepBothRefunds => 'இரண்டு ரீஃபண்ட்களும் இருக்கட்டும்';
  String get refundNeedsPurchase => 'இந்த ரீஃபண்டுக்கான பர்ச்சேஸ் இன்னும் கிடைக்கவில்லை.';
  String get keepSeparate => 'இது தனிப் பரிவர்த்தனையாக இருக்கட்டும்.';
  String weekTotal(String amount) => 'வார மொத்தம் $amount';
  String savedWeekTotal(String amount) => 'சேவ் ஆனது. வார மொத்தம் $amount.';
  String get whatFor => 'இது எதற்கான செலவு?';
  String get alreadyCounted =>
      'இது ஏற்கனவே “கேட்டகரி இல்லை” என்று உங்கள் மொத்தத்தில் உள்ளது. பொருத்தமானதைத் '
      'தேர்ந்தெடுக்கவும்.';
  String get pickedByName =>
      'பெயரை வைத்து இந்த ஃபோனிலேயே தேர்ந்தெடுக்கப்பட்டது. தவறாக இருந்தால் மாற்றவும்.';
  String get pickedByRule => 'இதை நினைவில் வைக்கச் சொன்னீர்கள், அதனால் தேர்ந்தெடுக்கப்பட்டது.';
  String get chosenByYou => 'நீங்கள் தேர்ந்தெடுத்தது.';
  String always(String merchant) =>
      '$merchant பேமெண்ட்களுக்கு எப்போதும் இந்த கேட்டகரியைப் பயன்படுத்து';
  String get alwaysNote =>
      'இவர்களின் மற்ற பேமெண்ட்களுக்கும், பழையவற்றுக்கும் புதியவற்றுக்கும், இதே கேட்டகரி வரும். '
      'நீங்களே தேர்ந்தெடுத்த கேட்டகரி மாறாது. இது இந்த ஃபோனில் மட்டுமே நினைவில் இருக்கும்.';
  String get saveCategory => 'கேட்டகரியை சேவ் செய்';
  String savedIn(String category) => 'சேவ் ஆனது: $category.';
  String filesWaiting(int count) =>
      count == 1 ? '1 ஃபைல் காத்திருக்கிறது' : '$count ஃபைல்கள் காத்திருக்கின்றன';
  String get filesWaitingNote =>
      'நீங்கள் ஒப்புதல் தரும் வரை எதுவும் அனுப்பப்படாது. இவற்றைப் படிக்க வைக்கலாம், அல்லது '
      'நீங்களே டைப் செய்யலாம்.';
  String checkEntries(int count) =>
      '$count ${count == 1 ? 'பதிவைச்' : 'பதிவுகளைச்'} சரிபார்க்கவும்';
  String afterRefund(String amount) => '$amount ரீஃபண்ட் கழித்த பிறகு';

  String whatWas(String amount) => '$amount எதற்காக?';
  String get askPrivate => 'ஒரு பேமெண்ட்டுக்கு உங்கள் பதில் தேவை';
  String get askType => 'எழுதவும்';
  String askAlways(String category) => 'எப்போதும் $category';
  String get askUnsure =>
      'இதற்கு எந்த வகையும் பொருந்தவில்லை. ஒன்றைத் தேர்ந்தெடுக்கவும், அல்லது அனைத்தையும் பார்க்கத் தட்டவும்.';
  String get askNotSaved => 'இன்னும் சேமிக்கவில்லை. முடிக்கத் தட்டவும்.';
  String get askWaiting => 'ஒரு பேமெண்ட் அலர்ட் காத்திருக்கிறது';
  String get askWaitingBody => 'அதைச் சேமிக்க PaisaPilot-ஐத் திறக்கவும்.';
  String get amountHidden => 'தொகை மறைக்கப்பட்டது';
  String asideThisWeek(String amount) => 'இந்த வாரம் $amount ஒதுக்கப்பட்டது';
  String get widgetNoGoal => 'PaisaPilot-இல் இலக்கை அமைக்கவும்';
}
