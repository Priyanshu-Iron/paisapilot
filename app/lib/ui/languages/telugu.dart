// ignore_for_file: annotate_overrides
import '../../domain/calendar.dart';
import '../../domain/entry.dart';
import '../../domain/setup.dart';
import 'safety_in_english.dart';

/// No Telugu reader has checked this yet. Names of months and days are from CLDR.
class Telugu extends SafetyInEnglish {
  const Telugu();

  AppLanguage get language => AppLanguage.telugu;
  DateNames get dates => const DateNames(
    months: [
      'జనవరి',
      'ఫిబ్రవరి',
      'మార్చి',
      'ఏప్రిల్',
      'మే',
      'జూన్',
      'జులై',
      'ఆగస్టు',
      'సెప్టెంబర్',
      'అక్టోబర్',
      'నవంబర్',
      'డిసెంబర్',
    ],
    short: [
      'జన',
      'ఫిబ్ర',
      'మార్చి',
      'ఏప్రి',
      'మే',
      'జూన్',
      'జులై',
      'ఆగ',
      'సెప్టెం',
      'అక్టో',
      'నవం',
      'డిసెం',
    ],
    weekdays: ['సోమ', 'మంగళ', 'బుధ', 'గురు', 'శుక్ర', 'శని', 'ఆది'],
  );

