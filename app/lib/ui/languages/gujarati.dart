// ignore_for_file: annotate_overrides
import '../../domain/calendar.dart';
import '../../domain/entry.dart';
import '../../domain/setup.dart';
import 'safety_in_english.dart';

/// No Gujarati reader has checked this yet. Names of months and days are from CLDR.
class Gujarati extends SafetyInEnglish {
  const Gujarati();

  AppLanguage get language => AppLanguage.gujarati;
  DateNames get dates => const DateNames(
    months: [
      'જાન્યુઆરી',
      'ફેબ્રુઆરી',
      'માર્ચ',
      'એપ્રિલ',
      'મે',
      'જૂન',
      'જુલાઈ',
      'ઑગસ્ટ',
      'સપ્ટેમ્બર',
      'ઑક્ટોબર',
      'નવેમ્બર',
      'ડિસેમ્બર',
    ],
    short: [
      'જાન્યુ',
      'ફેબ્રુ',
      'માર્ચ',
      'એપ્રિલ',
      'મે',
      'જૂન',
      'જુલાઈ',
      'ઑગસ્ટ',
      'સપ્ટે',
      'ઑક્ટો',
      'નવે',
      'ડિસે',
    ],
    weekdays: ['સોમ', 'મંગળ', 'બુધ', 'ગુરુ', 'શુક્ર', 'શનિ', 'રવિ'],
  );

