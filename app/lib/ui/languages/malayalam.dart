// ignore_for_file: annotate_overrides
import '../../domain/calendar.dart';
import '../../domain/entry.dart';
import '../../domain/setup.dart';
import 'safety_in_english.dart';

/// No Malayalam reader has checked this yet. Names of months and days are from CLDR.
class Malayalam extends SafetyInEnglish {
  const Malayalam();

  AppLanguage get language => AppLanguage.malayalam;
  DateNames get dates => const DateNames(
    months: [
      'ജനുവരി',
      'ഫെബ്രുവരി',
      'മാർച്ച്',
      'ഏപ്രിൽ',
      'മേയ്',
      'ജൂൺ',
      'ജൂലൈ',
      'ഓഗസ്റ്റ്',
      'സെപ്റ്റംബർ',
      'ഒക്‌ടോബർ',
      'നവംബർ',
      'ഡിസംബർ',
    ],
    short: [
      'ജനു',
      'ഫെബ്രു',
      'മാർ',
      'ഏപ്രി',
      'മേയ്',
      'ജൂൺ',
      'ജൂലൈ',
      'ഓഗ',
      'സെപ്റ്റം',
      'ഒക്ടോ',
      'നവം',
      'ഡിസം',
    ],
    weekdays: ['തിങ്കൾ', 'ചൊവ്വ', 'ബുധൻ', 'വ്യാഴം', 'വെള്ളി', 'ശനി', 'ഞായർ'],
  );

