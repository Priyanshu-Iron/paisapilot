// ignore_for_file: annotate_overrides
import '../../domain/calendar.dart';
import '../../domain/entry.dart';
import '../../domain/setup.dart';
import 'safety_in_english.dart';

/// No Marathi reader has checked this yet. Names of months and days are from CLDR.
class Marathi extends SafetyInEnglish {
  const Marathi();

  AppLanguage get language => AppLanguage.marathi;
  DateNames get dates => const DateNames(
    months: [
      'जानेवारी',
      'फेब्रुवारी',
      'मार्च',
      'एप्रिल',
      'मे',
      'जून',
      'जुलै',
      'ऑगस्ट',
      'सप्टेंबर',
      'ऑक्टोबर',
      'नोव्हेंबर',
      'डिसेंबर',
    ],
    short: [
      'जाने',
      'फेब्रु',
      'मार्च',
      'एप्रि',
      'मे',
      'जून',
      'जुलै',
      'ऑग',
      'सप्टें',
      'ऑक्टो',
      'नोव्हें',
      'डिसें',
    ],
    weekdays: ['सोम', 'मंगळ', 'बुध', 'गुरु', 'शुक्र', 'शनि', 'रवि'],
  );

  String get conflictSummary => 'माहिती जुळत नाही, खर्चात धरलेले नाही';
  String get shakySummary => 'नीट वाचता आले नाही, अजून खर्चात धरलेले नाही';
  String get shakyTitle => 'हे बरोबर आहे का?';
  String get shakyHelp =>
      'यातला काही भाग स्पष्ट नव्हता, म्हणून हे खर्चात धरलेले नाही. रक्कम आणि दिवस तपासा.';
  String get shakyRight => 'हो, खर्चात धरा';
  String get shakyFix => 'बदला';
  String get shakyRemove => 'काढून टाका';
  String get unclearType => 'प्रकार निवडा, खर्चात धरलेले नाही';
  String get transaction => 'व्यवहार';
  String get partyUnknown => 'नाव मिळाले नाही';
  String get chooseType => 'काय झाले होते?';
  String get changeType => 'व्यवहाराचा प्रकार बदला';
  String get typeHelp => 'तुमच्या पेमेंट ॲपमध्ये तपासा. फक्त खरेदीच खर्चात धरली जाते.';
  String get conflictHelp =>
      'माहिती जुळत नाही. पेमेंट ॲपमध्ये रक्कम आणि रेफरन्स तपासा. ज्याची खात्री आहे तेच निवडा.';
  String get receivedMoney => 'पैसे मिळाले';
  String get transferMoney => 'पैसे पाठवले किंवा परत केले';
  String get purchase => 'खरेदी';
  String get outgoing => 'पैसे दिले';
  String get refundType => 'रिफंड';
  String get notSpent => 'खर्चात धरलेले नाही';
  String get gotMoney => 'मला पैसे मिळाले';
  String get sentMoney => 'मी पैसे पाठवले किंवा परत केले (खर्च नाही)';
  String get bought => 'मी खरेदी केली';
  String get wentThrough => 'हे पेमेंट पूर्ण झाले का?';
  String get checkStatus => 'तुमच्या पेमेंट ॲपमध्ये स्टेटस तपासा.';
  String get succeeded => 'हो, पूर्ण झाले';
  String get didFail => 'पेमेंट अयशस्वी झाले';
  String get later => 'नंतर ठरवा';
  String get typeSaved => 'सेव्ह झाले. तुमचा एकूण खर्च अपडेट झाला आहे.';
  String get paymentRef => 'रेफरन्स';
  String get fromAlert => 'पेमेंट अलर्टमधून';
  String get fromScreenshot => 'स्क्रीनशॉटमधून वाचलेले';
  String get fromVoice => 'बोलून सांगितलेले';
  String get fromStatement => 'स्टेटमेंटमधून वाचलेले';
  String get fromMessage => 'मेसेजमधून वाचलेले';
  String reportedBy(String name) => '$name ने कळवले';
  String get edit => 'माहिती बदला';
  String get recordedAs => 'नोंदीतले नाव:';
  String get back => 'मागे';
  String get saveFailed =>
      'हे या फोनवर सेव्ह करता आले नाही, म्हणून काहीही बदललेले नाही. स्टोरेज तपासा आणि पुन्हा '
      'प्रयत्न करा.';
  String get undo => 'पूर्ववत करा';
  String get retry => 'पुन्हा प्रयत्न करा';
  String get invalidGoal =>
      'सेव्ह केलेले ध्येय वाचता आले नाही. त्याच्या जागी नवीन ध्येय ठरवा. तुमच्या नोंदी तशाच आहेत.';
  String get cancel => 'रद्द करा';
  String get chooseLanguage => 'भाषा निवडा';
  String get languageCoverage =>
      'मराठीत रोजच्या स्क्रीन आहेत: आज, व्यवहार, विश्लेषण, खर्चाचा फॉर्म आणि ध्येये. बचत, फाइल '
      'वाचणे, Sarvam आणि सेटिंग्ज अजून इंग्रजीत आहेत. ॲक्सेस, तुमची Sarvam की आणि माहिती पुसणे '
      'याबद्दलचे मेसेजही इंग्रजीत आहेत. मराठी वाचणाऱ्या कोणीही हे शब्द अजून तपासलेले नाहीत.';
  String step(int number, int total) => '$total पैकी $number';
  String get welcomeFirst => 'तुमचा हिशोब';
  String get welcomeSecond => 'तुमच्याकडेच.';
  String get welcomeBody =>
      'पैसे कुठे जातात ते पाहा, जे स्पष्ट नाही ते तपासा आणि किती बचत करता येईल ते ठरवा.';
  String get sampleLedger => 'नमुना हिशोब';
  String get sampleDate => '22 नोव्हें';
  String get sampleTotal => 'त्या दिवसाचा खर्च';
  String get sampleNote => 'हे काल्पनिक उदाहरण आहे. तुमचा हिशोब सुरुवातीला रिकामा असेल.';
  String get localTitle => 'तुमचा हिशोब एन्क्रिप्ट केलेला आहे';
  String get localBody =>
      'तो इथे एन्क्रिप्ट केलेला असतो. अकाउंट, बँक लॉगिन किंवा ट्रॅकिंग नाही. आमच्याकडे त्याची '
      'कॉपी नाही, त्यामुळे हा फोन हरवला तर आम्ही हिशोब परत मिळवून देऊ शकत नाही.';
  String get offlineTitle => 'इंटरनेटशिवाय चालते';
  String get offlineBody => 'खर्च जोडायला आणि एकूण खर्च काढायला इंटरनेट कधीच लागत नाही.';
  String get approvalTitle => 'असिस्टंटचा प्रत्येक मेसेज तुम्ही मंजूर करता';
  String get approvalBody =>
      'Sarvam असिस्टंट ऐच्छिक आहे आणि बंद आहे. तो चालू केला, तरी प्रत्येक मेसेज, स्क्रीनशॉट किंवा '
      'रेकॉर्डिंग तुम्ही पाहून “Send once” वर टॅप केल्यावरच पाठवले जाते.';
  String get getStarted => 'सुरू करा';
  String get captureTitle => 'खर्च कसे जोडणार?';
  String get captureBody => 'इथे काहीही निवडा, खर्च स्वतः लिहून नेहमीच जोडता येतो.';
  String get manualTitle => 'स्वतः नोंद';
  String get manualBody => 'रक्कम आणि दुकानाचे नाव लिहा. यासाठी कोणतीही परवानगी लागत नाही.';
  String get manualApps =>
      '“पेमेंटची पद्धत” मध्ये या फोनवर सापडलेली UPI ॲप दिसतात. UPI लिंक उघडणारी बँकेची ॲपही त्यात '
      'असतात.';
  String get useManual => 'स्वतः नोंद करा';
  String get manualOnly =>
      'खर्च तुम्ही स्वतः जोडता. iPhone वर ॲपना दुसऱ्या ॲपचे अलर्ट वाचता येत नाहीत, त्यामुळे '
      'PaisaPilot तुमच्यासाठी पेमेंट जोडू शकत नाही.';
  String get optional => 'ऐच्छिक';
  String get changeLater => 'हे सेटिंग्जमध्ये कधीही बदलता येते.';
  String get continueWithAlerts => 'पुढे जा';
  String get continueManually => 'स्वतः नोंद करून पुढे जा';
  String get setGoal => 'बचतीचे ध्येय ठरवा';
  String get goalOffer => 'ऐच्छिक. एक ध्येय नजरेसमोर ठेवा.';
  String get goalBody =>
      'ऐच्छिक. PaisaPilot हे ध्येय “आज” वर दाखवत राहते. हे ॲप तुमचे पैसे कुठेही पाठवत नाही. तुम्ही बाजूला ठेवल्याचे सांगता तेवढीच रक्कम मोजली जाते.';
  String get goalName => 'तुम्ही कशासाठी बचत करत आहात?';
  String get goalNameError => 'छोटे नाव लिहा';
  String get goalAmount => 'ध्येय, रुपयांत';
  String get goalAmountError => '12000 सारखी रक्कम लिहा, ₹1 कोटीपर्यंत';
  String get saveGoal => 'ध्येय सेव्ह करा';
  String get skipGoal => 'आत्ता नको';
  String get editGoal => 'तुमचे बचतीचे ध्येय';
  String get removeGoal => 'ध्येय काढून टाका';
  String get goalSaved => 'ध्येय सेव्ह झाले.';
  String get goalRemoved => 'ध्येय काढून टाकले.';
  String goalTarget(String amount) => 'ध्येय $amount. अजून काही बाजूला ठेवलेले नाही.';
  String goalProgress(String saved, String target) => '$target पैकी $saved बाजूला ठेवले';
  String goalReached(String saved, String target) =>
      'ध्येय पूर्ण झाले: $target पैकी $saved बाजूला ठेवले';
  String get asideAmount => 'बाजूला ठेवलेली रक्कम, रुपयांत';
  String get addAside => 'ध्येयात जोडा';
  String asideAdded(String amount) => 'ध्येयात $amount जोडले.';
  String takeBackAside(String amount, String date) => '$date चे $amount काढून टाका';
  String get takeOutAside => 'काही पैसे काढले';
  String asideTakenOut(String amount) => 'ध्येयातून $amount कमी केले.';
  String asideTooMuch(String amount) => 'ध्येयात एवढे पैसे नाहीत. सध्या $amount आहेत.';
  String asideTakenBack(String amount) => '$amount काढून टाकले.';
  String get alertStalled =>
      'एक अलर्ट सेव्ह करता आला नाही. स्टोरेज तपासा आणि राहिलेली पेमेंट स्वतः जोडा.';
  String get alertsUnsaved =>
      'काही अलर्ट अजून सेव्ह झालेले नाहीत. थोडा वेळ पुन्हा प्रयत्न सुरू आहे.';
  String get coverageTitle => 'आज नोंदवलेले';
  String get coverageNone => 'आज अजून एकही पेमेंट नोंदवलेले नाही.';
  String get coverageHeld => 'तपासणीत बाकी';
  String get checkBalance => 'बँक बॅलन्स जुळवून पाहा';
  String get balanceLeavesOut => 'यात रोख आणि कार्ड पेमेंट नाहीत, आणि काहीही आपोआप जोडले जात नाही.';
  String get balanceDetail =>
      'तुमची बँक आत्ता जो बॅलन्स दाखवते तो लिहा. PaisaPilot तो मागच्या बॅलन्सशी जुळवून पाहते. तो '
      'याच डिव्हाइसवर राहतो.';
  String get balanceNow => 'आत्ताचा बॅलन्स';
  String get balanceUnclear => '12,450 सारखी रक्कम लिहा';
  String get balanceSay => 'बोलून सांगा';
  String get balanceSave => 'बॅलन्स सेव्ह करा';
  String get balancesForget => 'नोंदवलेले बॅलन्स पुसा';
  String get balancesForgotten => 'नोंदवलेले बॅलन्स पुसले.';
  String coverageTally(int count, String total) => '$count पेमेंट · $total';
  String balanceFirst(String balance) =>
      'बॅलन्स नोंदवला: $balance. काय राहिले ते कळण्यासाठी नंतर पुन्हा जुळवून पाहा.';
  String balanceGap(String amount, String since) => '$since पासून $amount चा हिशोब लागत नाही';
  String balanceMore(String amount, String since) =>
      '$since पासून, नोंदवलेल्या रकमेपेक्षा $amount जास्त आले';
  String balanceFits(String since) => '$since पासूनचा सगळा हिशोब लागतो';
  String sourceName(EntrySource source) => switch (source) {
    EntrySource.alert => 'पेमेंट अलर्ट',
    EntrySource.screenshot => 'स्क्रीनशॉट',
    EntrySource.voice => 'बोलून',
    EntrySource.manual => 'तुम्ही जोडलेले',
    EntrySource.statement => 'स्टेटमेंट',
    EntrySource.message => 'मेसेज',
    EntrySource.import => 'इंपोर्ट केलेले',
  };
  String get alertsNotRunning => 'पेमेंट अलर्ट बंद आहेत. राहिलेली पेमेंट स्वतः जोडा.';
  String lastAlert(String when) => 'शेवटचा पेमेंट अलर्ट नोंदवला: $when.';
  String unreadAlerts(int count) => count == 1
      ? '1 पेमेंट अलर्ट वाचता आला नाही. ते पेमेंट स्वतः जोडा.'
      : '$count पेमेंट अलर्ट वाचता आले नाहीत. ती पेमेंट स्वतः जोडा.';
  String droppedAlerts(int count) => count == 1
      ? '1 अलर्ट सुटला. एखादे पेमेंट राहिले आहे का ते तपासा.'
      : '$count अलर्ट सुटले. एखादे पेमेंट राहिले आहे का ते तपासा.';
  String get today => 'आज';
  String get transactions => 'व्यवहार';
  String get save => 'बचत';
  String get settings => 'सेटिंग्ज';
  String get recordedSpend => 'नोंदवलेला खर्च';
  String get week => 'आठवडा';
  String get month => 'महिना';
  String get addExpense => 'खर्च जोडा';
  String get addScreenshot => 'स्क्रीनशॉटमधून जोडा';
  String get addFile => 'PDF, CSV किंवा Excel मधून जोडा';
  String get addMessage => 'मेसेजमधून जोडा';
  String get addVoice => 'बोलून जोडा';
  String get emptyTitle => 'अजून एकही खर्च नोंदवलेला नाही';
  String get emptyBody => 'पहिला खर्च जोडा, अगदी ₹20 चा चहा असला तरी. तुमचा आठवडा इथून सुरू होतो.';
  String get recent => 'अलीकडचे व्यवहार';
  String get viewAll => 'सगळे पाहा';
  String get insights => 'विश्लेषण';
  String get insightsEmptyTitle => 'पैसे कुठे जातात ते पाहा';
  String get insightsEmptyBody =>
      'एखादा खर्च किंवा बँक स्टेटमेंट जोडा. मग या पेजवर पेमेंट ॲप, कॅटेगरी आणि वेळेनुसार तुमचा '
      'खर्च दिसेल.';
  String get nothingInPeriod => 'या काळात कोणताही खर्च नोंदवलेला नाही.';
  String get askMoney => 'तुमच्या खर्चाला विचारा';
  String get askMoneyDetail =>
      'कुठून सुरुवात करायची, काय वाढलं आणि काय पुन्हा पुन्हा होतंय. हे पेज इंग्रजीत आहे.';
  String get earlierPeriod => 'आधीचा काळ';
  String get laterPeriod => 'नंतरचा काळ';
  String get byApp => 'पेमेंट ॲपनुसार';
  String get byCategory => 'कॅटेगरीनुसार';
  String get topPlaces => 'सर्वात जास्त खर्च कुठे झाला';
  String get notKnown => 'माहीत नाही';
  String get nameTheApp =>
      'कोणते ॲप वापरले हे स्टेटमेंटमध्ये क्वचितच लिहिलेले असते. ते जोडण्यासाठी “माहीत नाही” वर '
      'टॅप करा, एखादे पेमेंट उघडा आणि “माहिती बदला” वर टॅप करा. एकाच फाइलमधल्या सगळ्या पेमेंटसाठी '
      '“पेमेंटची पद्धत” एकदम निवडता येते.';
  String get workedOutHere =>
      'PaisaPilot मध्ये नोंदवलेल्या माहितीवरून, याच डिव्हाइसवर काढलेला हिशोब.';
  String soFar(String period) => '$period, आतापर्यंत';
  String payments(int count) => '$count पेमेंट';
  String comparedWith(String amount, int way, String before, {required bool sameDays}) {
    if (way == 0) return sameDays ? '$before च्या याच दिवसांइतकाच' : '$before इतकाच';
    final than = sameDays ? '$before च्या याच दिवसांपेक्षा' : '$before पेक्षा';
    return '$than $amount ${way > 0 ? 'जास्त' : 'कमी'}';
  }