  String get conflictSummary => 'વિગતો અલગ પડે છે, ખર્ચમાં ગણ્યું નથી';
  String get shakySummary => 'બરાબર વંચાયું નથી, હજી ગણ્યું નથી';
  String get shakyTitle => 'શું આ બરાબર છે?';
  String get shakyHelp => 'આનો અમુક ભાગ સ્પષ્ટ નહોતો, એટલે આ ગણ્યું નથી. રકમ અને દિવસ ચકાસો.';
  String get shakyRight => 'હા, ગણો';
  String get shakyFix => 'બદલો';
  String get shakyRemove => 'કાઢી નાખો';
  String get unclearType => 'પ્રકાર પસંદ કરો, ખર્ચમાં ગણ્યું નથી';
  String get transaction => 'વ્યવહાર';
  String get partyUnknown => 'નામ મળ્યું નથી';
  String get chooseType => 'શું થયું હતું?';
  String get changeType => 'વ્યવહારનો પ્રકાર બદલો';
  String get typeHelp => 'તમારી પેમેન્ટ ઍપમાં ચકાસો. ફક્ત ખરીદી જ ખર્ચમાં ગણાય છે.';
  String get conflictHelp =>
      'વિગતો એકબીજાથી અલગ પડે છે. પેમેન્ટ ઍપમાં રકમ અને રેફરન્સ ચકાસો. જેની ખાતરી હોય તે જ પસંદ '
      'કરો.';
  String get receivedMoney => 'પૈસા મળ્યા';
  String get transferMoney => 'પૈસા મોકલ્યા કે પાછા આપ્યા';
  String get purchase => 'ખરીદી';
  String get outgoing => 'પૈસા આપ્યા';
  String get refundType => 'રિફંડ';
  String get notSpent => 'ખર્ચમાં ગણ્યું નથી';
  String get gotMoney => 'મને પૈસા મળ્યા';
  String get sentMoney => 'મેં પૈસા મોકલ્યા કે પાછા આપ્યા (ખર્ચ નહીં)';
  String get bought => 'મેં ખરીદી કરી';
  String get wentThrough => 'શું આ પેમેન્ટ પૂરું થયું?';
  String get checkStatus => 'તમારી પેમેન્ટ ઍપમાં સ્ટેટસ ચકાસો.';
  String get succeeded => 'હા, પૂરું થયું';
  String get didFail => 'પેમેન્ટ નિષ્ફળ ગયું';
  String get later => 'પછી નક્કી કરો';
  String get typeSaved => 'સેવ થયું. તમારો કુલ ખર્ચ અપડેટ થઈ ગયો છે.';
  String get paymentRef => 'રેફરન્સ';
  String get fromAlert => 'પેમેન્ટ અલર્ટમાંથી';
  String get fromScreenshot => 'સ્ક્રીનશૉટમાંથી વાંચેલું';
  String get fromVoice => 'બોલીને જણાવેલું';
  String get fromStatement => 'સ્ટેટમેન્ટમાંથી વાંચેલું';
  String get fromMessage => 'મેસેજમાંથી વાંચેલું';
  String reportedBy(String name) => '$name એ જણાવ્યું';
  String get edit => 'વિગતો બદલો';
  String get recordedAs => 'નોંધાયેલું નામ:';
  String get back => 'પાછળ';
  String get saveFailed =>
      'આ ફોનમાં તે સેવ થઈ શક્યું નહીં, એટલે કંઈ બદલાયું નથી. સ્ટોરેજ ચકાસો અને ફરી પ્રયાસ કરો.';
  String get undo => 'પહેલાં જેવું કરો';
  String get retry => 'ફરી પ્રયાસ કરો';
  String get invalidGoal =>
      'સેવ કરેલું લક્ષ્ય વાંચી શકાયું નહીં. તેની જગ્યાએ નવું લક્ષ્ય રાખો. તમારી એન્ટ્રીઓ એમની એમ '
      'છે.';
  String get cancel => 'રદ કરો';
  String get chooseLanguage => 'ભાષા પસંદ કરો';
  String get languageCoverage =>
      'ગુજરાતીમાં રોજ વપરાતી સ્ક્રીન છે: આજે, વ્યવહારો, વિશ્લેષણ, ખર્ચનું ફોર્મ અને લક્ષ્યો. બચત, '
      'ફાઇલો વાંચવી, Sarvam અને સેટિંગ હજી અંગ્રેજીમાં છે. ઍક્સેસ, તમારી Sarvam કી અને ડેટા '
      'ભૂંસવા વિશેના મેસેજ પણ અંગ્રેજીમાં છે. ગુજરાતી વાંચનાર કોઈએ હજી આ શબ્દો ચકાસ્યા નથી.';
  String step(int number, int total) => '$total માંથી $number';
  String get welcomeFirst => 'તમારો હિસાબ';
  String get welcomeSecond => 'તમારી પાસે જ.';
  String get welcomeBody =>
      'પૈસા ક્યાં જાય છે તે જુઓ, જે સ્પષ્ટ ન હોય તે ચકાસો અને કેટલી બચત થઈ શકે તે નક્કી કરો.';
  String get sampleLedger => 'નમૂનાનો હિસાબ';
  String get sampleDate => '22 નવે';
  String get sampleTotal => 'તે દિવસનો ખર્ચ';
  String get sampleNote => 'આ કાલ્પનિક ઉદાહરણ છે. તમારો હિસાબ શરૂઆતમાં ખાલી હશે.';
  String get localTitle => 'તમારો હિસાબ એન્ક્રિપ્ટ કરેલો છે';
  String get localBody =>
      'તે અહીં એન્ક્રિપ્ટ થઈને રહે છે. કોઈ અકાઉન્ટ, બૅંક લૉગિન કે ટ્રૅકિંગ નથી. અમારી પાસે તેની '
      'કૉપી નથી, એટલે આ ફોન ખોવાઈ જાય તો અમે હિસાબ પાછો લાવી શકતા નથી.';
  String get offlineTitle => 'ઇન્ટરનેટ વગર ચાલે છે';
  String get offlineBody => 'ખર્ચ ઉમેરવા અને કુલ ખર્ચ ગણવા માટે ઇન્ટરનેટ ક્યારેય જોઈતું નથી.';
  String get approvalTitle => 'આસિસ્ટન્ટનો દરેક મેસેજ તમે મંજૂર કરો છો';
  String get approvalBody =>
      'Sarvam આસિસ્ટન્ટ મરજિયાત છે અને બંધ છે. તેને ચાલુ કરો તો પણ, દરેક મેસેજ, સ્ક્રીનશૉટ કે '
      'રેકોર્ડિંગ તમે જોઈને “Send once” પર ટૅપ કરો પછી જ મોકલાય છે.';
  String get getStarted => 'શરૂ કરો';
  String get captureTitle => 'ખર્ચ કેવી રીતે ઉમેરશો?';
  String get captureBody => 'અહીં કંઈ પણ પસંદ કરો, ખર્ચ જાતે લખીને હંમેશાં ઉમેરી શકાય છે.';
  String get manualTitle => 'જાતે એન્ટ્રી';
  String get manualBody => 'રકમ અને દુકાનનું નામ લખો. કોઈ પરવાનગીની જરૂર નથી.';
  String get manualApps =>
      '“પેમેન્ટની રીત” માં આ ફોન પર મળેલી UPI ઍપ દેખાય છે. UPI લિંક ખોલતી બૅંકની ઍપ પણ તેમાં હોય '
      'છે.';
  String get useManual => 'જાતે એન્ટ્રી કરો';
  String get manualOnly =>
      'ખર્ચ તમે જાતે ઉમેરો છો. iPhone માં કોઈ ઍપ બીજી ઍપના અલર્ટ વાંચી શકતી નથી, એટલે PaisaPilot '
      'તમારા માટે પેમેન્ટ ઉમેરી શકતી નથી.';
  String get optional => 'મરજિયાત';
  String get changeLater => 'આ તમે સેટિંગમાં ગમે ત્યારે બદલી શકો છો.';
  String get continueWithAlerts => 'આગળ વધો';
  String get continueManually => 'જાતે એન્ટ્રી કરીને આગળ વધો';
  String get setGoal => 'બચતનું લક્ષ્ય રાખો';
  String get goalOffer => 'મરજિયાત. એક લક્ષ્ય નજર સામે રાખો.';
  String get goalBody =>
      'મરજિયાત. PaisaPilot આ લક્ષ્ય “આજે” પર બતાવતી રહે છે. આ ઍપ તમારા પૈસા ક્યાંય મોકલતી નથી. તમે અલગ રાખ્યા હોવાનું જણાવો એટલી જ રકમ ગણાય છે.';
  String get goalName => 'તમે શેના માટે બચત કરો છો?';
  String get goalNameError => 'ટૂંકું નામ લખો';
  String get goalAmount => 'લક્ષ્ય, રૂપિયામાં';
  String get goalAmountError => '12000 જેવી રકમ લખો, ₹1 કરોડ સુધી';
  String get saveGoal => 'લક્ષ્ય સેવ કરો';
  String get skipGoal => 'હમણાં નહીં';
  String get editGoal => 'તમારું બચતનું લક્ષ્ય';
  String get removeGoal => 'લક્ષ્ય કાઢી નાખો';
  String get goalSaved => 'લક્ષ્ય સેવ થયું.';
  String get goalRemoved => 'લક્ષ્ય કાઢી નાખ્યું.';
  String goalTarget(String amount) => 'લક્ષ્ય $amount. હજી કંઈ અલગ રાખ્યું નથી.';
  String goalProgress(String saved, String target) => '$target માંથી $saved અલગ રાખ્યા';
  String goalReached(String saved, String target) =>
      'લક્ષ્ય પૂરું થયું: $target માંથી $saved અલગ રાખ્યા';
  String get asideAmount => 'અલગ રાખેલી રકમ, રૂપિયામાં';
  String get addAside => 'લક્ષ્યમાં ઉમેરો';
  String asideAdded(String amount) => 'લક્ષ્યમાં $amount ઉમેર્યા.';
  String takeBackAside(String amount, String date) => '$date ના $amount કાઢી નાખો';
  String get takeOutAside => 'થોડા પૈસા કાઢ્યા';
  String asideTakenOut(String amount) => 'ધ્યેયમાંથી $amount ઓછા કર્યા.';
  String asideTooMuch(String amount) => 'ધ્યેયમાં એટલા પૈસા નથી. હાલ $amount છે.';
  String asideTakenBack(String amount) => '$amount કાઢી નાખ્યા.';
  String get alertStalled =>
      'એક અલર્ટ સેવ થઈ શક્યું નહીં. સ્ટોરેજ ચકાસો અને રહી ગયેલાં પેમેન્ટ જાતે ઉમેરો.';
  String get alertsUnsaved => 'અમુક અલર્ટ હજી સેવ થયાં નથી. થોડી વાર ફરી પ્રયાસ ચાલુ છે.';
  String get coverageTitle => 'આજે નોંધાયેલું';
  String get coverageNone => 'આજે હજી કોઈ પેમેન્ટ નોંધાયું નથી.';
  String get coverageHeld => 'ચકાસણીમાં બાકી';
  String get checkBalance => 'બૅંક બૅલેન્સ સરખાવો';
  String get balanceLeavesOut => 'રોકડ અને કાર્ડનાં પેમેન્ટ આમાં નથી, અને આપમેળે કંઈ ઉમેરાતું નથી.';
  String get balanceDetail =>
      'તમારી બૅંક હમણાં જે બૅલેન્સ બતાવે છે તે લખો. PaisaPilot તેને છેલ્લા બૅલેન્સ સાથે સરખાવે '
      'છે. તે આ ડિવાઇસ પર જ રહે છે.';
  String get balanceNow => 'હમણાંનું બૅલેન્સ';
  String get balanceUnclear => '12,450 જેવી રકમ લખો';
  String get balanceSay => 'બોલીને કહો';
  String get balanceSave => 'બૅલેન્સ સેવ કરો';
  String get balancesForget => 'નોંધેલાં બૅલેન્સ ભૂંસો';
  String get balancesForgotten => 'નોંધેલાં બૅલેન્સ ભૂંસી નાખ્યાં.';
  String coverageTally(int count, String total) => '$count પેમેન્ટ · $total';
  String balanceFirst(String balance) =>
      'બૅલેન્સ નોંધ્યું: $balance. શું રહી ગયું તે જોવા માટે પછી ફરી સરખાવો.';
  String balanceGap(String amount, String since) => '$since થી $amount નો હિસાબ મળતો નથી';
  String balanceMore(String amount, String since) =>
      '$since થી, નોંધાયેલી રકમ કરતાં $amount વધુ આવ્યા';
  String balanceFits(String since) => '$since થી અત્યાર સુધીનો બધો હિસાબ મળે છે';
  String sourceName(EntrySource source) => switch (source) {
    EntrySource.alert => 'પેમેન્ટ અલર્ટ',
    EntrySource.screenshot => 'સ્ક્રીનશૉટ',
    EntrySource.voice => 'બોલીને',
    EntrySource.manual => 'તમે ઉમેરેલું',
    EntrySource.statement => 'સ્ટેટમેન્ટ',
    EntrySource.message => 'મેસેજ',
    EntrySource.import => 'ઇમ્પોર્ટ કરેલું',
  };
  String get alertsNotRunning => 'પેમેન્ટ અલર્ટ બંધ છે. રહી ગયેલાં પેમેન્ટ જાતે ઉમેરો.';
  String lastAlert(String when) => 'છેલ્લું પેમેન્ટ અલર્ટ નોંધાયું: $when.';
  String unreadAlerts(int count) => count == 1
      ? '1 પેમેન્ટ અલર્ટ વાંચી શકાયું નહીં. તે પેમેન્ટ જાતે ઉમેરો.'
      : '$count પેમેન્ટ અલર્ટ વાંચી શકાયાં નહીં. તે પેમેન્ટ જાતે ઉમેરો.';
  String droppedAlerts(int count) => count == 1
      ? '1 અલર્ટ છૂટી ગયું. કોઈ પેમેન્ટ રહી ગયું છે કે નહીં તે ચકાસો.'
      : '$count અલર્ટ છૂટી ગયાં. કોઈ પેમેન્ટ રહી ગયું છે કે નહીં તે ચકાસો.';
  String get today => 'આજે';
  String get transactions => 'વ્યવહારો';
  String get save => 'બચત';
  String get settings => 'સેટિંગ';
  String get recordedSpend => 'નોંધાયેલો ખર્ચ';
  String get week => 'અઠવાડિયું';
  String get month => 'મહિનો';
  String get addExpense => 'ખર્ચ ઉમેરો';
  String get addScreenshot => 'સ્ક્રીનશૉટમાંથી ઉમેરો';
  String get addFile => 'PDF, CSV કે Excel માંથી ઉમેરો';
  String get addMessage => 'મેસેજમાંથી ઉમેરો';
  String get addVoice => 'બોલીને ઉમેરો';
  String get emptyTitle => 'હજી કોઈ ખર્ચ નોંધાયો નથી';
  String get emptyBody =>
      'પહેલો ખર્ચ ઉમેરો, ભલે ₹20 ની ચા હોય. તમારું અઠવાડિયું અહીંથી શરૂ થાય છે.';
  String get recent => 'તાજેતરના વ્યવહારો';
  String get viewAll => 'બધા જુઓ';
  String get insights => 'વિશ્લેષણ';
  String get insightsEmptyTitle => 'પૈસા ક્યાં જાય છે તે જુઓ';
  String get insightsEmptyBody =>
      'કોઈ ખર્ચ કે બૅંક સ્ટેટમેન્ટ ઉમેરો. પછી આ પેજ પર પેમેન્ટ ઍપ, કેટેગરી અને સમય પ્રમાણે તમારો '
      'ખર્ચ દેખાશે.';
  String get nothingInPeriod => 'આ સમયમાં કોઈ ખર્ચ નોંધાયો નથી.';
  String get askMoney => 'તમારા ખર્ચને પૂછો';
  String get askMoneyDetail =>
      'ક્યાંથી શરૂ કરવું, શું વધ્યું અને શું વારંવાર થાય છે. આ પેજ અંગ્રેજીમાં છે.';
  String get earlierPeriod => 'પહેલાંનો સમય';
  String get laterPeriod => 'પછીનો સમય';
  String get byApp => 'પેમેન્ટ ઍપ પ્રમાણે';
  String get byCategory => 'કેટેગરી પ્રમાણે';
  String get topPlaces => 'સૌથી વધુ ખર્ચ ક્યાં થયો';
  String get notKnown => 'ખબર નથી';
  String get nameTheApp =>
      'કઈ ઍપ વાપરી તે સ્ટેટમેન્ટમાં ભાગ્યે જ લખેલું હોય છે. તે ઉમેરવા માટે “ખબર નથી” પર ટૅપ કરો, '
      'કોઈ પેમેન્ટ ખોલો અને “વિગતો બદલો” પર ટૅપ કરો. એક જ ફાઇલનાં બધાં પેમેન્ટ માટે “પેમેન્ટની '
      'રીત” એકસાથે પસંદ કરી શકાય છે.';
  String get workedOutHere => 'PaisaPilot માં નોંધાયેલી માહિતી પરથી, આ ડિવાઇસ પર જ કરેલો હિસાબ.';
  String soFar(String period) => '$period, અત્યાર સુધી';
  String payments(int count) => '$count પેમેન્ટ';
  String comparedWith(String amount, int way, String before, {required bool sameDays}) {
    if (way == 0) return sameDays ? '$before ના આ જ દિવસો જેટલો જ' : '$before જેટલો જ';
    final than = sameDays ? '$before ના આ જ દિવસો કરતાં' : '$before કરતાં';
    return '$than $amount ${way > 0 ? 'વધુ' : 'ઓછો'}';
  }