  String get conflictSummary => 'വിവരങ്ങളിൽ വ്യത്യാസമുണ്ട്, ചെലവിൽ കൂട്ടിയിട്ടില്ല';
  String get shakySummary => 'വ്യക്തമായി വായിക്കാനായില്ല, ഇതുവരെ കണക്കിൽ കൂട്ടിയിട്ടില്ല';
  String get shakyTitle => 'ഞങ്ങൾ വായിച്ചത് ശരിയാണോ?';
  String get shakyHelp =>
      'ഇതിൽ ചിലത് വ്യക്തമല്ല, അതുകൊണ്ട് കണക്കിൽ കൂട്ടിയിട്ടില്ല. തുകയും തീയതിയും പരിശോധിക്കുക.';
  String get shakyRight => 'അതെ, കണക്കിൽ കൂട്ടുക';
  String get shakyFix => 'മാറ്റുക';
  String get shakyRemove => 'നീക്കം ചെയ്യുക';
  String get unclearType => 'തരം തിരഞ്ഞെടുക്കുക, ചെലവിൽ കൂട്ടിയിട്ടില്ല';
  String get transaction => 'ഇടപാട്';
  String get partyUnknown => 'പേര് ലഭ്യമല്ല';
  String get chooseType => 'എന്താണ് നടന്നത്?';
  String get changeType => 'ഇടപാടിന്റെ തരം മാറ്റുക';
  String get typeHelp => 'നിങ്ങളുടെ പേയ്‌മെന്റ് ആപ്പിൽ നോക്കുക. പർച്ചേസ് മാത്രമേ ചെലവിൽ കൂട്ടൂ.';
  String get conflictHelp =>
      'വിവരങ്ങളിൽ വ്യത്യാസമുണ്ട്. പേയ്‌മെന്റ് ആപ്പിൽ തുകയും റഫറൻസ് നമ്പറും പരിശോധിക്കുക. '
      'നിങ്ങൾക്ക് ഉറപ്പുള്ളത് മാത്രം തിരഞ്ഞെടുക്കുക.';
  String get receivedMoney => 'പണം കിട്ടി';
  String get transferMoney => 'അയച്ചതോ തിരികെ കൊടുത്തതോ ആയ പണം';
  String get purchase => 'പർച്ചേസ്';
  String get outgoing => 'പണം പോയി';
  String get refundType => 'റീഫണ്ട്';
  String get notSpent => 'ചെലവിൽ കൂട്ടിയിട്ടില്ല';
  String get gotMoney => 'എനിക്ക് പണം കിട്ടി';
  String get sentMoney => 'പണം അയച്ചു അല്ലെങ്കിൽ തിരികെ കൊടുത്തു (ചെലവല്ല)';
  String get bought => 'ഇതൊരു പർച്ചേസ് ആണ്';
  String get wentThrough => 'ഈ പേയ്‌മെന്റ് നടന്നോ?';
  String get checkStatus => 'നിങ്ങളുടെ പേയ്‌മെന്റ് ആപ്പിൽ സ്റ്റാറ്റസ് നോക്കുക.';
  String get succeeded => 'അതെ, നടന്നു';
  String get didFail => 'പേയ്‌മെന്റ് പരാജയപ്പെട്ടു';
  String get later => 'പിന്നീട് തീരുമാനിക്കാം';
  String get typeSaved => 'സേവ് ചെയ്തു. നിങ്ങളുടെ ആകെ ചെലവ് അപ്ഡേറ്റ് ആയി.';
  String get paymentRef => 'റഫറൻസ് നമ്പർ';
  String get fromAlert => 'പേയ്‌മെന്റ് അലേർട്ടിൽ നിന്ന്';
  String get fromScreenshot => 'സ്ക്രീൻഷോട്ടിൽ നിന്ന് വായിച്ചത്';
  String get fromVoice => 'പറഞ്ഞു ചേർത്തത്';
  String get fromStatement => 'സ്റ്റേറ്റ്‌മെന്റിൽ നിന്ന് വായിച്ചത്';
  String get fromMessage => 'മെസേജിൽ നിന്ന് വായിച്ചത്';
  String reportedBy(String name) => '$name അറിയിച്ചത്';
  String get edit => 'എഡിറ്റ് ചെയ്യുക';
  String get recordedAs => 'രേഖപ്പെടുത്തിയ പേര്:';
  String get back => 'തിരികെ';
  String get saveFailed =>
      'ഇത് ഈ ഫോണിൽ സേവ് ചെയ്യാനായില്ല, അതുകൊണ്ട് ഒന്നും മാറിയിട്ടില്ല. സ്റ്റോറേജ് നോക്കിയിട്ട് '
      'വീണ്ടും ശ്രമിക്കുക.';
  String get undo => 'പഴയപടിയാക്കുക';
  String get retry => 'വീണ്ടും ശ്രമിക്കുക';
  String get invalidGoal =>
      'സേവ് ചെയ്ത ലക്ഷ്യം വായിക്കാനായില്ല. പകരം പുതിയത് വയ്ക്കുക. നിങ്ങളുടെ എൻട്രികൾക്ക് '
      'മാറ്റമില്ല.';
  String get cancel => 'റദ്ദാക്കുക';
  String get chooseLanguage => 'ഭാഷ തിരഞ്ഞെടുക്കുക';
  String get languageCoverage =>
      'ദിവസവും ഉപയോഗിക്കുന്ന സ്ക്രീനുകൾ മലയാളത്തിലുണ്ട്: “ഇന്ന്”, “ഇടപാടുകൾ”, “വിശകലനം”, ചെലവ് '
      'ചേർക്കുന്ന ഫോം, ലക്ഷ്യങ്ങൾ. “സമ്പാദ്യം”, ഫയലുകൾ വായിക്കുന്നത്, Sarvam, “സെറ്റിംഗ്സ്” '
      'എന്നിവ ഇപ്പോഴും ഇംഗ്ലീഷിലാണ്. ആക്സസ്, നിങ്ങളുടെ Sarvam കീ, ഡാറ്റ മായ്ക്കൽ '
      'എന്നിവയെക്കുറിച്ചുള്ള മെസേജുകളും ഇംഗ്ലീഷിലാണ്. മലയാളം വായിക്കുന്ന ആരും '
      'ഈ വാക്കുകൾ ഇതുവരെ പരിശോധിച്ചിട്ടില്ല.';
  String step(int number, int total) => 'സ്റ്റെപ്പ് $number / $total';
  String get welcomeFirst => 'നിങ്ങളുടെ ചെലവു കണക്ക്';
  String get welcomeSecond => 'നിങ്ങളുടെ കൈയിൽത്തന്നെ.';
  String get welcomeBody =>
      'പണം എവിടെ പോകുന്നു എന്ന് കാണുക, വ്യക്തമല്ലാത്തത് പരിശോധിക്കുക, എത്ര ലാഭിക്കാമെന്ന് പ്ലാൻ '
      'ചെയ്യുക.';
  String get sampleLedger => 'സാമ്പിൾ കണക്ക്';
  String get sampleDate => '22 നവം';
  String get sampleTotal => 'അന്നത്തെ ചെലവ്';
  String get sampleNote =>
      'ഇത് വെറുമൊരു ഉദാഹരണമാണ്, യഥാർത്ഥമല്ല. നിങ്ങളുടെ കണക്ക് തുടക്കത്തിൽ ശൂന്യമായിരിക്കും.';
  String get localTitle => 'നിങ്ങളുടെ കണക്ക് എൻക്രിപ്റ്റ് ചെയ്തതാണ്';
  String get localBody =>
      'ഇത് ഈ ഫോണിൽ എൻക്രിപ്റ്റ് ചെയ്താണ് സൂക്ഷിക്കുന്നത്. അക്കൗണ്ടോ ബാങ്ക് ലോഗിനോ ട്രാക്കിംഗോ '
      'ഇല്ല. ഞങ്ങളുടെ പക്കൽ ഇതിന്റെ കോപ്പിയില്ല, അതുകൊണ്ട് ഈ ഫോൺ നഷ്ടപ്പെട്ടാൽ ഞങ്ങൾക്ക് ഇത് '
      'വീണ്ടെടുക്കാനാവില്ല.';
  String get offlineTitle => 'ഇന്റർനെറ്റ് ഇല്ലാതെയും പ്രവർത്തിക്കും';
  String get offlineBody => 'ചെലവ് ചേർക്കാനും ആകെ തുക കണക്കാക്കാനും ഇന്റർനെറ്റ് ഒരിക്കലും വേണ്ട.';
  String get approvalTitle => 'അസിസ്റ്റന്റിന് അയയ്ക്കുന്ന ഓരോ മെസേജിനും നിങ്ങളുടെ അനുമതി വേണം';
  String get approvalBody =>
      'Sarvam അസിസ്റ്റന്റ് നിർബന്ധമല്ല, ഇപ്പോൾ ഓഫാണ്. ഓൺ ചെയ്താലും, ഓരോ മെസേജും സ്ക്രീൻഷോട്ടും '
      'റെക്കോർഡിംഗും നിങ്ങൾ കണ്ട് “Send once” ടാപ്പ് ചെയ്ത ശേഷം മാത്രമേ അയയ്ക്കൂ.';
  String get getStarted => 'തുടങ്ങാം';
  String get captureTitle => 'ചെലവുകൾ എങ്ങനെ ചേർക്കും?';
  String get captureBody =>
      'ഇവിടെ എന്ത് തിരഞ്ഞെടുത്താലും, ചെലവ് എപ്പോൾ വേണമെങ്കിലും സ്വയം ടൈപ്പ് ചെയ്ത് ചേർക്കാം.';
  String get manualTitle => 'സ്വയം ചേർക്കൽ';
  String get manualBody => 'തുകയും കടയുടെ പേരും ടൈപ്പ് ചെയ്യുക. ഒരു അനുമതിയും വേണ്ട.';
  String get manualApps =>
      '“പണമടച്ച രീതി” എന്നതിൽ ഈ ഫോണിലുള്ള UPI ആപ്പുകൾ കാണാം. UPI ലിങ്കുകൾ തുറക്കുന്ന ബാങ്ക് '
      'ആപ്പുകളും അതിലുണ്ടാകും.';
  String get useManual => 'സ്വയം ചേർക്കാം';
  String get manualOnly =>
      'ചെലവുകൾ നിങ്ങൾ തന്നെ ചേർക്കണം. മറ്റ് ആപ്പുകളുടെ അലേർട്ടുകൾ വായിക്കാൻ iPhone ഒരു ആപ്പിനെയും '
      'അനുവദിക്കില്ല, അതുകൊണ്ട് PaisaPilot ആപ്പിന് പേയ്‌മെന്റുകൾ തനിയെ ചേർക്കാനാവില്ല.';
  String get optional => 'നിർബന്ധമല്ല';
  String get changeLater => 'ഇത് എപ്പോൾ വേണമെങ്കിലും “സെറ്റിംഗ്സ്” തുറന്ന് മാറ്റാം.';
  String get continueWithAlerts => 'തുടരുക';
  String get continueManually => 'സ്വയം ചേർത്ത് തുടരുക';
  String get setGoal => 'സമ്പാദ്യ ലക്ഷ്യം വയ്ക്കുക';
  String get goalOffer => 'നിർബന്ധമല്ല. ഒരു ലക്ഷ്യം കൺമുന്നിൽ വയ്ക്കാം.';
  String get goalBody =>
      'നിർബന്ധമല്ല. PaisaPilot നിങ്ങളുടെ ലക്ഷ്യം “ഇന്ന്” പേജിൽ കാണിക്കും. ഇത് നിങ്ങളുടെ പണം എങ്ങോട്ടും അയയ്ക്കില്ല. മാറ്റിവച്ചെന്ന് നിങ്ങൾ പറയുന്ന തുക മാത്രമേ കണക്കാക്കൂ.';
  String get goalName => 'എന്തിനു വേണ്ടിയാണ് പണം കൂട്ടിവയ്ക്കുന്നത്?';
  String get goalNameError => 'ചെറിയൊരു പേര് ടൈപ്പ് ചെയ്യുക';
  String get goalAmount => 'ലക്ഷ്യം (രൂപയിൽ)';
  String get goalAmountError => '12000 പോലൊരു തുക ടൈപ്പ് ചെയ്യുക, ₹1 കോടി വരെ';
  String get saveGoal => 'ലക്ഷ്യം സേവ് ചെയ്യുക';
  String get skipGoal => 'ഇപ്പോൾ വേണ്ട';
  String get editGoal => 'നിങ്ങളുടെ സമ്പാദ്യ ലക്ഷ്യം';
  String get removeGoal => 'ലക്ഷ്യം നീക്കം ചെയ്യുക';
  String get goalSaved => 'ലക്ഷ്യം സേവ് ചെയ്തു.';
  String get goalRemoved => 'ലക്ഷ്യം നീക്കം ചെയ്തു.';
  String goalTarget(String amount) => 'ലക്ഷ്യം $amount. ഇതുവരെ ഒന്നും മാറ്റിവച്ചിട്ടില്ല.';
  String goalProgress(String saved, String target) => '$target ൽ $saved മാറ്റിവച്ചു';
  String goalReached(String saved, String target) => 'ലക്ഷ്യം എത്തി: $target ൽ $saved മാറ്റിവച്ചു';
  String get asideAmount => 'മാറ്റിവച്ച തുക (രൂപയിൽ)';
  String get addAside => 'ലക്ഷ്യത്തിലേക്ക് ചേർക്കുക';
  String asideAdded(String amount) => 'ലക്ഷ്യത്തിലേക്ക് $amount ചേർത്തു.';
  String takeBackAside(String amount, String date) => '$date ലെ $amount നീക്കം ചെയ്യുക';
  String get takeOutAside => 'കുറച്ച് പണം എടുത്തു';
  String asideTakenOut(String amount) => 'ലക്ഷ്യത്തിൽ നിന്ന് $amount കുറച്ചു.';
  String asideTooMuch(String amount) => 'ലക്ഷ്യത്തിൽ അത്ര പണമില്ല. ഇപ്പോൾ $amount ഉണ്ട്.';
  String asideTakenBack(String amount) => '$amount നീക്കം ചെയ്തു.';
  String get alertStalled =>
      'ഒരു അലേർട്ട് സേവ് ചെയ്യാനായില്ല. സ്റ്റോറേജ് നോക്കുക. വിട്ടുപോയ പേയ്‌മെന്റുകൾ സ്വയം '
      'ചേർക്കുക.';
  String get alertsUnsaved =>
      'ചില അലേർട്ടുകൾ ഇതുവരെ സേവ് ആയിട്ടില്ല. കുറച്ചു നേരം കൂടി ശ്രമിക്കുന്നു.';
  String get coverageTitle => 'ഇന്ന് രേഖപ്പെടുത്തിയത്';
  String get coverageNone => 'ഇന്ന് ഇതുവരെ പേയ്‌മെന്റൊന്നും രേഖപ്പെടുത്തിയിട്ടില്ല.';
  String get coverageHeld => '“പരിശോധന” എന്നതിലുള്ളത്';
  String get checkBalance => 'ബാങ്ക് ബാലൻസ് പരിശോധിക്കുക';
  String get balanceLeavesOut => 'ക്യാഷ്, കാർഡ് പേയ്‌മെന്റുകൾ ഇതിലില്ല. ഒന്നും തനിയെ ചേർക്കില്ല.';
  String get balanceDetail =>
      'ബാങ്ക് ഇപ്പോൾ കാണിക്കുന്ന ബാലൻസ് ടൈപ്പ് ചെയ്യുക. PaisaPilot അത് കഴിഞ്ഞ ബാലൻസുമായി '
      'ഒത്തുനോക്കും. അത് ഈ ഫോണിൽത്തന്നെ ഇരിക്കും.';
  String get balanceNow => 'ഇപ്പോഴത്തെ ബാലൻസ്';
  String get balanceUnclear => '12,450 പോലൊരു തുക ടൈപ്പ് ചെയ്യുക';
  String get balanceSay => 'പറയുക';
  String get balanceSave => 'ബാലൻസ് സേവ് ചെയ്യുക';
  String get balancesForget => 'സേവ് ചെയ്ത ബാലൻസ് നീക്കം ചെയ്യുക';
  String get balancesForgotten => 'സേവ് ചെയ്ത ബാലൻസ് വിവരങ്ങൾ നീക്കം ചെയ്തു.';
  String coverageTally(int count, String total) =>
      '$count ${count == 1 ? 'പേയ്‌മെന്റ്' : 'പേയ്‌മെന്റുകൾ'} · $total';
  String balanceFirst(String balance) =>
      'ബാലൻസ് കുറിച്ചുവച്ചു: $balance. എന്താണ് വിട്ടുപോയതെന്ന് അറിയാൻ പിന്നീട് വീണ്ടും '
      'പരിശോധിക്കുക.';
  String balanceGap(String amount, String since) => '$since മുതൽ $amount എന്തിനു പോയെന്ന് അറിയില്ല';
  String balanceMore(String amount, String since) =>
      '$since മുതൽ രേഖപ്പെടുത്തിയതിനേക്കാൾ $amount കൂടുതൽ വന്നു';
  String balanceFits(String since) => '$since മുതലുള്ള എല്ലാം ഒത്തുവരുന്നു';
  String sourceName(EntrySource source) => switch (source) {
    EntrySource.alert => 'പേയ്‌മെന്റ് അലേർട്ടുകൾ',
    EntrySource.screenshot => 'സ്ക്രീൻഷോട്ടുകൾ',
    EntrySource.voice => 'പറഞ്ഞു ചേർത്തവ',
    EntrySource.manual => 'നിങ്ങൾ ചേർത്തവ',
    EntrySource.statement => 'സ്റ്റേറ്റ്‌മെന്റുകൾ',
    EntrySource.message => 'മെസേജുകൾ',
    EntrySource.import => 'ഇംപോർട്ട് ചെയ്തവ',
  };
  String get alertsNotRunning =>
      'പേയ്‌മെന്റ് അലേർട്ടുകൾ ഓഫാണ്. വിട്ടുപോയ പേയ്‌മെന്റുകൾ സ്വയം ചേർക്കുക.';
  String lastAlert(String when) => 'അവസാനം രേഖപ്പെടുത്തിയ പേയ്‌മെന്റ് അലേർട്ട്: $when.';
  String unreadAlerts(int count) => count == 1
      ? '1 പേയ്‌മെന്റ് അലേർട്ട് വായിക്കാനായില്ല. അത് സ്വയം ചേർക്കുക.'
      : '$count പേയ്‌മെന്റ് അലേർട്ടുകൾ വായിക്കാനായില്ല. അവ സ്വയം ചേർക്കുക.';
  String droppedAlerts(int count) =>
      '${count == 1 ? '1 അലേർട്ട്' : '$count അലേർട്ടുകൾ'} വിട്ടുപോയി. ഏതെങ്കിലും പേയ്‌മെന്റ് '
      'വിട്ടുപോയോ എന്ന് നോക്കുക.';
  String get today => 'ഇന്ന്';
  String get transactions => 'ഇടപാടുകൾ';
  String get save => 'സമ്പാദ്യം';
  String get settings => 'സെറ്റിംഗ്സ്';
  String get recordedSpend => 'രേഖപ്പെടുത്തിയ ചെലവ്';
  String get week => 'ആഴ്ച';
  String get month => 'മാസം';
  String get addExpense => 'ചെലവ് ചേർക്കുക';
  String get addScreenshot => 'സ്ക്രീൻഷോട്ടിൽ നിന്ന് ചേർക്കുക';
  String get addFile => 'PDF, CSV അല്ലെങ്കിൽ Excel ഫയലിൽ നിന്ന് ചേർക്കുക';
  String get addMessage => 'മെസേജിൽ നിന്ന് ചേർക്കുക';
  String get addVoice => 'പറഞ്ഞു ചേർക്കുക';
  String get emptyTitle => 'ഇതുവരെ ചെലവൊന്നും രേഖപ്പെടുത്തിയിട്ടില്ല';
  String get emptyBody =>
      'ആദ്യത്തെ ചെലവ് ചേർക്കുക, അത് ₹20 ചായ ആയാലും മതി. നിങ്ങളുടെ ആഴ്ച ഇവിടെ തുടങ്ങും.';
  String get recent => 'സമീപകാല ഇടപാടുകൾ';
  String get viewAll => 'എല്ലാം കാണുക';
  String get insights => 'വിശകലനം';
  String get insightsEmptyTitle => 'പണം എവിടെ പോകുന്നു എന്ന് കാണുക';
  String get insightsEmptyBody =>
      'ഒരു ചെലവോ ബാങ്ക് സ്റ്റേറ്റ്‌മെന്റോ ചേർക്കുക. അപ്പോൾ പേയ്‌മെന്റ് ആപ്പ്, കാറ്റഗറി, കാലം '
      'എന്നിവ അനുസരിച്ച് നിങ്ങളുടെ ചെലവ് ഈ പേജിൽ കാണാം.';
  String get nothingInPeriod => 'ഈ കാലത്ത് ചെലവൊന്നും രേഖപ്പെടുത്തിയിട്ടില്ല.';
  String get askMoney => 'നിങ്ങളുടെ ചെലവിനോട് ചോദിക്കൂ';
  String get askMoneyDetail =>
      'എവിടെ തുടങ്ങണം, എന്ത് കൂടി, എന്ത് വീണ്ടും വീണ്ടും വരുന്നു. ഈ പേജ് ഇംഗ്ലീഷിലാണ്.';
  String get earlierPeriod => 'മുമ്പത്തേത്';
  String get laterPeriod => 'അടുത്തത്';
  String get byApp => 'പേയ്‌മെന്റ് ആപ്പ് അനുസരിച്ച്';
  String get byCategory => 'കാറ്റഗറി അനുസരിച്ച്';
  String get topPlaces => 'കൂടുതൽ ചെലവായ ഇടങ്ങൾ';
  String get notKnown => 'അറിയില്ല';
  String get nameTheApp =>
      'ഏത് ആപ്പാണ് ഉപയോഗിച്ചതെന്ന് സ്റ്റേറ്റ്‌മെന്റിൽ സാധാരണ ഉണ്ടാകില്ല. അത് ചേർക്കാൻ “അറിയില്ല” '
      'ടാപ്പ് ചെയ്ത്, ഒരു പേയ്‌മെന്റ് തുറന്ന്, “എഡിറ്റ് ചെയ്യുക” ടാപ്പ് ചെയ്യുക. ഒരേ ഫയലിൽ '
      'നിന്നുള്ള എല്ലാ പേയ്‌മെന്റുകൾക്കും “പണമടച്ച രീതി” ഒറ്റയടിക്ക് തിരഞ്ഞെടുക്കാം.';
  String get workedOutHere => 'PaisaPilot രേഖപ്പെടുത്തിയവ വച്ച് ഈ ഫോണിൽത്തന്നെ കണക്കാക്കിയത്.';
  String soFar(String period) => '$period, ഇതുവരെ';
  String payments(int count) => count == 1 ? '1 പേയ്‌മെന്റ്' : '$count പേയ്‌മെന്റുകൾ';
  String comparedWith(String amount, int way, String before, {required bool sameDays}) {
    final when = sameDays ? '$before കാലത്തെ ഇതേ ദിവസങ്ങളിലെ' : '$before കാലത്തെ';
    return way == 0
        ? '$when അതേ ചെലവ്'
        : '$when ചെലവിനേക്കാൾ $amount ${way > 0 ? 'കൂടുതൽ' : 'കുറവ്'}';
  }