  String get howTotal => 'ही एकूण रक्कम कशी काढली';
  String get notInTotal => 'या रकमेत न धरलेल्या नोंदी';
  String smallRepeats(String shop, int count, String limit, String amount) =>
      '$shop: $limit किंवा त्यापेक्षा कमी रकमेची $count पेमेंट, एकूण $amount.';
  String grewMost(String category, String amount) => '$category: सर्वात जास्त वाढ, $amount.';
  String waitingNotCounted(int count) => count == 1
      ? '1 नोंद तपासणीत बाकी आहे आणि खर्चात धरलेली नाही.'
      : '$count नोंदी तपासणीत बाकी आहेत आणि खर्चात धरलेल्या नाहीत.';
  List<String> get categories => const [
    'खाणे-पिणे',
    'प्रवास',
    'किराणा',
    'शॉपिंग',
    'बिले',
    'आरोग्य',
    'शिक्षण',
    'मनोरंजन',
    'इतर',
    'कॅटेगरी नाही',
  ];
  String get otherUpi => 'इतर UPI';
  String get card => 'कार्ड';
  String get cash => 'रोख';
  String get bankTransfer => 'बँक ट्रान्सफर';
  String get otherWay => 'इतर';
  String get unknownWay => 'माहीत नाही';
  String get paidViaLabel => 'पेमेंटची पद्धत';
  String get anotherApp => 'दुसरे ॲप';
  String get newExpense => 'नवीन खर्च';
  String get amountInRupees => 'रक्कम, रुपयांत';
  String get amountError => '250 किंवा 99.50 सारखी रक्कम लिहा';
  String get whereSpent => 'खर्च कुठे केला?';
  String get whereError => 'दुकानाचे नाव किंवा एखादी टीप लिहा';
  String get category => 'कॅटेगरी';
  String get saveExpense => 'खर्च सेव्ह करा';
  String added(String amount) => '$amount जोडले.';
  String optionalLabel(String label) => '$label (ऐच्छिक)';
  String get editTitle => 'व्यवहार बदला';
  String get name => 'नाव';
  String get nameError => 'नाव लिहा';
  String alsoForOthers(int count) => count == 1
      ? 'यासोबत जोडलेल्या आणखी 1 पेमेंटसाठीही हेच वापरा'
      : 'यासोबत जोडलेल्या इतर $count पेमेंटसाठीही हेच वापरा';
  String get alsoForOthersNote => 'फक्त ज्यांत पेमेंटची पद्धत लिहिलेली नाही त्यांच्यासाठी.';
  String get fixedByAlert => 'रक्कम आणि दिवस पेमेंट अलर्टमधून आले आहेत, म्हणून ते बदलत नाहीत.';
  String get fixedByRecords =>
      'रक्कम आणि दिवस एकापेक्षा जास्त नोंदींमधून आले आहेत, म्हणून ते बदलत नाहीत.';
  String get saveChanges => 'बदल सेव्ह करा';
  String get review => 'तपासणी';
  String get nothingToCheck => 'तपासण्यासारखे काही नाही';
  String get allIncluded => 'आम्हाला वाचता आलेले प्रत्येक पेमेंट तुमच्या एकूण खर्चात आहे.';
  String get onlyYou => 'हे फक्त तुम्हीच ठरवू शकता. हवे ते नंतरसाठी ठेवा.';
  String get searchHint => 'दुकान किंवा रक्कम शोधा';
  String get all => 'सगळे';
  String get expenses => 'खर्च';
  String get refunds => 'रिफंड';
  String get noMatches => 'असा कोणताही व्यवहार सापडला नाही';
  String get clearSearch => 'शोध आणि फिल्टर काढा';
  String get whenPaid => 'तारीख';
  String get chooseDates => 'तारखा निवडा';
  String get resetFilters => 'फिल्टर काढा';
  String cameBack(String amount) =>
      '$amount इतर पेमेंटचे परत आले, त्यामुळे या भागांची बेरीज एकूणपेक्षा जास्त आहे.';
  String spent(String amount) => '$amount खर्च';
  String get recorded => 'नोंदवले';
  String get samePayment => 'तेच पेमेंट';
  String get duplicate => 'डुप्लिकेट';
  String get pending => 'पेंडिंग';
  String get failed => 'अयशस्वी';
  String get needsCategory => 'खर्चात धरले आहे, कॅटेगरी हवी';
  String get maybeDuplicate => 'कदाचित डुप्लिकेट, खर्चात धरलेले नाही';
  String get maybeFailed => 'कदाचित पेमेंट झाले नाही, खर्चात धरलेले नाही';
  String get refundAlone => 'रिफंडची खरेदी सापडली नाही, खर्चातून वजा केलेला नाही';
  String get entryRemoved => 'ही नोंद काढून टाकली आहे.';
  @override
  String get notTransaction => 'हा व्यवहार नाही';
  @override
  String newIn(String version) => 'v$version मध्ये नवीन';
  @override
  String get newShops =>
      'बँक डेबिटमध्ये गॅरेज, औषधांचे दुकान किंवा किराणा दुकान अशा व्यवसायाचे स्पष्ट नाव असेल, तर ते आता न विचारता खर्चात जोडले जाते. एखाद्या व्यक्तीच्या नावाचे डेबिट अजूनही विचारते. त्यामुळे आधीची एकूण रक्कम वाढू शकते.';
  @override
  String get newRefunds =>
      'रिफंड आता त्याच्या खरेदीशी जुळवला जातो, आणि एकच पेमेंट दोनदा कळवले गेले तर ते एकदाच मोजले जाते. ज्या दिवशी खर्चापेक्षा रिफंड जास्त असेल, त्या दिवसाची एकूण रक्कम उणे दिसते. त्यामुळे आधीची एकूण रक्कम कमी होऊ शकते.';
  @override
  String get newMissing =>
      'बँक स्टेटमेंट उघडल्यानंतर आता तुम्ही मागील 7 किंवा 30 दिवसांतील अशी पेमेंट शोधू शकता, जी तुमच्या नोंदींमध्ये नाहीत. काय जोडायचे ते तुम्ही निवडता, आणि जोडलेले एकाच वेळी परत काढू शकता.';
  @override
  String get newPlace =>
      'जे पेमेंट आपोआप वाचले गेले, ते कुठे खर्च केले हे आता तुम्ही लिहू शकता. हे आवश्यक नाही, आणि पुढच्या वेळी तेच नाव पुन्हा सुचवले जाते.';
  @override
  String get newFood =>
      'खाण्याच्या आणखी ठिकाणांना आता आपोआप कॅटेगरी मिळते. एखाद्या दुकानासाठी तुम्ही नेहमी एकच कॅटेगरी निवडली असेल, तर त्याचे बँक डेबिट आता न विचारता जोडले जातात. त्यामुळे आधीची एकूण रक्कम वाढू शकते.';
  @override
  String get newAdverts => 'PaisaPilot आता व्हाउचर आणि बक्षिसांच्या जाहिरातींना पेमेंट समजत नाही.';
  @override
  String get newDiscard =>
      'तपासणीतील एखादा अलर्ट मुळात पेमेंट नव्हताच, तर तो उघडा आणि “$notTransaction” दाबा. ते परतही घेता येते.';
  @override
  String get newOpening =>
      'अ‍ॅप उघडताना आता सुमारे एक सेकंद पूर्ण स्क्रीनवर त्याचा लोगो दिसतो. फोनमध्ये अ‍ॅनिमेशन बंद असतील तर अ‍ॅप थेट उघडते.';
  @override
  String get gotIt => 'समजले';
  String get inEnglish => 'हे पान इंग्रजीत आहे.';
  String get newPrivacy =>
      'सेटिंग्जमध्ये आता प्रायव्हसी पॉलिसी आहे. अ‍ॅप काय वाचते, काय ठेवते आणि काय पाठवते, ते त्यात लिहिले आहे. ती इंटरनेटशिवायही वाचता येते.';
  String get refundTitle => 'या रिफंडची खरेदी सापडली नाही';
  String get refundDetail =>
      'हा रिफंड आधीच्या नेमक्या कोणत्या एका खरेदीचा आहे ते ओळखता आले नाही. खरेदी आणि रेफरन्स '
      'तपासा. तुमचा एकूण खर्च बदललेला नाही.';
  String get whichOrder => 'हा कोणत्या ऑर्डरचा रिफंड आहे?';
  String get leaveOut => 'खर्चातून वजा करू नका';
  String takenOff(String category) => '$category मधल्या खर्चातून वजा केले.';
  String get isDuplicate => 'खर्चात आधीच धरलेल्या पेमेंटची ही दुसरी नोंद आहे.';
  String get isMerged => 'त्याच पेमेंटची ही आणखी एक नोंद आहे. खर्चात ते एकदाच धरले आहे.';
  String get isPending => 'पेमेंट पूर्ण झाल्याशिवाय खर्चात धरले जात नाही.';
  String get isFailed => 'पेमेंट अयशस्वी झाले, म्हणून खर्चात धरलेले नाही.';
  String get importedByYou => 'तुम्ही इंपोर्ट केलेले';
  String get oneOff => 'एकवेळची खरेदी';
  String get oneOffCostly =>
      'या खरेदीची रक्कम इथल्या नेहमीच्या किमतीच्या तिपटीपेक्षा जास्त होती, म्हणून ही खरेदी '
      'बचतीच्या टिप्समधून आपोआप वगळली आहे.';
  String get oneOffDurable =>
      'ही बराच काळ टिकणाऱ्या वस्तूची खरेदी वाटते, म्हणून ती बचतीच्या टिप्समधून आपोआप वगळली आहे.';
  String get oneOffChosen => 'ही खरेदी बचतीच्या टिप्समधून वगळायचे तुम्ही ठरवले.';
  String get oneOffNot => 'ही खरेदी बचतीच्या टिप्ससाठी धरता येते.';
  String get stillSpending => 'ती तरीही खर्चात धरली जाते.';
  String get oneOffOut => 'बचतीच्या टिप्समधून वगळली.';
  String get oneOffIn => 'आता बचतीच्या टिप्ससाठी धरता येते.';
  String get oneOrTwoExpenses => 'एक खर्च की दोन?';
  String get oneOrTwoRefunds => 'एक रिफंड की दोन?';
  String anotherRecord(String amount, String merchant, String day, String? time) =>
      'दुसऱ्या नोंदीत $merchant येथे $amount आहेत, $day${time == null ? '' : ', $time'}. तुम्ही '
      'ठरवेपर्यंत ही नोंद खर्चात धरली जात नाही.';
  String get markDuplicate => 'डुप्लिकेट आहे';
  String get leaveRecordOut => 'ही नोंद खर्चात धरू नका.';
  String get keepBothExpenses => 'दोन्ही खर्च ठेवा';
  String get keepBothRefunds => 'दोन्ही रिफंड ठेवा';
  String get refundNeedsPurchase => 'या रिफंडशी जुळणारी खरेदी अजून हवी आहे.';
  String get keepSeparate => 'हा वेगळा व्यवहार म्हणून ठेवा.';
  String weekTotal(String amount) => 'आठवड्याचा एकूण खर्च $amount';
  String savedWeekTotal(String amount) => 'सेव्ह झाले. आठवड्याचा एकूण खर्च $amount.';
  String get whatFor => 'हा खर्च कशासाठी होता?';
  String get alreadyCounted =>
      'हे “कॅटेगरी नाही” म्हणून तुमच्या एकूण खर्चात आधीच आहे. योग्य कॅटेगरी निवडा.';
  String get pickedByName => 'नावावरून याच फोनवर निवडली. चुकीची असेल तर बदला.';
  String get pickedByRule => 'तुम्ही लक्षात ठेवायला सांगितले होते, म्हणून निवडली.';
  String get chosenByYou => 'तुम्ही निवडली.';
  String always(String merchant) => '$merchant साठी नेहमी हीच कॅटेगरी वापरा';
  String get alwaysNote =>
      'त्यांच्या जुन्या आणि नव्या इतर पेमेंटनाही हीच कॅटेगरी लागते. तुम्ही स्वतः निवडलेली कॅटेगरी '
      'बदलत नाही. हे फक्त या फोनवर लक्षात राहते.';
  String get saveCategory => 'कॅटेगरी सेव्ह करा';
  String savedIn(String category) => '$category मध्ये सेव्ह झाले.';
  String filesWaiting(int count) => count == 1 ? '1 फाइल बाकी आहे' : '$count फाइल्स बाकी आहेत';
  String get filesWaitingNote =>
      'तुम्ही मंजुरी देईपर्यंत काहीही पाठवले जात नाही. त्या वाचायला द्या, किंवा माहिती स्वतः लिहा.';
  String checkEntries(int count) => count == 1 ? '1 नोंद तपासा' : '$count नोंदी तपासा';
  String afterRefund(String amount) => '$amount रिफंड वजा करून';

  String whatWas(String amount) => '$amount कशासाठी होते?';
  String get askPrivate => 'एका पेमेंटबद्दल तुमचे उत्तर हवे आहे';
  String get askType => 'लिहा';
  String askAlways(String category) => 'नेहमी $category';
  String get askUnsure =>
      'याच्याशी कोणतीही कॅटेगरी जुळली नाही. एक निवडा, किंवा सर्व पाहण्यासाठी टॅप करा.';
  String get askNotSaved => 'अजून सेव्ह झाले नाही. पूर्ण करण्यासाठी टॅप करा.';
  String get askWaiting => 'एक पेमेंट अलर्ट वाट पाहत आहे';
  String get askWaitingBody => 'ते सेव्ह करण्यासाठी PaisaPilot उघडा.';
  String get amountHidden => 'रक्कम लपवली आहे';
  String asideThisWeek(String amount) => 'या आठवड्यात $amount बाजूला ठेवले';
  String get widgetNoGoal => 'PaisaPilot मध्ये लक्ष्य ठरवा';
}