  String get howTotal => 'આ કુલ રકમ કેવી રીતે ગણાઈ';
  String get notInTotal => 'આ કુલ રકમમાં ન ગણેલા';
  String smallRepeats(String shop, int count, String limit, String amount) =>
      '$shop: $limit કે તેથી ઓછી રકમના $count પેમેન્ટ, કુલ $amount.';
  String grewMost(String category, String amount) => '$category: સૌથી વધુ વધારો, $amount.';
  String waitingNotCounted(int count) => count == 1
      ? '1 એન્ટ્રી ચકાસણીમાં બાકી છે અને ગણી નથી.'
      : '$count એન્ટ્રી ચકાસણીમાં બાકી છે અને ગણી નથી.';
  List<String> get categories => const [
    'ખાણી-પીણી',
    'મુસાફરી',
    'કરિયાણું',
    'શૉપિંગ',
    'બિલ',
    'આરોગ્ય',
    'શિક્ષણ',
    'મનોરંજન',
    'અન્ય',
    'કેટેગરી નથી',
  ];
  String get otherUpi => 'અન્ય UPI';
  String get card => 'કાર્ડ';
  String get cash => 'રોકડ';
  String get bankTransfer => 'બૅંક ટ્રાન્સફર';
  String get otherWay => 'અન્ય';
  String get unknownWay => 'ખબર નથી';
  String get paidViaLabel => 'પેમેન્ટની રીત';
  String get anotherApp => 'બીજી ઍપ';
  String get newExpense => 'નવો ખર્ચ';
  String get amountInRupees => 'રકમ, રૂપિયામાં';
  String get amountError => '250 કે 99.50 જેવી રકમ લખો';
  String get whereSpent => 'ક્યાં ખર્ચ કર્યો?';
  String get whereError => 'દુકાનનું નામ કે કોઈ નોંધ લખો';
  String get category => 'કેટેગરી';
  String get saveExpense => 'ખર્ચ સેવ કરો';
  String added(String amount) => '$amount ઉમેર્યા.';
  String optionalLabel(String label) => '$label (મરજિયાત)';
  String get editTitle => 'વ્યવહાર બદલો';
  String get name => 'નામ';
  String get nameError => 'નામ લખો';
  String alsoForOthers(int count) => count == 1
      ? 'આની સાથે ઉમેરેલા બીજા 1 પેમેન્ટ માટે પણ આ જ વાપરો'
      : 'આની સાથે ઉમેરેલાં બીજાં $count પેમેન્ટ માટે પણ આ જ વાપરો';
  String get alsoForOthersNote => 'ફક્ત એવાં પેમેન્ટ માટે જેમાં પેમેન્ટની રીત લખેલી નથી.';
  String get fixedByAlert => 'રકમ અને દિવસ પેમેન્ટ અલર્ટમાંથી આવ્યાં છે, એટલે તે બદલાતાં નથી.';
  String get fixedByRecords => 'રકમ અને દિવસ એકથી વધુ રેકોર્ડમાંથી આવ્યાં છે, એટલે તે બદલાતાં નથી.';
  String get saveChanges => 'ફેરફાર સેવ કરો';
  String get review => 'ચકાસણી';
  String get nothingToCheck => 'ચકાસવા જેવું કંઈ નથી';
  String get allIncluded => 'અમે વાંચી શક્યા તે દરેક પેમેન્ટ તમારા કુલ ખર્ચમાં છે.';
  String get onlyYou => 'આ ફક્ત તમે જ નક્કી કરી શકો છો. ઇચ્છો તે પછી માટે રાખો.';
  String get searchHint => 'દુકાન કે રકમ શોધો';
  String get all => 'બધા';
  String get expenses => 'ખર્ચ';
  String get refunds => 'રિફંડ';
  String get noMatches => 'આવો કોઈ વ્યવહાર મળ્યો નથી';
  String get clearSearch => 'શોધ અને ફિલ્ટર કાઢી નાખો';
  String get whenPaid => 'તારીખ';
  String get chooseDates => 'તારીખો પસંદ કરો';
  String get resetFilters => 'ફિલ્ટર કાઢી નાખો';
  String cameBack(String amount) =>
      '$amount બીજા પેમેન્ટના પાછા આવ્યા, તેથી આ ભાગોનો સરવાળો કુલ કરતાં વધારે છે.';
  String spent(String amount) => '$amount ખર્ચ';
  String get recorded => 'નોંધાયું';
  String get samePayment => 'એ જ પેમેન્ટ';
  String get duplicate => 'ડુપ્લિકેટ';
  String get pending => 'પેન્ડિંગ';
  String get failed => 'નિષ્ફળ';
  String get needsCategory => 'ખર્ચમાં ગણ્યું છે, કેટેગરી બાકી';
  String get maybeDuplicate => 'કદાચ ડુપ્લિકેટ, ગણ્યું નથી';
  String get maybeFailed => 'કદાચ પેમેન્ટ થયું નથી, ગણ્યું નથી';
  String get refundAlone => 'રિફંડની ખરીદી મળી નથી, ગણ્યું નથી';
  String get entryRemoved => 'આ એન્ટ્રી કાઢી નાખી છે.';
  @override
  String get notTransaction => 'આ કોઈ લેવડદેવડ નથી';
  @override
  String newIn(String version) => 'v$version માં નવું';
  @override
  String get newShops =>
      'બૅંક ડેબિટમાં ગૅરેજ, દવાની દુકાન કે કરિયાણાની દુકાન જેવા કોઈ ધંધાનું સ્પષ્ટ નામ હોય, તો તે હવે પૂછ્યા વગર ખર્ચમાં ઉમેરાય છે. કોઈ વ્યક્તિના નામનું ડેબિટ હજી પણ પૂછે છે. તેથી જૂના સરવાળા વધી શકે છે.';
  @override
  String get newRefunds =>
      'રિફંડ હવે તેની ખરીદી સાથે મેળવાય છે, અને એક જ પેમેન્ટની જાણ બે વાર થાય તો તે એક જ વાર ગણાય છે. જે દિવસે ખર્ચ કરતાં રિફંડ વધારે હોય, તે દિવસનો સરવાળો માઇનસમાં દેખાય છે. તેથી જૂના સરવાળા ઘટી શકે છે.';
  @override
  String get newMissing =>
      'બૅંક સ્ટેટમેન્ટ ખોલ્યા પછી હવે તમે છેલ્લા 7 કે 30 દિવસનાં એવાં પેમેન્ટ શોધી શકો છો, જે તમારા હિસાબમાં નથી. શું ઉમેરવું તે તમે પસંદ કરો છો, અને ઉમેરેલું એક જ વારમાં પાછું કાઢી શકો છો.';
  @override
  String get newPlace =>
      'જે પેમેન્ટ આપમેળે વંચાયું હોય, તે ક્યાં ખર્ચ કર્યું તે હવે તમે લખી શકો છો. આ જરૂરી નથી, અને આગલી વખતે એ જ નામ ફરી બતાવાય છે.';
  @override
  String get newFood =>
      'ખાવાની વધુ જગ્યાઓને હવે આપમેળે કેટેગરી મળે છે. કોઈ દુકાન માટે તમે હંમેશાં એક જ કેટેગરી પસંદ કરી હોય, તો તેના બૅંક ડેબિટ હવે પૂછ્યા વગર ઉમેરાય છે. તેથી જૂના સરવાળા વધી શકે છે.';
  @override
  String get newAdverts => 'PaisaPilot હવે વાઉચર અને ઇનામની જાહેરાતોને પેમેન્ટ સમજતું નથી.';
  @override
  String get newDiscard =>
      'ચકાસણીમાંનું કોઈ અલર્ટ ખરેખર પેમેન્ટ હતું જ નહીં, તો તેને ખોલીને “$notTransaction” દબાવો. તે પાછું પણ લઈ શકાય છે.';
  @override
  String get newOpening =>
      'ઍપ ખૂલે ત્યારે હવે આશરે એક સેકન્ડ આખી સ્ક્રીન પર તેનો લોગો દેખાય છે. ફોનમાં એનિમેશન બંધ હોય તો ઍપ તરત ખૂલે છે.';
  @override
  String get gotIt => 'સમજાયું';
  String get inEnglish => 'આ પાનું અંગ્રેજીમાં છે.';
  String get newPrivacy =>
      'સેટિંગમાં હવે પ્રાઇવસી પૉલિસી છે. ઍપ શું વાંચે છે, શું રાખે છે અને શું મોકલે છે, તે તેમાં લખ્યું છે. ઇન્ટરનેટ વગર પણ વાંચી શકાય છે.';
  String get refundTitle => 'આ રિફંડની ખરીદી મળી નથી';
  String get refundDetail =>
      'આ રિફંડ પહેલાંની કઈ ખરીદીનું છે તે ઓળખી શકાયું નથી. ખરીદી અને રેફરન્સ ચકાસો. તમારો કુલ '
      'ખર્ચ બદલાયો નથી.';
  String get whichOrder => 'આ કયા ઓર્ડરનું રિફંડ છે?';
  String get leaveOut => 'ગણશો નહીં';
  String takenOff(String category) => '$category ના ખર્ચમાંથી બાદ કર્યું.';
  String get isDuplicate => 'પહેલેથી ગણેલા પેમેન્ટનો આ બીજો રેકોર્ડ છે.';
  String get isMerged => 'આ એ જ પેમેન્ટનો બીજો રેકોર્ડ છે. તે એક જ વાર ગણ્યું છે.';
  String get isPending => 'પેમેન્ટ પૂરું ન થાય ત્યાં સુધી ગણાતું નથી.';
  String get isFailed => 'પેમેન્ટ નિષ્ફળ ગયું, એટલે ગણ્યું નથી.';
  String get importedByYou => 'તમે ઇમ્પોર્ટ કરેલું';
  String get oneOff => 'એક વખતની ખરીદી';
  String get oneOffCostly =>
      'આ ખરીદીની રકમ અહીંની સામાન્ય કિંમતના ત્રણ ગણાથી વધુ હતી, એટલે આ ખરીદીને બચતનાં સૂચનોમાંથી '
      'આપમેળે બાકાત રાખી છે.';
  String get oneOffDurable =>
      'આ લાંબો સમય ચાલે એવી વસ્તુની ખરીદી લાગે છે, એટલે તેને બચતનાં સૂચનોમાંથી આપમેળે બાકાત રાખી '
      'છે.';
  String get oneOffChosen => 'તમે આ ખરીદીને બચતનાં સૂચનોમાંથી બાકાત રાખી છે.';
  String get oneOffNot => 'આ ખરીદી બચતનાં સૂચનોમાં ગણી શકાય છે.';
  String get stillSpending => 'તે હજી પણ ખર્ચમાં ગણાય છે.';
  String get oneOffOut => 'બચતનાં સૂચનોમાંથી બાકાત રાખી.';
  String get oneOffIn => 'હવે બચતનાં સૂચનોમાં ગણી શકાય છે.';
  String get oneOrTwoExpenses => 'એક ખર્ચ કે બે?';
  String get oneOrTwoRefunds => 'એક રિફંડ કે બે?';
  String anotherRecord(String amount, String merchant, String day, String? time) =>
      'બીજા રેકોર્ડમાં $merchant પર $amount છે, $day${time == null ? '' : ', $time'}. તમે નક્કી ન '
      'કરો ત્યાં સુધી આ રેકોર્ડ ગણાતો નથી.';
  String get markDuplicate => 'ડુપ્લિકેટ છે';
  String get leaveRecordOut => 'આ રેકોર્ડ ગણશો નહીં.';
  String get keepBothExpenses => 'બંને ખર્ચ રાખો';
  String get keepBothRefunds => 'બંને રિફંડ રાખો';
  String get refundNeedsPurchase => 'આ રિફંડ સાથે મેળ ખાતી ખરીદી હજી જોઈએ છે.';
  String get keepSeparate => 'આને અલગ વ્યવહાર તરીકે રાખો.';
  String weekTotal(String amount) => 'અઠવાડિયાનો કુલ ખર્ચ $amount';
  String savedWeekTotal(String amount) => 'સેવ થયું. અઠવાડિયાનો કુલ ખર્ચ $amount.';
  String get whatFor => 'આ ખર્ચ શેના માટે હતો?';
  String get alreadyCounted =>
      'આ “કેટેગરી નથી” તરીકે તમારા કુલ ખર્ચમાં પહેલેથી છે. યોગ્ય કેટેગરી પસંદ કરો.';
  String get pickedByName => 'નામ પરથી આ ફોન પર જ પસંદ કરી. ખોટી હોય તો બદલો.';
  String get pickedByRule => 'તમે યાદ રાખવા કહ્યું હતું, એટલે પસંદ કરી.';
  String get chosenByYou => 'તમે પસંદ કરી.';
  String always(String merchant) => '$merchant માટે હંમેશાં આ જ કેટેગરી વાપરો';
  String get alwaysNote =>
      'તેમનાં જૂનાં અને નવાં, બીજાં પેમેન્ટમાં પણ આ જ કેટેગરી લાગે છે. તમે જાતે પસંદ કરેલી '
      'કેટેગરી બદલાતી નથી. આ ફક્ત આ ફોન પર યાદ રહે છે.';
  String get saveCategory => 'કેટેગરી સેવ કરો';
  String savedIn(String category) => '$category માં સેવ થયું.';
  String filesWaiting(int count) => count == 1 ? '1 ફાઇલ બાકી છે' : '$count ફાઇલો બાકી છે';
  String get filesWaitingNote =>
      'તમે મંજૂરી ન આપો ત્યાં સુધી કંઈ મોકલાતું નથી. તેમને વંચાવો, અથવા વિગતો જાતે લખો.';
  String checkEntries(int count) => '$count એન્ટ્રી ચકાસો';
  String afterRefund(String amount) => '$amount નું રિફંડ બાદ કરીને';

  String whatWas(String amount) => '$amount શેના માટે હતા?';
  String get askPrivate => 'એક પેમેન્ટ માટે તમારો જવાબ જોઈએ છે';
  String get askType => 'લખો';
  String askAlways(String category) => 'હંમેશા $category';
  String get askUnsure => 'આની સાથે કોઈ કેટેગરી મળી નહીં. એક પસંદ કરો, અથવા બધી જોવા ટૅપ કરો.';
  String get askNotSaved => 'હજી સેવ થયું નથી. પૂરું કરવા ટૅપ કરો.';
  String get askWaiting => 'એક પેમેન્ટ અલર્ટ રાહ જુએ છે';
  String get askWaitingBody => 'તેને સેવ કરવા PaisaPilot ખોલો.';
  String get amountHidden => 'રકમ છુપાવેલી છે';
  String asideThisWeek(String amount) => 'આ અઠવાડિયે $amount અલગ મૂક્યા';
  String get widgetNoGoal => 'PaisaPilotમાં લક્ષ્ય નક્કી કરો';
}