  String get howTotal => 'ഈ ആകെത്തുക എങ്ങനെ കണക്കാക്കി';
  String get notInTotal => 'ഈ ആകെത്തുകയിൽ കൂട്ടാത്തവ';
  String smallRepeats(String shop, int count, String limit, String amount) =>
      '$shop: $limit അല്ലെങ്കിൽ അതിൽ കുറഞ്ഞ $count പേയ്‌മെന്റുകൾ, ആകെ $amount.';
  String grewMost(String category, String amount) =>
      'ഏറ്റവും കൂടിയ ചെലവ് $category: $amount കൂടുതൽ.';
  String waitingNotCounted(int count) => count == 1
      ? '1 എൻട്രി “പരിശോധന” എന്നതിലുണ്ട്. അത് കണക്കിൽ കൂട്ടിയിട്ടില്ല.'
      : '$count എൻട്രികൾ “പരിശോധന” എന്നതിലുണ്ട്. അവ കണക്കിൽ കൂട്ടിയിട്ടില്ല.';
  List<String> get categories => const [
    'ഭക്ഷണം',
    'യാത്ര',
    'പലചരക്ക്',
    'ഷോപ്പിംഗ്',
    'ബില്ലുകൾ',
    'ആരോഗ്യം',
    'വിദ്യാഭ്യാസം',
    'വിനോദം',
    'മറ്റുള്ളവ',
    'കാറ്റഗറി ഇല്ല',
  ];
  String get otherUpi => 'മറ്റ് UPI';
  String get card => 'കാർഡ്';
  String get cash => 'ക്യാഷ്';
  String get bankTransfer => 'ബാങ്ക് ട്രാൻസ്ഫർ';
  String get otherWay => 'മറ്റൊരു രീതി';
  String get unknownWay => 'അറിയില്ല';
  String get paidViaLabel => 'പണമടച്ച രീതി';
  String get anotherApp => 'മറ്റൊരു ആപ്പ്';
  String get newExpense => 'പുതിയ ചെലവ്';
  String get amountInRupees => 'തുക (രൂപയിൽ)';
  String get amountError => '250 അല്ലെങ്കിൽ 99.50 പോലൊരു തുക ടൈപ്പ് ചെയ്യുക';
  String get whereSpent => 'എവിടെയാണ് ചെലവാക്കിയത്?';
  String get whereError => 'കടയുടെ പേരോ ഒരു കുറിപ്പോ ടൈപ്പ് ചെയ്യുക';
  String get category => 'കാറ്റഗറി';
  String get saveExpense => 'ചെലവ് സേവ് ചെയ്യുക';
  String added(String amount) => '$amount ചേർത്തു.';
  String optionalLabel(String label) => '$label (നിർബന്ധമല്ല)';
  String get editTitle => 'ഇടപാട് എഡിറ്റ് ചെയ്യുക';
  String get name => 'പേര്';
  String get nameError => 'പേര് ടൈപ്പ് ചെയ്യുക';
  String alsoForOthers(int count) =>
      'ഇതിനൊപ്പം ചേർത്ത '
      '${count == 1 ? 'മറ്റൊരു പേയ്‌മെന്റിനും' : 'മറ്റ് $count പേയ്‌മെന്റുകൾക്കും'} ഇതുതന്നെ '
      'ഉപയോഗിക്കുക';
  String get alsoForOthersNote => 'എങ്ങനെ പണമടച്ചു എന്ന വിവരമില്ലാത്തവയ്ക്ക് മാത്രം.';
  String get fixedByAlert =>
      'തുകയും തീയതിയും പേയ്‌മെന്റ് അലേർട്ടിൽ നിന്നുള്ളവയാണ്, അതുകൊണ്ട് അവ മാറില്ല.';
  String get fixedByRecords =>
      'തുകയും തീയതിയും ഒന്നിലധികം റെക്കോർഡുകളിൽ നിന്നുള്ളവയാണ്, അതുകൊണ്ട് അവ മാറില്ല.';
  String get saveChanges => 'മാറ്റങ്ങൾ സേവ് ചെയ്യുക';
  String get review => 'പരിശോധന';
  String get nothingToCheck => 'പരിശോധിക്കാൻ ഒന്നുമില്ല';
  String get allIncluded =>
      'ഞങ്ങൾക്ക് വായിക്കാനായ എല്ലാ പേയ്‌മെന്റുകളും നിങ്ങളുടെ ആകെ ചെലവിലുണ്ട്.';
  String get onlyYou =>
      'ഇവ നിങ്ങൾക്ക് മാത്രമേ തീരുമാനിക്കാനാകൂ. ഏത് വേണമെങ്കിലും പിന്നീട് നോക്കാം.';
  String get searchHint => 'കടയോ തുകയോ തിരയുക';
  String get all => 'എല്ലാം';
  String get expenses => 'ചെലവുകൾ';
  String get refunds => 'റീഫണ്ടുകൾ';
  String get noMatches => 'ചേരുന്ന ഇടപാടുകൾ ഇല്ല';
  String get clearSearch => 'തിരയലും ഫിൽട്ടറുകളും മായ്ക്കുക';
  String get whenPaid => 'തീയതി';
  String get chooseDates => 'തീയതികൾ തിരഞ്ഞെടുക്കുക';
  String get resetFilters => 'ഫിൽട്ടറുകൾ മായ്ക്കുക';
  String cameBack(String amount) =>
      '$amount മറ്റു പേയ്‌മെന്റുകൾക്ക് തിരികെ വന്നു, അതിനാൽ ഈ ഭാഗങ്ങൾ കൂട്ടിയാൽ ആകെ തുകയെക്കാൾ കൂടുതലാണ്.';
  String spent(String amount) => '$amount ചെലവ്';
  String get recorded => 'ചേർത്തു';
  String get samePayment => 'അതേ പേയ്‌മെന്റ്';
  String get duplicate => 'ഡ്യൂപ്ലിക്കേറ്റ്';
  String get pending => 'പെൻഡിംഗ്';
  String get failed => 'പരാജയം';
  String get needsCategory => 'കണക്കിൽ കൂട്ടി, കാറ്റഗറി വേണം';
  String get maybeDuplicate => 'ഡ്യൂപ്ലിക്കേറ്റ് ആകാം, കണക്കിൽ കൂട്ടിയിട്ടില്ല';
  String get maybeFailed => 'പേയ്‌മെന്റ് നടന്നില്ലായിരിക്കാം, കണക്കിൽ കൂട്ടിയിട്ടില്ല';
  String get refundAlone => 'പർച്ചേസ് ഇല്ലാത്ത റീഫണ്ട്, ചെലവിൽ നിന്ന് കുറച്ചിട്ടില്ല';
  String get entryRemoved => 'ഈ എൻട്രി നീക്കം ചെയ്തു.';
  @override
  String get notTransaction => 'ഇതൊരു ഇടപാടല്ല';
  @override
  String newIn(String version) => 'v$version ൽ പുതിയത്';
  @override
  String get newShops =>
      'ബാങ്ക് ഡെബിറ്റിൽ ഗാരേജ്, മരുന്നുകട, പലചരക്കുകട എന്നിങ്ങനെ ഒരു സ്ഥാപനത്തിന്റെ പേര് വ്യക്തമായി ഉണ്ടെങ്കിൽ, അത് ഇനി ചോദിക്കാതെ ചെലവിൽ ചേരും. ഒരു വ്യക്തിയുടെ പേരിലുള്ള ഡെബിറ്റ് ഇപ്പോഴും ചോദിക്കും. അതിനാൽ പഴയ ആകെത്തുക കൂടാം.';
  @override
  String get newRefunds =>
      'റീഫണ്ട് ഇപ്പോൾ അതിന്റെ പർച്ചേസുമായി ചേർത്തു കണക്കാക്കും. ഒരേ പേയ്‌മെന്റ് രണ്ടു തവണ അറിയിച്ചാൽ ഒരു തവണ മാത്രമേ എണ്ണൂ. ചെലവിനേക്കാൾ റീഫണ്ട് കൂടുതലുള്ള ദിവസത്തെ ആകെത്തുക മൈനസിൽ കാണിക്കും. അതിനാൽ പഴയ ആകെത്തുക കുറയാം.';
  @override
  String get newMissing =>
      'ബാങ്ക് സ്റ്റേറ്റ്‌മെന്റ് തുറന്ന ശേഷം, കഴിഞ്ഞ 7 അല്ലെങ്കിൽ 30 ദിവസത്തിൽ നിങ്ങളുടെ കണക്കിൽ ഇല്ലാത്ത പേയ്‌മെന്റുകൾ ഇപ്പോൾ തിരയാം. ഏതെല്ലാം ചേർക്കണമെന്ന് നിങ്ങൾ തന്നെ തിരഞ്ഞെടുക്കും. ചേർത്തവ ഒറ്റയടിക്ക് നീക്കാം.';
  @override
  String get newPlace =>
      'ആപ്പ് തനിയെ വായിച്ച പേയ്‌മെന്റ് എവിടെയാണ് ചെലവാക്കിയതെന്ന് ഇപ്പോൾ എഴുതാം. ഇത് നിർബന്ധമല്ല. അടുത്ത തവണ അതേ പേര് വീണ്ടും കാണിക്കും.';
  @override
  String get newFood =>
      'കൂടുതൽ ഭക്ഷണക്കടകൾക്ക് ഇപ്പോൾ തനിയെ കാറ്റഗറി കിട്ടും. ഒരു കടയ്ക്ക് എപ്പോഴും ഒരേ കാറ്റഗറി തിരഞ്ഞെടുത്തിട്ടുണ്ടെങ്കിൽ, അവിടത്തെ ബാങ്ക് ഡെബിറ്റുകൾ ഇനി ചോദിക്കാതെ ചേരും. അതിനാൽ പഴയ ആകെത്തുക കൂടാം.';
  @override
  String get newAdverts =>
      'വൗച്ചറുകളുടെയും സമ്മാനങ്ങളുടെയും പരസ്യങ്ങളെ PaisaPilot ഇനി പേയ്‌മെന്റായി തെറ്റിദ്ധരിക്കില്ല.';
  @override
  String get newDiscard =>
      'പരിശോധനയിലുള്ള ഒരു അലർട്ട് യഥാർഥത്തിൽ പേയ്‌മെന്റ് അല്ലെങ്കിൽ, അതു തുറന്ന് “$notTransaction” അമർത്തുക. ഇത് പഴയപടിയാക്കാനും കഴിയും.';
  @override
  String get newOpening =>
      'ആപ്പ് തുറക്കുമ്പോൾ ഇനി ഏകദേശം ഒരു സെക്കൻഡ് സ്ക്രീൻ നിറയെ അതിന്റെ ലോഗോ കാണാം. ഫോണിൽ ആനിമേഷനുകൾ ഓഫാണെങ്കിൽ ആപ്പ് നേരിട്ട് തുറക്കും.';
  @override
  String get gotIt => 'മനസ്സിലായി';
  String get inEnglish => 'ഈ പേജ് ഇംഗ്ലീഷിലാണ്.';
  String get newPrivacy =>
      'സെറ്റിംഗ്സിൽ ഇപ്പോൾ സ്വകാര്യതാ നയമുണ്ട്. ആപ്പ് എന്തു വായിക്കുന്നു, എന്തു സൂക്ഷിക്കുന്നു, എന്ത് അയയ്ക്കുന്നു എന്ന് അതിലുണ്ട്. ഇന്റർനെറ്റ് ഇല്ലാതെയും വായിക്കാം.';
  String get refundTitle => 'ഈ റീഫണ്ടിന്റെ പർച്ചേസ് കണ്ടെത്താനായില്ല';
  String get refundDetail =>
      'മുമ്പത്തെ ഏത് പർച്ചേസിന്റെ റീഫണ്ടാണിതെന്ന് കണ്ടെത്താനായില്ല. പർച്ചേസും റഫറൻസ് നമ്പറും '
      'പരിശോധിക്കുക. നിങ്ങളുടെ ആകെ ചെലവ് മാറിയിട്ടില്ല.';
  String get whichOrder => 'ഇത് ഏത് ഓർഡറിന്റെ റീഫണ്ടാണ്?';
  String get leaveOut => 'ചെലവിൽ നിന്ന് കുറയ്ക്കേണ്ട';
  String takenOff(String category) => '“$category” ചെലവിൽ നിന്ന് കുറച്ചു.';
  String get isDuplicate => 'കണക്കിൽ കൂട്ടിക്കഴിഞ്ഞ ഒരു പേയ്‌മെന്റിന്റെ രണ്ടാമത്തെ റെക്കോർഡാണിത്.';
  String get isMerged =>
      'അതേ പേയ്‌മെന്റിന്റെ മറ്റൊരു റെക്കോർഡാണിത്. ഒരു തവണ മാത്രമേ കണക്കിൽ കൂട്ടിയിട്ടുള്ളൂ.';
  String get isPending => 'പേയ്‌മെന്റ് നടന്നാൽ മാത്രമേ കണക്കിൽ കൂട്ടൂ.';
  String get isFailed => 'പേയ്‌മെന്റ് പരാജയപ്പെട്ടതുകൊണ്ട് കണക്കിൽ കൂട്ടിയിട്ടില്ല.';
  String get importedByYou => 'നിങ്ങൾ ഇംപോർട്ട് ചെയ്തത്';
  String get oneOff => 'ഒറ്റത്തവണ പർച്ചേസ്';
  String get oneOffCostly =>
      'ഇവിടത്തെ സാധാരണ വിലയുടെ മൂന്നിരട്ടിയിലധികം ആയതുകൊണ്ട് സമ്പാദ്യ നിർദ്ദേശങ്ങളിൽ നിന്ന് തനിയെ '
      'ഒഴിവാക്കി.';
  String get oneOffDurable =>
      'ഇത് ഏറെക്കാലം ഉപയോഗിക്കുന്ന സാധനമാണെന്ന് തോന്നുന്നു, അതുകൊണ്ട് സമ്പാദ്യ നിർദ്ദേശങ്ങളിൽ '
      'നിന്ന് തനിയെ ഒഴിവാക്കി.';
  String get oneOffChosen =>
      'ഈ പർച്ചേസ് സമ്പാദ്യ നിർദ്ദേശങ്ങളിൽ നിന്ന് ഒഴിവാക്കാൻ നിങ്ങൾ തിരഞ്ഞെടുത്തു.';
  String get oneOffNot => 'ഈ പർച്ചേസ് സമ്പാദ്യ നിർദ്ദേശങ്ങളിൽ ഉൾപ്പെടുത്തിയേക്കാം.';
  String get stillSpending => 'ഇത് ചെലവായിത്തന്നെ കണക്കാക്കും.';
  String get oneOffOut => 'സമ്പാദ്യ നിർദ്ദേശങ്ങളിൽ നിന്ന് ഒഴിവാക്കി.';
  String get oneOffIn => 'സമ്പാദ്യ നിർദ്ദേശങ്ങളിൽ ഉൾപ്പെടുത്തിയേക്കാം.';
  String get oneOrTwoExpenses => 'ഒരു ചെലവോ രണ്ടോ?';
  String get oneOrTwoRefunds => 'ഒരു റീഫണ്ടോ രണ്ടോ?';
  String anotherRecord(String amount, String merchant, String day, String? time) =>
      'മറ്റൊരു റെക്കോർഡിൽ ഇങ്ങനെയുണ്ട്: $merchant, $amount, $day${time == null ? '' : ', $time'}. '
      'നിങ്ങൾ തീരുമാനിക്കുന്നതുവരെ ഈ റെക്കോർഡ് കണക്കിൽ കൂട്ടില്ല.';
  String get markDuplicate => 'ഡ്യൂപ്ലിക്കേറ്റ് ആയി അടയാളപ്പെടുത്തുക';
  String get leaveRecordOut => 'ഈ റെക്കോർഡ് കൂട്ടേണ്ട.';
  String get keepBothExpenses => 'രണ്ട് ചെലവും നിലനിർത്തുക';
  String get keepBothRefunds => 'രണ്ട് റീഫണ്ടും നിലനിർത്തുക';
  String get refundNeedsPurchase => 'ഈ റീഫണ്ടിന്റെ പർച്ചേസ് ഇതുവരെ കണ്ടെത്തിയിട്ടില്ല.';
  String get keepSeparate => 'ഇത് വേറെ ഇടപാടായി നിലനിർത്തുക.';
  String weekTotal(String amount) => 'ആഴ്ചയിലെ ആകെ ചെലവ് $amount';
  String savedWeekTotal(String amount) => 'സേവ് ചെയ്തു. ആഴ്ചയിലെ ആകെ ചെലവ് $amount.';
  String get whatFor => 'ഇത് എന്തിനായിരുന്നു?';
  String get alreadyCounted =>
      'ഇത് “കാറ്റഗറി ഇല്ല” എന്ന പേരിൽ നിങ്ങളുടെ ആകെ ചെലവിൽ ഇപ്പോൾത്തന്നെയുണ്ട്. ചേരുന്നത് '
      'തിരഞ്ഞെടുക്കുക.';
  String get pickedByName => 'പേര് നോക്കി ഈ ഫോണിൽത്തന്നെ തിരഞ്ഞെടുത്തതാണ്. തെറ്റാണെങ്കിൽ മാറ്റുക.';
  String get pickedByRule => 'ഓർത്തുവയ്ക്കാൻ നിങ്ങൾ പറഞ്ഞതുകൊണ്ട് തിരഞ്ഞെടുത്തതാണ്.';
  String get chosenByYou => 'നിങ്ങൾ തിരഞ്ഞെടുത്തത്.';
  String always(String merchant) => '$merchant പേയ്‌മെന്റുകൾക്ക് എപ്പോഴും ഈ കാറ്റഗറി ഉപയോഗിക്കുക';
  String get alwaysNote =>
      'ഇവരുടെ പഴയതും പുതിയതുമായ മറ്റ് പേയ്‌മെന്റുകൾക്കും ഇതേ കാറ്റഗറി വരും, നിങ്ങൾ തന്നെ കാറ്റഗറി '
      'തിരഞ്ഞെടുത്തവയ്ക്ക് ഒഴികെ. ഇത് ഈ ഫോണിൽ മാത്രമേ ഓർത്തുവയ്ക്കൂ.';
  String get saveCategory => 'കാറ്റഗറി സേവ് ചെയ്യുക';
  String savedIn(String category) => 'സേവ് ചെയ്തു: $category.';
  String filesWaiting(int count) =>
      count == 1 ? '1 ഫയൽ കാത്തിരിക്കുന്നു' : '$count ഫയലുകൾ കാത്തിരിക്കുന്നു';
  String get filesWaitingNote =>
      'നിങ്ങൾ അനുമതി തരുന്നതുവരെ ഒന്നും അയയ്ക്കില്ല. ഇവ വായിപ്പിക്കാം, അല്ലെങ്കിൽ സ്വയം ടൈപ്പ് '
      'ചെയ്യാം.';
  String checkEntries(int count) => '$count ${count == 1 ? 'എൻട്രി' : 'എൻട്രികൾ'} പരിശോധിക്കുക';
  String afterRefund(String amount) => '$amount റീഫണ്ട് കുറച്ച ശേഷം';