  String get conflictSummary => 'వివరాలు సరిపోలడం లేదు, ఖర్చులో చేర్చలేదు';
  String get shakySummary => 'స్పష్టంగా చదవలేకపోయాం, ఇంకా లెక్కలో చేర్చలేదు';
  String get shakyTitle => 'దీన్ని సరిగ్గా చదివామా?';
  String get shakyHelp =>
      'ఇందులో కొంత స్పష్టంగా లేదు, అందుకే లెక్కలో చేర్చలేదు. అమౌంట్, తేదీ చెక్ చేయండి.';
  String get shakyRight => 'అవును, లెక్కలో చేర్చండి';
  String get shakyFix => 'మార్చండి';
  String get shakyRemove => 'తీసేయండి';
  String get unclearType => 'రకాన్ని ఎంచుకోండి, ఖర్చులో చేర్చలేదు';
  String get transaction => 'లావాదేవీ';
  String get partyUnknown => 'పేరు తెలియలేదు';
  String get chooseType => 'ఏం జరిగింది?';
  String get changeType => 'లావాదేవీ రకాన్ని మార్చండి';
  String get typeHelp => 'మీ పేమెంట్ యాప్‌లో చూడండి. కొనుగోలు మాత్రమే ఖర్చులో చేరుతుంది.';
  String get conflictHelp =>
      'వివరాలు సరిపోలడం లేదు. మీ పేమెంట్ యాప్‌లో అమౌంట్, రిఫరెన్స్ నంబర్ చెక్ చేయండి. మీకు '
      'కచ్చితంగా తెలిసినదే ఎంచుకోండి.';
  String get receivedMoney => 'డబ్బు వచ్చింది';
  String get transferMoney => 'పంపిన లేదా తిరిగి ఇచ్చిన డబ్బు';
  String get purchase => 'కొనుగోలు';
  String get outgoing => 'డబ్బు వెళ్లింది';
  String get refundType => 'రీఫండ్';
  String get notSpent => 'ఖర్చులో చేర్చలేదు';
  String get gotMoney => 'నాకు డబ్బు వచ్చింది';
  String get sentMoney => 'డబ్బు పంపాను లేదా తిరిగి ఇచ్చాను (ఖర్చు కాదు)';
  String get bought => 'ఇది ఒక కొనుగోలు';
  String get wentThrough => 'ఈ పేమెంట్ సక్సెస్ అయిందా?';
  String get checkStatus => 'మీ పేమెంట్ యాప్‌లో స్టేటస్ చూడండి.';
  String get succeeded => 'అవును, సక్సెస్ అయింది';
  String get didFail => 'పేమెంట్ ఫెయిల్ అయింది';
  String get later => 'తర్వాత నిర్ణయిస్తాను';
  String get typeSaved => 'సేవ్ అయింది. మీ మొత్తం ఖర్చు అప్‌డేట్ అయింది.';
  String get paymentRef => 'రిఫరెన్స్ నంబర్';
  String get fromAlert => 'పేమెంట్ అలర్ట్ నుంచి';
  String get fromScreenshot => 'స్క్రీన్‌షాట్ నుంచి చదివినది';
  String get fromVoice => 'మాటల్లో చెప్పినది';
  String get fromStatement => 'స్టేట్‌మెంట్ నుంచి చదివినది';
  String get fromMessage => 'మెసేజ్ నుంచి చదివినది';
  String reportedBy(String name) => '$name తెలిపింది';
  String get edit => 'ఎడిట్ చేయండి';
  String get recordedAs => 'నమోదైన పేరు:';
  String get back => 'వెనక్కి';
  String get saveFailed =>
      'దీన్ని ఈ ఫోన్‌లో సేవ్ చేయలేకపోయాం, కాబట్టి ఏదీ మారలేదు. స్టోరేజ్ చూసి మళ్లీ ప్రయత్నించండి.';
  String get undo => 'ముందులా మార్చండి';
  String get retry => 'మళ్లీ ప్రయత్నించండి';
  String get invalidGoal =>
      'సేవ్ చేసిన లక్ష్యాన్ని చదవలేకపోయాం. దాని బదులు కొత్తది పెట్టుకోండి. మీ ఎంట్రీలు అలాగే '
      'ఉన్నాయి.';
  String get cancel => 'రద్దు చేయండి';
  String get chooseLanguage => 'భాషను ఎంచుకోండి';
  String get languageCoverage =>
      'రోజూ వాడే స్క్రీన్‌లు తెలుగులో ఉన్నాయి: “ఈరోజు”, “లావాదేవీలు”, “విశ్లేషణ”, ఖర్చు జోడించే '
      'ఫారం, లక్ష్యాలు. “పొదుపు”, ఫైల్‌లను చదవడం, Sarvam, “సెట్టింగ్స్” ఇంకా ఇంగ్లీష్‌లోనే '
      'ఉన్నాయి. యాక్సెస్, మీ Sarvam కీ, డేటా తీసేయడం గురించిన మెసేజ్‌లు కూడా ఇంగ్లీష్‌లోనే '
      'ఉన్నాయి. తెలుగు చదివేవారు ఎవరూ ఈ పదాలను ఇంకా చెక్ చేయలేదు.';
  String step(int number, int total) => 'స్టెప్ $number / $total';
  String get welcomeFirst => 'మీ ఖర్చుల లెక్క';
  String get welcomeSecond => 'మీ దగ్గరే ఉంటుంది.';
  String get welcomeBody =>
      'మీ డబ్బు ఎక్కడికి వెళ్తోందో చూడండి, స్పష్టంగా లేనివి చెక్ చేయండి, ఎంత పొదుపు చేయవచ్చో '
      'ప్లాన్ చేసుకోండి.';
  String get sampleLedger => 'నమూనా లెక్క';
  String get sampleDate => '22 నవం';
  String get sampleTotal => 'ఆ రోజు ఖర్చు';
  String get sampleNote => 'ఇది ఊహించి రాసిన ఉదాహరణ. మీ లెక్క ఖాళీగా మొదలవుతుంది.';
  String get localTitle => 'మీ ఖర్చుల లెక్క ఎన్‌క్రిప్ట్ అయి ఉంటుంది';
  String get localBody =>
      'ఇది ఈ ఫోన్‌లో ఎన్‌క్రిప్ట్ అయి ఉంటుంది. అకౌంట్, బ్యాంక్ లాగిన్, ట్రాకింగ్ ఏవీ లేవు. మా '
      'దగ్గర దీని కాపీ లేదు, కాబట్టి ఈ ఫోన్ పోతే మేము దీన్ని తిరిగి తీసుకురాలేము.';
  String get offlineTitle => 'ఇంటర్నెట్ లేకపోయినా పనిచేస్తుంది';
  String get offlineBody =>
      'ఖర్చులు జోడించడానికి, మొత్తం ఖర్చు లెక్కించడానికి ఇంటర్నెట్ ఎప్పుడూ అవసరం లేదు.';
  String get approvalTitle => 'అసిస్టెంట్‌కు పంపే ప్రతి మెసేజ్‌కు మీ అనుమతి కావాలి';
  String get approvalBody =>
      'Sarvam అసిస్టెంట్ తప్పనిసరి కాదు, ఇప్పుడు ఆఫ్‌లో ఉంది. మీరు ఆన్ చేసినా, ప్రతి మెసేజ్, '
      'స్క్రీన్‌షాట్ లేదా రికార్డింగ్ మీరు చూసి “Send once” నొక్కిన తర్వాతే వెళ్తుంది.';
  String get getStarted => 'మొదలుపెట్టండి';
  String get captureTitle => 'ఖర్చులను ఎలా జోడిస్తారు?';
  String get captureBody => 'ఇక్కడ ఏది ఎంచుకున్నా, ఖర్చును మీరే టైప్ చేసి ఎప్పుడైనా జోడించవచ్చు.';
  String get manualTitle => 'మీరే జోడించడం';
  String get manualBody => 'అమౌంట్, షాపు పేరు టైప్ చేయండి. ఎలాంటి అనుమతీ అవసరం లేదు.';
  String get manualApps =>
      '“చెల్లించిన విధానం” లిస్ట్‌లో ఈ ఫోన్‌లో ఉన్న UPI యాప్‌లు కనిపిస్తాయి. UPI లింక్‌లను తెరిచే '
      'బ్యాంక్ యాప్‌లు కూడా అందులో ఉంటాయి.';
  String get useManual => 'నేనే జోడిస్తాను';
  String get manualOnly =>
      'ఖర్చులను మీరే జోడించాలి. వేరే యాప్‌ల అలర్ట్‌లను చదవడానికి iPhone ఏ యాప్‌నూ అనుమతించదు, '
      'కాబట్టి పేమెంట్‌లను ఆటోమేటిక్‌గా జోడించడం PaisaPilot యాప్‌కు సాధ్యం కాదు.';
  String get optional => 'తప్పనిసరి కాదు';
  String get changeLater => 'దీన్ని ఎప్పుడైనా “సెట్టింగ్స్” లో మార్చవచ్చు.';
  String get continueWithAlerts => 'కొనసాగించండి';
  String get continueManually => 'నేనే జోడిస్తూ కొనసాగుతాను';
  String get setGoal => 'పొదుపు లక్ష్యం పెట్టుకోండి';
  String get goalOffer => 'తప్పనిసరి కాదు. ఒక లక్ష్యాన్ని కళ్ల ముందు ఉంచుకోండి.';
  String get goalBody =>
      'తప్పనిసరి కాదు. PaisaPilot మీ లక్ష్యాన్ని “ఈరోజు” పేజీలో చూపిస్తుంది. ఇది మీ డబ్బును ఎక్కడికీ పంపదు. మీరు పక్కన పెట్టామని చెప్పిన మొత్తాన్ని మాత్రమే లెక్కిస్తుంది.';
  String get goalName => 'దేని కోసం పొదుపు చేస్తున్నారు?';
  String get goalNameError => 'చిన్న పేరు టైప్ చేయండి';
  String get goalAmount => 'లక్ష్యం (రూపాయల్లో)';
  String get goalAmountError => '12000 లాంటి అమౌంట్ టైప్ చేయండి, ₹1 కోటి వరకు';
  String get saveGoal => 'లక్ష్యాన్ని సేవ్ చేయండి';
  String get skipGoal => 'ఇప్పుడు వద్దు';
  String get editGoal => 'మీ పొదుపు లక్ష్యం';
  String get removeGoal => 'లక్ష్యాన్ని తీసేయండి';
  String get goalSaved => 'లక్ష్యం సేవ్ అయింది.';
  String get goalRemoved => 'లక్ష్యాన్ని తీసేశాం.';
  String goalTarget(String amount) => 'లక్ష్యం $amount. ఇంకా ఏమీ పక్కన పెట్టలేదు.';
  String goalProgress(String saved, String target) => '$target లో $saved పక్కన పెట్టారు';
  String goalReached(String saved, String target) =>
      'లక్ష్యం పూర్తయింది: $target లో $saved పక్కన పెట్టారు';
  String get asideAmount => 'పక్కన పెట్టిన మొత్తం (రూపాయల్లో)';
  String get addAside => 'లక్ష్యానికి జోడించండి';
  String asideAdded(String amount) => 'లక్ష్యానికి $amount జోడించాం.';
  String takeBackAside(String amount, String date) => '$date న జోడించిన $amount తీసేయండి';
  String get takeOutAside => 'కొంత డబ్బు తీశాను';
  String asideTakenOut(String amount) => 'లక్ష్యం నుండి $amount తగ్గించాం.';
  String asideTooMuch(String amount) => 'లక్ష్యంలో అంత డబ్బు లేదు. ఇప్పుడు $amount ఉంది.';
  String asideTakenBack(String amount) => '$amount తీసేశాం.';
  String get alertStalled =>
      'ఒక అలర్ట్‌ను సేవ్ చేయలేకపోయాం. స్టోరేజ్ చూడండి. మిస్ అయిన పేమెంట్‌లను మీరే జోడించండి.';
  String get alertsUnsaved => 'కొన్ని అలర్ట్‌లు ఇంకా సేవ్ కాలేదు. కాసేపు మళ్లీ ప్రయత్నిస్తున్నాం.';
  String get coverageTitle => 'ఈరోజు నమోదైనవి';
  String get coverageNone => 'ఈరోజు ఇంకా పేమెంట్‌లేవీ నమోదు కాలేదు.';
  String get coverageHeld => '“చెక్ చేయాలి” లో ఉన్నవి';
  String get checkBalance => 'బ్యాంక్ బ్యాలెన్స్ చెక్ చేయండి';
  String get balanceLeavesOut =>
      'క్యాష్, కార్డ్ పేమెంట్‌లు ఇందులో లేవు. మేము ఆటోమేటిక్‌గా ఏదీ జోడించం.';
  String get balanceDetail =>
      'మీ బ్యాంక్ ఇప్పుడు చూపిస్తున్న బ్యాలెన్స్ టైప్ చేయండి. PaisaPilot దాన్ని గత బ్యాలెన్స్‌తో '
      'పోల్చి చూస్తుంది. అది ఈ ఫోన్‌లోనే ఉంటుంది.';
  String get balanceNow => 'ఇప్పటి బ్యాలెన్స్';
  String get balanceUnclear => '12,450 లాంటి అమౌంట్ టైప్ చేయండి';
  String get balanceSay => 'మాటల్లో చెప్పండి';
  String get balanceSave => 'బ్యాలెన్స్ సేవ్ చేయండి';
  String get balancesForget => 'సేవ్ చేసిన బ్యాలెన్స్ తీసేయండి';
  String get balancesForgotten => 'సేవ్ చేసిన బ్యాలెన్స్ వివరాలు తీసేశాం.';
  String coverageTally(int count, String total) =>
      '$count ${count == 1 ? 'పేమెంట్' : 'పేమెంట్‌లు'} · $total';
  String balanceFirst(String balance) =>
      'బ్యాలెన్స్ నోట్ చేశాం: $balance. ఏది మిస్ అయిందో తెలియాలంటే తర్వాత మళ్లీ చెక్ చేయండి.';
  String balanceGap(String amount, String since) =>
      '$since నుంచి $amount దేనికి వెళ్లిందో తెలియలేదు';
  String balanceMore(String amount, String since) =>
      '$since నుంచి నమోదైన దానికంటే $amount ఎక్కువ వచ్చింది';
  String balanceFits(String since) => '$since నుంచి అన్నీ సరిపోయాయి';
  String sourceName(EntrySource source) => switch (source) {
    EntrySource.alert => 'పేమెంట్ అలర్ట్‌లు',
    EntrySource.screenshot => 'స్క్రీన్‌షాట్‌లు',
    EntrySource.voice => 'మాటల్లో చెప్పినవి',
    EntrySource.manual => 'మీరు జోడించినవి',
    EntrySource.statement => 'స్టేట్‌మెంట్‌లు',
    EntrySource.message => 'మెసేజ్‌లు',
    EntrySource.import => 'ఇంపోర్ట్ చేసినవి',
  };
  String get alertsNotRunning =>
      'పేమెంట్ అలర్ట్‌లు ఆఫ్‌లో ఉన్నాయి. మిస్ అయిన పేమెంట్‌లను మీరే జోడించండి.';
  String lastAlert(String when) => 'చివరిగా నమోదైన పేమెంట్ అలర్ట్: $when.';
  String unreadAlerts(int count) => count == 1
      ? '1 పేమెంట్ అలర్ట్‌ను చదవలేకపోయాం. దాన్ని మీరే జోడించండి.'
      : '$count పేమెంట్ అలర్ట్‌లను చదవలేకపోయాం. వాటిని మీరే జోడించండి.';
  String droppedAlerts(int count) =>
      '${count == 1 ? '1 అలర్ట్ మిస్ అయింది' : '$count అలర్ట్‌లు మిస్ అయ్యాయి'}. పేమెంట్‌లు ఏవైనా '
      'మిస్ అయ్యాయేమో చూడండి.';
  String get today => 'ఈరోజు';
  String get transactions => 'లావాదేవీలు';
  String get save => 'పొదుపు';
  String get settings => 'సెట్టింగ్స్';
  String get recordedSpend => 'నమోదైన ఖర్చు';
  String get week => 'వారం';
  String get month => 'నెల';
  String get addExpense => 'ఖర్చు జోడించండి';
  String get addScreenshot => 'స్క్రీన్‌షాట్ నుంచి జోడించండి';
  String get addFile => 'PDF, CSV లేదా Excel నుంచి జోడించండి';
  String get addMessage => 'మెసేజ్ నుంచి జోడించండి';
  String get addVoice => 'మాటల్లో చెప్పి జోడించండి';
  String get emptyTitle => 'ఇంకా ఖర్చులేవీ నమోదు కాలేదు';
  String get emptyBody =>
      'మీ మొదటి ఖర్చు జోడించండి, అది ₹20 టీ అయినా సరే. మీ వారం ఇక్కడి నుంచే మొదలవుతుంది.';
  String get recent => 'ఇటీవలి లావాదేవీలు';
  String get viewAll => 'అన్నీ చూడండి';
  String get insights => 'విశ్లేషణ';
  String get insightsEmptyTitle => 'మీ డబ్బు ఎక్కడికి వెళ్తోందో చూడండి';
  String get insightsEmptyBody =>
      'ఒక ఖర్చు లేదా బ్యాంక్ స్టేట్‌మెంట్ జోడించండి. అప్పుడు ఈ పేజీలో మీ ఖర్చు పేమెంట్ యాప్, '
      'కేటగిరీ, కాలం వారీగా కనిపిస్తుంది.';
  String get nothingInPeriod => 'ఈ సమయంలో ఖర్చులేవీ నమోదు కాలేదు.';
  String get askMoney => 'మీ ఖర్చును అడగండి';
  String get askMoneyDetail =>
      'ఎక్కడ మొదలుపెట్టాలి, ఏది పెరిగింది, ఏది మళ్లీ మళ్లీ వస్తోంది. ఈ పేజీ ఇంగ్లీష్‌లో ఉంది.';
  String get earlierPeriod => 'మునుపటిది';
  String get laterPeriod => 'తర్వాతది';
  String get byApp => 'పేమెంట్ యాప్ వారీగా';
  String get byCategory => 'కేటగిరీ వారీగా';
  String get topPlaces => 'ఎక్కువ ఖర్చు అయిన చోట్లు';
  String get notKnown => 'తెలియదు';
  String get nameTheApp =>
      'మీరు ఏ యాప్ వాడారో స్టేట్‌మెంట్‌లలో సాధారణంగా ఉండదు. దాన్ని జోడించడానికి “తెలియదు” నొక్కి, '
      'ఒక పేమెంట్ తెరిచి, “ఎడిట్ చేయండి” నొక్కండి. ఒకే ఫైల్ నుంచి వచ్చిన అన్ని పేమెంట్‌లకు '
      '“చెల్లించిన విధానం” ఒకేసారి ఎంచుకోవచ్చు.';
  String get workedOutHere => 'PaisaPilot నమోదు చేసిన వాటి ఆధారంగా ఈ ఫోన్‌లోనే లెక్కించినది.';
  String soFar(String period) => '$period, ఇప్పటివరకు';
  String payments(int count) => count == 1 ? '1 పేమెంట్' : '$count పేమెంట్‌లు';
  String comparedWith(String amount, int way, String before, {required bool sameDays}) {
    final when = sameDays ? '$before లో ఇవే రోజుల కంటే' : '$before కంటే';
    return way == 0
        ? '$when ఎక్కువా కాదు, తక్కువా కాదు'
        : '$when $amount ${way > 0 ? 'ఎక్కువ' : 'తక్కువ'}';
  }