  String whatWas(String amount) => '$amount എന്തിനായിരുന്നു?';
  String get askPrivate => 'ഒരു പേയ്‌മെന്റിന് നിങ്ങളുടെ മറുപടി വേണം';
  String get askType => 'എഴുതുക';
  String askAlways(String category) => 'എപ്പോഴും $category';
  String get askUnsure =>
      'ഇതിനോട് ഒരു വിഭാഗവും ചേർന്നില്ല. ഒന്ന് തിരഞ്ഞെടുക്കുക, അല്ലെങ്കിൽ എല്ലാം കാണാൻ ടാപ്പ് ചെയ്യുക.';
  String get askNotSaved => 'ഇതുവരെ സേവ് ആയില്ല. പൂർത്തിയാക്കാൻ ടാപ്പ് ചെയ്യുക.';
  String get askWaiting => 'ഒരു പേയ്‌മെന്റ് അലേർട്ട് കാത്തിരിക്കുന്നു';
  String get askWaitingBody => 'അത് സേവ് ചെയ്യാൻ PaisaPilot തുറക്കുക.';
  String get amountHidden => 'തുക മറച്ചിരിക്കുന്നു';
  String asideThisWeek(String amount) => 'ഈ ആഴ്ച $amount മാറ്റിവെച്ചു';
  String get widgetNoGoal => 'PaisaPilot-ൽ ലക്ഷ്യം വെക്കുക';
}