  String get howTotal => 'ఈ మొత్తం ఎలా లెక్కించాం';
  String get notInTotal => 'ఈ మొత్తంలో చేర్చనివి';
  String smallRepeats(String shop, int count, String limit, String amount) =>
      '$shop: $limit లేదా అంతకంటే తక్కువ ఉన్న $count పేమెంట్‌లు, మొత్తం $amount.';
  String grewMost(String category, String amount) =>
      'ఎక్కువగా పెరిగిన ఖర్చు $category: $amount పెరిగింది.';
  String waitingNotCounted(int count) => count == 1
      ? '1 ఎంట్రీ “చెక్ చేయాలి” లో ఉంది. దాన్ని లెక్కలో చేర్చలేదు.'
      : '$count ఎంట్రీలు “చెక్ చేయాలి” లో ఉన్నాయి. వాటిని లెక్కలో చేర్చలేదు.';
  List<String> get categories => const [
    'ఆహారం',
    'ప్రయాణం',
    'కిరాణా',
    'షాపింగ్',
    'బిల్లులు',
    'ఆరోగ్యం',
    'చదువు',
    'వినోదం',
    'ఇతరం',
    'కేటగిరీ లేదు',
  ];
  String get otherUpi => 'వేరే UPI';
  String get card => 'కార్డ్';
  String get cash => 'క్యాష్';
  String get bankTransfer => 'బ్యాంక్ ట్రాన్స్‌ఫర్';
  String get otherWay => 'వేరే విధానం';
  String get unknownWay => 'తెలియదు';
  String get paidViaLabel => 'చెల్లించిన విధానం';
  String get anotherApp => 'వేరే యాప్';
  String get newExpense => 'కొత్త ఖర్చు';
  String get amountInRupees => 'అమౌంట్ (రూపాయల్లో)';
  String get amountError => '250 లేదా 99.50 లాంటి అమౌంట్ టైప్ చేయండి';
  String get whereSpent => 'ఎక్కడ ఖర్చు చేశారు?';
  String get whereError => 'షాపు పేరు లేదా ఏదైనా నోట్ టైప్ చేయండి';
  String get category => 'కేటగిరీ';
  String get saveExpense => 'ఖర్చు సేవ్ చేయండి';
  String added(String amount) => '$amount జోడించాం.';
  String optionalLabel(String label) => '$label (తప్పనిసరి కాదు)';
  String get editTitle => 'లావాదేవీని ఎడిట్ చేయండి';
  String get name => 'పేరు';
  String get nameError => 'పేరు టైప్ చేయండి';
  String alsoForOthers(int count) =>
      'దీనితో పాటు జోడించిన ${count == 1 ? 'మరో 1 పేమెంట్‌కు' : 'మిగతా $count పేమెంట్‌లకు'} కూడా '
      'ఇదే వాడండి';
  String get alsoForOthersNote => 'ఎలా చెల్లించారో వివరం లేని వాటికి మాత్రమే.';
  String get fixedByAlert => 'అమౌంట్, తేదీ పేమెంట్ అలర్ట్ నుంచి వచ్చాయి, కాబట్టి అవి మారవు.';
  String get fixedByRecords =>
      'అమౌంట్, తేదీ ఒకటి కంటే ఎక్కువ రికార్డ్‌ల నుంచి వచ్చాయి, కాబట్టి అవి మారవు.';
  String get saveChanges => 'మార్పులు సేవ్ చేయండి';
  String get review => 'చెక్ చేయాలి';
  String get nothingToCheck => 'చెక్ చేయడానికి ఏమీ లేదు';
  String get allIncluded => 'మేము చదవగలిగిన ప్రతి పేమెంట్ మీ మొత్తం ఖర్చులో ఉంది.';
  String get onlyYou => 'వీటిని మీరు మాత్రమే తేల్చగలరు. దేన్నైనా తర్వాత చూసుకోవచ్చు.';
  String get searchHint => 'షాపు లేదా అమౌంట్ వెతకండి';
  String get all => 'అన్నీ';
  String get expenses => 'ఖర్చులు';
  String get refunds => 'రీఫండ్‌లు';
  String get noMatches => 'సరిపోయే లావాదేవీలు లేవు';
  String get clearSearch => 'సెర్చ్, ఫిల్టర్‌లు తీసేయండి';
  String get whenPaid => 'తేదీ';
  String get chooseDates => 'తేదీలు ఎంచుకోండి';
  String get resetFilters => 'ఫిల్టర్‌లు తీసేయండి';
  String cameBack(String amount) =>
      '$amount వేరే పేమెంట్‌లకు తిరిగి వచ్చింది, అందుకే ఈ భాగాలు కలిపితే మొత్తం కంటే ఎక్కువ.';
  String spent(String amount) => '$amount ఖర్చు';
  String get recorded => 'నమోదైంది';
  String get samePayment => 'అదే పేమెంట్';
  String get duplicate => 'డూప్లికేట్';
  String get pending => 'పెండింగ్';
  String get failed => 'ఫెయిల్ అయింది';
  String get needsCategory => 'లెక్కలో చేర్చాం, కేటగిరీ కావాలి';
  String get maybeDuplicate => 'డూప్లికేట్ కావచ్చు, లెక్కలో చేర్చలేదు';
  String get maybeFailed => 'సక్సెస్ కాకపోయి ఉండవచ్చు, లెక్కలో చేర్చలేదు';
  String get refundAlone => 'కొనుగోలు లేని రీఫండ్, ఖర్చు నుంచి తగ్గించలేదు';
  String get entryRemoved => 'ఈ ఎంట్రీని తీసేశాం.';
  @override
  String get notTransaction => 'ఇది లావాదేవీ కాదు';
  @override
  String newIn(String version) => 'v$version లో కొత్తవి';
  @override
  String get newShops =>
      'బ్యాంక్ డెబిట్‌లో గ్యారేజ్, మందుల షాపు లేదా కిరాణా షాపు వంటి వ్యాపారం పేరు స్పష్టంగా ఉంటే, అది ఇప్పుడు అడగకుండానే ఖర్చులో కలుస్తుంది. ఒక వ్యక్తి పేరు మీద డెబిట్ అయితే ఇప్పటికీ అడుగుతుంది. అందువల్ల పాత మొత్తాలు పెరగవచ్చు.';
  @override
  String get newRefunds =>
      'రీఫండ్ ఇప్పుడు దాని కొనుగోలుతో జత అవుతుంది. ఒకే పేమెంట్ రెండుసార్లు తెలియజేయబడితే ఒక్కసారే లెక్కలోకి వస్తుంది. ఖర్చు కంటే రీఫండ్ ఎక్కువైన రోజు మొత్తం మైనస్‌లో కనిపిస్తుంది. అందువల్ల పాత మొత్తాలు తగ్గవచ్చు.';
  @override
  String get newMissing =>
      'బ్యాంక్ స్టేట్‌మెంట్ తెరిచిన తర్వాత, గత 7 లేదా 30 రోజుల్లో మీ లెక్కలో లేని పేమెంట్‌లను ఇప్పుడు వెతకవచ్చు. ఏవి కలపాలో మీరే ఎంచుకుంటారు. కలిపినవాటిని ఒకేసారి తీసేయవచ్చు.';
  @override
  String get newPlace =>
      'దానంతటదే చదివిన పేమెంట్‌ను ఎక్కడ ఖర్చు చేశారో ఇప్పుడు రాయవచ్చు. ఇది తప్పనిసరి కాదు. తర్వాతిసారి అదే పేరు మళ్లీ కనిపిస్తుంది.';
  @override
  String get newFood =>
      'మరిన్ని ఫుడ్ షాపులకు ఇప్పుడు దానంతటదే కేటగిరీ వస్తుంది. ఒక షాపుకు ఎప్పుడూ ఒకే కేటగిరీని ఎంచుకుని ఉంటే, దాని బ్యాంక్ డెబిట్‌లు ఇప్పుడు అడగకుండానే కలుస్తాయి. అందువల్ల పాత మొత్తాలు పెరగవచ్చు.';
  @override
  String get newAdverts => 'PaisaPilot ఇప్పుడు వోచర్లు, బహుమతుల ప్రకటనలను చెల్లింపులుగా పొరబడదు.';
  @override
  String get newDiscard =>
      '“$review”లో ఉన్న అలర్ట్ అసలు చెల్లింపు కాకపోతే, దాన్ని తెరిచి “$notTransaction” నొక్కండి. దీన్ని రద్దు కూడా చేయవచ్చు.';
  @override
  String get newOpening =>
      'యాప్ తెరుచుకునేటప్పుడు ఇప్పుడు దాదాపు ఒక సెకను స్క్రీన్ అంతా దాని లోగో కనిపిస్తుంది. ఫోన్‌లో యానిమేషన్లు ఆపి ఉంటే యాప్ నేరుగా తెరుచుకుంటుంది.';
  @override
  String get gotIt => 'అర్థమైంది';
  String get inEnglish => 'ఈ పేజీ ఇంగ్లీషులో ఉంది.';
  String get newPrivacy =>
      'సెట్టింగ్స్‌లో ఇప్పుడు ప్రైవసీ పాలసీ ఉంది. యాప్ ఏమి చదువుతుందో, ఏమి ఉంచుతుందో, ఏమి పంపుతుందో అందులో ఉంది. ఇంటర్నెట్ లేకుండా కూడా చదవవచ్చు.';
  String get refundTitle => 'ఈ రీఫండ్‌కు సరిపోయే కొనుగోలు దొరకలేదు';
  String get refundDetail =>
      'ఈ రీఫండ్ ఇంతకుముందు చేసిన ఏ కొనుగోలుదో గుర్తించలేకపోయాం. కొనుగోలు, రిఫరెన్స్ నంబర్ చెక్ '
      'చేయండి. మీ మొత్తం ఖర్చు మారలేదు.';
  String get whichOrder => 'ఇది ఏ ఆర్డర్ రీఫండ్?';
  String get leaveOut => 'ఖర్చు నుంచి తగ్గించవద్దు';
  String takenOff(String category) => '“$category” ఖర్చు నుంచి తగ్గించాం.';
  String get isDuplicate => 'ఇప్పటికే లెక్కలో ఉన్న పేమెంట్‌కు ఇది రెండో రికార్డ్.';
  String get isMerged => 'ఇది అదే పేమెంట్‌కు మరో రికార్డ్. దీన్ని ఒక్కసారే లెక్కించాం.';
  String get isPending => 'పేమెంట్ సక్సెస్ అయితేనే లెక్కలో చేరుతుంది.';
  String get isFailed => 'పేమెంట్ ఫెయిల్ అయింది కాబట్టి లెక్కలో చేర్చలేదు.';
  String get importedByYou => 'మీరు ఇంపోర్ట్ చేసినది';
  String get oneOff => 'ఒక్కసారి కొనుగోలు';
  String get oneOffCostly =>
      'దీని ధర ఇక్కడి మామూలు ధరకు మూడు రెట్ల కంటే ఎక్కువ, అందుకే పొదుపు సూచనల నుంచి ఆటోమేటిక్‌గా '
      'తప్పించాం.';
  String get oneOffDurable =>
      'ఇది ఎక్కువ కాలం వాడే వస్తువులా ఉంది, అందుకే పొదుపు సూచనల నుంచి ఆటోమేటిక్‌గా తప్పించాం.';
  String get oneOffChosen => 'ఈ కొనుగోలును పొదుపు సూచనల నుంచి తప్పించాలని మీరు ఎంచుకున్నారు.';
  String get oneOffNot => 'ఈ కొనుగోలును పొదుపు సూచనల్లో లెక్కించవచ్చు.';
  String get stillSpending => 'ఇది ఖర్చుగానే లెక్కలో ఉంటుంది.';
  String get oneOffOut => 'పొదుపు సూచనల నుంచి తప్పించాం.';
  String get oneOffIn => 'పొదుపు సూచనల్లో లెక్కించవచ్చు.';
  String get oneOrTwoExpenses => 'ఒక ఖర్చా, రెండా?';
  String get oneOrTwoRefunds => 'ఒక రీఫండా, రెండా?';
  String anotherRecord(String amount, String merchant, String day, String? time) =>
      'మరో రికార్డ్‌లో ఇలా ఉంది: $merchant, $amount, $day${time == null ? '' : ', $time'}. మీరు '
      'నిర్ణయించే వరకు ఈ రికార్డ్ లెక్కలో చేరదు.';
  String get markDuplicate => 'డూప్లికేట్‌గా గుర్తించండి';
  String get leaveRecordOut => 'ఈ రికార్డ్‌ను చేర్చవద్దు.';
  String get keepBothExpenses => 'రెండు ఖర్చులూ ఉంచండి';
  String get keepBothRefunds => 'రెండు రీఫండ్‌లూ ఉంచండి';
  String get refundNeedsPurchase => 'ఈ రీఫండ్‌కు సరిపోయే కొనుగోలు ఇంకా దొరకలేదు.';
  String get keepSeparate => 'దీన్ని వేరే లావాదేవీగా ఉంచండి.';
  String weekTotal(String amount) => 'వారం మొత్తం ఖర్చు $amount';
  String savedWeekTotal(String amount) => 'సేవ్ అయింది. వారం మొత్తం ఖర్చు $amount.';
  String get whatFor => 'ఇది దేని కోసం?';
  String get alreadyCounted =>
      'ఇది ఇప్పటికే “కేటగిరీ లేదు” కింద మీ మొత్తం ఖర్చులో ఉంది. సరిపోయేది ఎంచుకోండి.';
  String get pickedByName => 'పేరును బట్టి ఈ ఫోన్‌లోనే ఎంచుకున్నాం. తప్పైతే మార్చండి.';
  String get pickedByRule => 'దీన్ని గుర్తుంచుకోమని మీరు చెప్పారు, అందుకే ఎంచుకున్నాం.';
  String get chosenByYou => 'మీరు ఎంచుకున్నది.';
  String always(String merchant) => '$merchant పేమెంట్‌లకు ఎప్పుడూ ఈ కేటగిరీనే వాడండి';
  String get alwaysNote =>
      'వీరి పాత, కొత్త పేమెంట్‌లన్నింటికీ ఇదే కేటగిరీ వస్తుంది, మీరే కేటగిరీ ఎంచుకున్న వాటికి '
      'తప్ప. ఇది ఈ ఫోన్‌లో మాత్రమే గుర్తుంటుంది.';
  String get saveCategory => 'కేటగిరీ సేవ్ చేయండి';
  String savedIn(String category) => 'సేవ్ అయింది: $category.';
  String filesWaiting(int count) =>
      count == 1 ? '1 ఫైల్ వెయిటింగ్‌లో ఉంది' : '$count ఫైల్‌లు వెయిటింగ్‌లో ఉన్నాయి';
  String get filesWaitingNote =>
      'మీరు అనుమతి ఇచ్చే వరకు ఏదీ పంపం. వీటిని చదివించండి, లేదా మీరే టైప్ చేయండి.';
  String checkEntries(int count) => '$count ${count == 1 ? 'ఎంట్రీ' : 'ఎంట్రీలు'} చెక్ చేయండి';
  String afterRefund(String amount) => '$amount రీఫండ్ తగ్గించాక';

  String whatWas(String amount) => '$amount దేనికి?';
  String get askPrivate => 'ఒక పేమెంట్‌కు మీ సమాధానం కావాలి';
  String get askType => 'టైప్ చేయండి';
  String askAlways(String category) => 'ఎప్పుడూ $category';
  String get askUnsure =>
      'దీనికి ఏ కేటగిరీ సరిపోలేదు. ఒకటి ఎంచుకోండి, లేదా అన్నీ చూడటానికి ట్యాప్ చేయండి.';
  String get askNotSaved => 'ఇంకా సేవ్ కాలేదు. పూర్తి చేయడానికి ట్యాప్ చేయండి.';
  String get askWaiting => 'ఒక పేమెంట్ అలర్ట్ వేచి ఉంది';
  String get askWaitingBody => 'దాన్ని సేవ్ చేయడానికి PaisaPilot తెరవండి.';
  String get amountHidden => 'మొత్తం దాచబడింది';
  String asideThisWeek(String amount) => 'ఈ వారం $amount పక్కన పెట్టారు';
  String get widgetNoGoal => 'PaisaPilotలో లక్ష్యం పెట్టుకోండి';
}
