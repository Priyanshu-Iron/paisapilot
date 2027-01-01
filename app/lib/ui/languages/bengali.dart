// ignore_for_file: annotate_overrides
import '../../domain/calendar.dart';
import '../../domain/entry.dart';
import '../../domain/setup.dart';
import 'safety_in_english.dart';

/// No Bengali reader has checked this yet. Names of months and days are from CLDR.
class Bengali extends SafetyInEnglish {
  const Bengali();

  AppLanguage get language => AppLanguage.bengali;
  DateNames get dates => const DateNames(
    months: [
      'জানুয়ারি',
      'ফেব্রুয়ারি',
      'মার্চ',
      'এপ্রিল',
      'মে',
      'জুন',
      'জুলাই',
      'আগস্ট',
      'সেপ্টেম্বর',
      'অক্টোবর',
      'নভেম্বর',
      'ডিসেম্বর',
    ],
    short: [
      'জানু',
      'ফেব',
      'মার্চ',
      'এপ্রিল',
      'মে',
      'জুন',
      'জুলাই',
      'আগস্ট',
      'সেপ্ট',
      'অক্টো',
      'নভেম্বর',
      'ডিসে',
    ],
    weekdays: ['সোম', 'মঙ্গল', 'বুধ', 'বৃহস্পতি', 'শুক্র', 'শনি', 'রবি'],
  );

  String get conflictSummary => 'তথ্য মিলছে না, খরচে ধরা হয়নি';
  String get shakySummary => 'পরিষ্কার পড়া যায়নি, এখনও মোট খরচে ধরা হয়নি';
  String get shakyTitle => 'আমরা কি ঠিক বুঝেছি?';
  String get shakyHelp =>
      'এর কিছু অংশ পরিষ্কার ছিল না, তাই এটা মোট খরচে ধরা হয়নি। টাকার অঙ্ক আর দিন দেখে নিন।';
  String get shakyRight => 'হ্যাঁ, যোগ করুন';
  String get shakyFix => 'বদলান';
  String get shakyRemove => 'মুছে দিন';
  String get unclearType => 'ধরন বেছে নিন, খরচে ধরা হয়নি';
  String get transaction => 'লেনদেন';
  String get partyUnknown => 'নাম পাওয়া যায়নি';
  String get chooseType => 'কী হয়েছিল?';
  String get changeType => 'লেনদেনের ধরন বদলান';
  String get typeHelp => 'আপনার পেমেন্ট অ্যাপে দেখে নিন। শুধু কেনাকাটাই খরচে যোগ হয়।';
  String get conflictHelp =>
      'তথ্য মিলছে না। পেমেন্ট অ্যাপে টাকার অঙ্ক আর রেফারেন্স দেখে নিন। যেটা নিশ্চিত জানেন, শুধু '
      'সেটাই বেছে নিন।';
  String get receivedMoney => 'টাকা এসেছে';
  String get transferMoney => 'টাকা পাঠানো বা ধার শোধ';
  String get purchase => 'কেনাকাটা';
  String get outgoing => 'টাকা গেছে';
  String get refundType => 'রিফান্ড';
  String get notSpent => 'খরচে ধরা হয়নি';
  String get gotMoney => 'আমি টাকা পেয়েছি';
  String get sentMoney => 'টাকা পাঠিয়েছি বা ধার শোধ করেছি (খরচ নয়)';
  String get bought => 'আমি কেনাকাটা করেছি';
  String get wentThrough => 'পেমেন্ট কি সফল হয়েছে?';
  String get checkStatus => 'আপনার পেমেন্ট অ্যাপে স্ট্যাটাস দেখে নিন।';
  String get succeeded => 'হ্যাঁ, সফল হয়েছে';
  String get didFail => 'পেমেন্ট ব্যর্থ হয়েছে';
  String get later => 'পরে সিদ্ধান্ত নিন';
  String get typeSaved => 'সেভ হয়েছে। আপনার মোট খরচ আপডেট হয়ে গেছে।';
  String get paymentRef => 'রেফারেন্স';
  String get fromAlert => 'পেমেন্ট অ্যালার্ট থেকে';
  String get fromScreenshot => 'স্ক্রিনশট থেকে পড়া';
  String get fromVoice => 'মুখে বলা হিসাব থেকে';
  String get fromStatement => 'স্টেটমেন্ট থেকে পড়া';
  String get fromMessage => 'মেসেজ থেকে পড়া';
  String reportedBy(String name) => '$name জানিয়েছে';
  String get edit => 'এডিট করুন';
  String get recordedAs => 'রেকর্ডে নাম:';
  String get back => 'ফিরে যান';
  String get saveFailed =>
      'এই ফোনে সেভ করা যায়নি, তাই কিছুই বদলায়নি। স্টোরেজ দেখে আবার চেষ্টা করুন।';
  String get undo => 'আগের অবস্থায় ফিরুন';
  String get retry => 'আবার চেষ্টা করুন';
  String get invalidGoal =>
      'সেভ করা লক্ষ্যটা পড়া যায়নি। এর জায়গায় নতুন লক্ষ্য ঠিক করুন। আপনার এন্ট্রিগুলো যেমন ছিল '
      'তেমনই আছে।';
  String get cancel => 'বাতিল করুন';
  String get chooseLanguage => 'ভাষা বেছে নিন';
  String get languageCoverage =>
      'রোজকার স্ক্রিনগুলো বাংলায় আছে: আজ, লেনদেন, বিশ্লেষণ, খরচের ফর্ম আর লক্ষ্য। সঞ্চয়, ফাইল '
      'পড়া, Sarvam আর সেটিংস এখনও ইংরেজিতে আছে। অ্যাক্সেস, আপনার Sarvam চাবি আর ডেটা মুছে ফেলা '
      'নিয়ে মেসেজগুলোও ইংরেজিতে। বাংলা পড়েন এমন কেউ এখনও এই লেখাগুলো যাচাই করেননি।';
  String step(int number, int total) => 'ধাপ $number/$total';
  String get welcomeFirst => 'আপনার হিসাব';
  String get welcomeSecond => 'আপনার কাছেই।';
  String get welcomeBody =>
      'টাকা কোথায় যাচ্ছে দেখুন, কিছু পরিষ্কার না হলে যাচাই করুন, এবং কতটা জমাতে পারেন তার '
      'প্ল্যান করুন।';
  String get sampleLedger => 'নমুনা হিসাব';
  String get sampleDate => '22 নভেম্বর';
  String get sampleTotal => 'সেদিনের খরচ';
  String get sampleNote => 'এটা বানানো উদাহরণ। আপনার নিজের হিসাব শুরুতে খালি থাকবে।';
  String get localTitle => 'আপনার হিসাব এনক্রিপ্ট করা থাকে';
  String get localBody =>
      'হিসাব এখানেই এনক্রিপ্ট করা থাকে। কোনও অ্যাকাউন্ট, ব্যাঙ্ক লগইন বা ট্র্যাকিং নেই। আমাদের '
      'কাছে এর কপি নেই, তাই ফোন হারালে আমরা এটা ফিরিয়ে দিতে পারব না।';
  String get offlineTitle => 'ইন্টারনেট ছাড়াই চলে';
  String get offlineBody => 'খরচ যোগ করতে বা মোট হিসাব করতে কখনও ইন্টারনেট লাগে না।';
  String get approvalTitle => 'অ্যাসিস্ট্যান্টের প্রতিটা মেসেজে আপনার অনুমতি লাগে';
  String get approvalBody =>
      'Sarvam অ্যাসিস্ট্যান্ট ঐচ্ছিক, এখন বন্ধ আছে। চালু করলেও প্রতিটা মেসেজ, স্ক্রিনশট বা '
      'রেকর্ডিং আপনি দেখে “Send once” চাপলে তবেই পাঠানো হয়।';
  String get getStarted => 'শুরু করুন';
  String get captureTitle => 'খরচ কীভাবে যোগ করবেন?';
  String get captureBody => 'এখানে যা-ই বাছুন, নিজে লিখে খরচ সব সময়ই যোগ করতে পারবেন।';
  String get manualTitle => 'নিজে লিখুন';
  String get manualBody => 'টাকার অঙ্ক আর দোকানের নাম লিখুন। কোনও অনুমতি লাগে না।';
  String get manualApps =>
      '“পেমেন্টের মাধ্যম” তালিকায় এই ফোনে পাওয়া UPI অ্যাপগুলো থাকে। UPI লিংক খোলে এমন ব্যাঙ্কের '
      'অ্যাপও থাকে।';
  String get useManual => 'নিজে লিখে যোগ করুন';
  String get manualOnly =>
      'খরচ আপনাকে নিজে যোগ করতে হবে। iPhone কোনও অ্যাপকে অন্য অ্যাপের অ্যালার্ট পড়তে দেয় না, '
      'তাই PaisaPilot নিজে থেকে পেমেন্ট যোগ করতে পারে না।';
  String get optional => 'ঐচ্ছিক';
  String get changeLater => 'সেটিংসে গিয়ে এটা যেকোনও সময় বদলাতে পারেন।';
  String get continueWithAlerts => 'এগিয়ে যান';
  String get continueManually => 'নিজে লিখে এগিয়ে যান';
  String get setGoal => 'সঞ্চয়ের লক্ষ্য ঠিক করুন';
  String get goalOffer => 'ঐচ্ছিক। একটা লক্ষ্য চোখের সামনে রাখুন।';
  String get goalBody =>
      'এটা ঐচ্ছিক। PaisaPilot লক্ষ্যটা “আজ” স্ক্রিনে দেখায়। এই অ্যাপ আপনার টাকা কোথাও পাঠায় না। আপনি যতটা আলাদা রেখেছেন বলে জানান, শুধু সেটাই গোনা হয়।';
  String get goalName => 'কীসের জন্য টাকা জমাচ্ছেন?';
  String get goalNameError => 'ছোট একটা নাম লিখুন';
  String get goalAmount => 'লক্ষ্য (টাকায়)';
  String get goalAmountError => '12000-এর মতো অঙ্ক লিখুন, ₹1 কোটি পর্যন্ত';
  String get saveGoal => 'লক্ষ্য সেভ করুন';
  String get skipGoal => 'এখন থাক';
  String get editGoal => 'আপনার সঞ্চয়ের লক্ষ্য';
  String get removeGoal => 'লক্ষ্য মুছে দিন';
  String get goalSaved => 'লক্ষ্য সেভ হয়েছে।';
  String get goalRemoved => 'লক্ষ্য মুছে দেওয়া হয়েছে।';
  String goalTarget(String amount) => 'লক্ষ্য $amount। এখনও কিছু আলাদা রাখা হয়নি।';
  String goalProgress(String saved, String target) => '$target-এর মধ্যে $saved আলাদা রাখা হয়েছে';
  String goalReached(String saved, String target) =>
      'লক্ষ্য পূরণ হয়েছে: $target-এর মধ্যে $saved আলাদা রাখা হয়েছে';
  String get asideAmount => 'কত টাকা আলাদা রেখেছেন';
  String get addAside => 'লক্ষ্যে যোগ করুন';
  String asideAdded(String amount) => 'লক্ষ্যে $amount যোগ হয়েছে।';
  String takeBackAside(String amount, String date) => '$date-এর $amount সরিয়ে দিন';
  String get takeOutAside => 'কিছু টাকা তুলে নিয়েছি';
  String asideTakenOut(String amount) => 'লক্ষ্য থেকে $amount কমানো হয়েছে।';
  String asideTooMuch(String amount) => 'লক্ষ্যে এত টাকা রাখা নেই। এখন আছে $amount।';
  String asideTakenBack(String amount) => '$amount সরানো হয়েছে।';
  String get alertStalled =>
      'একটা অ্যালার্ট সেভ করা যায়নি। স্টোরেজ দেখুন আর বাদ পড়া পেমেন্ট নিজে যোগ করুন।';
  String get alertsUnsaved =>
      'কিছু অ্যালার্ট এখনও সেভ হয়নি। অল্প সময়ের জন্য আবার চেষ্টা করা হচ্ছে।';
  String get coverageTitle => 'আজ রেকর্ড হয়েছে';
  String get coverageNone => 'আজ এখনও কোনও পেমেন্ট রেকর্ড হয়নি।';
  String get coverageHeld => 'যাচাইয়ের অপেক্ষায়';
  String get checkBalance => 'ব্যাঙ্ক ব্যালেন্স মেলান';
  String get balanceLeavesOut =>
      'নগদ আর কার্ডের পেমেন্ট এতে নেই, আর নিজে থেকে কিছু যোগ করা হয় না।';
  String get balanceDetail =>
      'আপনার ব্যাঙ্ক এখন যে ব্যালেন্স দেখাচ্ছে, সেটা লিখুন। PaisaPilot সেটা আগের ব্যালেন্সের '
      'সঙ্গে মিলিয়ে দেখে। এটা এই ডিভাইসেই থাকে।';
  String get balanceNow => 'এখনকার ব্যালেন্স';
  String get balanceUnclear => '12,450-এর মতো অঙ্ক লিখুন';
  String get balanceSay => 'মুখে বলুন';
  String get balanceSave => 'ব্যালেন্স সেভ করুন';
  String get balancesForget => 'ব্যালেন্স মুছে দিন';
  String get balancesForgotten => 'ব্যালেন্স মুছে দেওয়া হয়েছে।';
  String coverageTally(int count, String total) =>
      '$count'
      'টি পেমেন্ট · $total';
  String balanceFirst(String balance) =>
      'ব্যালেন্স লিখে রাখা হয়েছে: $balance। পরে আবার মেলালে বোঝা যাবে কী বাদ পড়েছে।';
  String balanceGap(String amount, String since) => '$since থেকে হিসাব মিলছে না: $amount';
  String balanceMore(String amount, String since) =>
      '$since থেকে যা রেকর্ড হয়েছে, তার চেয়ে $amount বেশি এসেছে';
  String balanceFits(String since) => '$since থেকে সব হিসাব মিলে গেছে';
  String sourceName(EntrySource source) => switch (source) {
    EntrySource.alert => 'পেমেন্ট অ্যালার্ট',
    EntrySource.screenshot => 'স্ক্রিনশট',
    EntrySource.voice => 'মুখে বলা',
    EntrySource.manual => 'আপনার যোগ করা',
    EntrySource.statement => 'স্টেটমেন্ট',
    EntrySource.message => 'মেসেজ',
    EntrySource.import => 'ইমপোর্ট করা',
  };
  String get alertsNotRunning => 'পেমেন্ট অ্যালার্ট বন্ধ আছে। বাদ পড়া পেমেন্ট নিজে যোগ করুন।';
  String lastAlert(String when) => 'শেষ পেমেন্ট অ্যালার্ট রেকর্ড হয়েছে: $when।';
  String unreadAlerts(int count) => count == 1
      ? '1টি পেমেন্ট অ্যালার্ট পড়া যায়নি। সেটা নিজে যোগ করুন।'
      : '$count'
            'টি পেমেন্ট অ্যালার্ট পড়া যায়নি। সেগুলো নিজে যোগ করুন।';
  String droppedAlerts(int count) =>
      '$count'
      'টি অ্যালার্ট বাদ পড়েছে। কোনও পেমেন্ট বাদ গেছে কি না দেখে নিন।';
  String get today => 'আজ';
  String get transactions => 'লেনদেন';
  String get save => 'সঞ্চয়';
  String get settings => 'সেটিংস';
  String get recordedSpend => 'রেকর্ড করা খরচ';
  String get week => 'সপ্তাহ';
  String get month => 'মাস';
  String get addExpense => 'খরচ যোগ করুন';
  String get addScreenshot => 'স্ক্রিনশট থেকে যোগ করুন';
  String get addFile => 'PDF, CSV বা Excel থেকে যোগ করুন';
  String get addMessage => 'মেসেজ থেকে যোগ করুন';
  String get addVoice => 'মুখে বলে যোগ করুন';
  String get emptyTitle => 'এখনও কোনও খরচ রেকর্ড হয়নি';
  String get emptyBody =>
      'প্রথম খরচটা যোগ করুন, ₹20 দামের চা হলেও চলবে। আপনার সপ্তাহ এখান থেকেই শুরু।';
  String get recent => 'সাম্প্রতিক লেনদেন';
  String get viewAll => 'সব দেখুন';
  String get insights => 'বিশ্লেষণ';
  String get insightsEmptyTitle => 'টাকা কোথায় যাচ্ছে দেখুন';
  String get insightsEmptyBody =>
      'একটা খরচ বা ব্যাঙ্ক স্টেটমেন্ট যোগ করুন। তারপর এখানে পেমেন্ট অ্যাপ, ক্যাটাগরি আর সময় '
      'অনুযায়ী আপনার খরচ দেখা যাবে।';
  String get nothingInPeriod => 'এই সময়ে কোনও খরচ রেকর্ড হয়নি।';
  String get askMoney => 'আপনার খরচকে জিজ্ঞাসা করুন';
  String get askMoneyDetail =>
      'কোথা থেকে শুরু করবেন, কী বেড়েছে আর কী বারবার হচ্ছে। এই পেজটা ইংরেজিতে।';
  String get earlierPeriod => 'আগের সময়';
  String get laterPeriod => 'পরের সময়';
  String get byApp => 'পেমেন্ট অ্যাপ অনুযায়ী';
  String get byCategory => 'ক্যাটাগরি অনুযায়ী';
  String get topPlaces => 'সবচেয়ে বেশি কোথায় গেছে';
  String get notKnown => 'জানা নেই';
  String get nameTheApp =>
      'কোন অ্যাপ দিয়ে টাকা দিয়েছেন, স্টেটমেন্টে তা প্রায়ই লেখা থাকে না। সেটা যোগ করতে “জানা '
      'নেই” চাপুন, একটা পেমেন্ট খুলুন, তারপর “এডিট করুন” চাপুন। একই ফাইলের সব পেমেন্টের জন্য '
      '“পেমেন্টের মাধ্যম” একবারেই বেছে নিতে পারেন।';
  String get workedOutHere => 'PaisaPilot-এ যা রেকর্ড হয়েছে, তা থেকে এই ডিভাইসেই হিসাব করা।';
  String soFar(String period) => '$period, এখন পর্যন্ত';
  String payments(int count) =>
      '$count'
      'টি পেমেন্ট';
  String comparedWith(String amount, int way, String before, {required bool sameDays}) {
    final when = sameDays ? '$before-এর একই দিনগুলোর' : '$before-এর';
    return way == 0 ? '$when সমান' : '$when চেয়ে $amount ${way > 0 ? 'বেশি' : 'কম'}';
  }

  String get howTotal => 'এই মোট কীভাবে হিসাব হয়েছে';
  String get notInTotal => 'যা এই মোটে ধরা হয়নি';
  String smallRepeats(String shop, int count, String limit, String amount) =>
      '$shop: $limit বা তার কম টাকার $count'
      'টি পেমেন্ট, মোট $amount।';
  String grewMost(String category, String amount) => 'সবচেয়ে বেশি বেড়েছে $category, $amount।';
  String waitingNotCounted(int count) =>
      '$count'
      'টি এন্ট্রি যাচাইয়ের অপেক্ষায় আছে, মোট খরচে ধরা হয়নি।';
  List<String> get categories => const [
    'খাবার',
    'যাতায়াত',
    'মুদিখানা',
    'শপিং',
    'বিল',
    'স্বাস্থ্য',
    'পড়াশোনা',
    'বিনোদন',
    'অন্যান্য',
    'ক্যাটাগরি নেই',
  ];
  String get otherUpi => 'অন্য UPI';
  String get card => 'কার্ড';
  String get cash => 'নগদ';
  String get bankTransfer => 'ব্যাঙ্ক ট্রান্সফার';
  String get otherWay => 'অন্যান্য';
  String get unknownWay => 'জানা নেই';
  String get paidViaLabel => 'পেমেন্টের মাধ্যম';
  String get anotherApp => 'অন্য অ্যাপ';
  String get newExpense => 'নতুন খরচ';
  String get amountInRupees => 'টাকার অঙ্ক';
  String get amountError => '250 বা 99.50-এর মতো অঙ্ক লিখুন';
  String get whereSpent => 'কোথায় খরচ করেছেন?';
  String get whereError => 'দোকানের নাম বা কোনও নোট লিখুন';
  String get category => 'ক্যাটাগরি';
  String get saveExpense => 'খরচ সেভ করুন';
  String added(String amount) => '$amount যোগ হয়েছে।';
  String optionalLabel(String label) => '$label (ঐচ্ছিক)';
  String get editTitle => 'লেনদেন এডিট করুন';
  String get name => 'নাম';
  String get nameError => 'নাম লিখুন';
  String alsoForOthers(int count) =>
      'এর সঙ্গে যোগ হওয়া বাকি $count'
      'টি পেমেন্টেও এটাই দিন';
  String get alsoForOthersNote => 'শুধু সেগুলোতে, যেখানে পেমেন্টের মাধ্যম লেখা নেই।';
  String get fixedByAlert =>
      'টাকার অঙ্ক আর দিন পেমেন্ট অ্যালার্ট থেকে এসেছে, তাই এগুলো বদলানো যাবে না।';
  String get fixedByRecords =>
      'টাকার অঙ্ক আর দিন একাধিক রেকর্ড থেকে এসেছে, তাই এগুলো বদলানো যাবে না।';
  String get saveChanges => 'পরিবর্তন সেভ করুন';
  String get review => 'যাচাই';
  String get nothingToCheck => 'যাচাই করার কিছু নেই';
  String get allIncluded => 'আমরা যত পেমেন্ট পড়তে পেরেছি, সবই আপনার মোট খরচে ধরা আছে।';
  String get onlyYou => 'এগুলো শুধু আপনিই বলতে পারবেন। চাইলে যেকোনওটা পরের জন্য রেখে দিন।';
  String get searchHint => 'দোকান বা টাকার অঙ্ক খুঁজুন';
  String get all => 'সব';
  String get expenses => 'খরচ';
  String get refunds => 'রিফান্ড';
  String get noMatches => 'এমন কোনও লেনদেন পাওয়া যায়নি';
  String get clearSearch => 'সার্চ আর ফিল্টার সরান';
  String get whenPaid => 'তারিখ';
  String get chooseDates => 'তারিখ বাছুন';
  String get resetFilters => 'ফিল্টার সরান';
  String cameBack(String amount) =>
      '$amount অন্য পেমেন্টের জন্য ফেরত এসেছে, তাই এই অংশগুলোর যোগফল মোটের চেয়ে বেশি।';
  String spent(String amount) => '$amount খরচ';
  String get recorded => 'রেকর্ড হয়েছে';
  String get samePayment => 'একই পেমেন্ট';
  String get duplicate => 'ডুপ্লিকেট';
  String get pending => 'পেন্ডিং';
  String get failed => 'ব্যর্থ';
  String get needsCategory => 'খরচে ধরা হয়েছে, ক্যাটাগরি বাছতে হবে';
  String get maybeDuplicate => 'হয়তো ডুপ্লিকেট, মোট খরচে ধরা হয়নি';
  String get maybeFailed => 'হয়তো সফল হয়নি, মোট খরচে ধরা হয়নি';
  String get refundAlone => 'রিফান্ডের কেনাকাটা পাওয়া যায়নি, মোট খরচে ধরা হয়নি';
  String get entryRemoved => 'এই এন্ট্রিটা মুছে দেওয়া হয়েছে।';
  @override
  String get notTransaction => 'এটা কোনো লেনদেন নয়';
  @override
  String newIn(String version) => 'v$version-এ নতুন';
  @override
  String get newShops =>
      'ব্যাঙ্ক ডেবিটে গ্যারেজ, ওষুধের দোকান বা মুদির দোকানের মতো কোনও ব্যবসার স্পষ্ট নাম থাকলে, সেটি এখন না জিজ্ঞেস করেই খরচে যোগ হয়। কোনও ব্যক্তির নামে ডেবিট হলে এখনও জিজ্ঞেস করা হয়। তাই আগের মোট বাড়তে পারে।';
  @override
  String get newRefunds =>
      'রিফান্ড এখন তার কেনাকাটার সঙ্গে মেলানো হয়, আর একই পেমেন্টের খবর দু’বার এলে সেটি একবারই গোনা হয়। যে দিন খরচের চেয়ে রিফান্ড বেশি, সে দিনের মোট মাইনাসে দেখায়। তাই আগের মোট কমতে পারে।';
  @override
  String get newMissing =>
      'ব্যাঙ্ক স্টেটমেন্ট খোলার পর এখন গত 7 বা 30 দিনের সেই পেমেন্টগুলি খুঁজতে পারেন, যেগুলি আপনার হিসাবে নেই। কোনগুলি যোগ হবে তা আপনিই বেছে নেন, আর যা যোগ করেছেন তা একবারেই ফিরিয়ে নেওয়া যায়।';
  @override
  String get newPlace =>
      'যে পেমেন্ট নিজে থেকে পড়া হয়েছে, সেটি কোথায় খরচ করেছেন তা এখন লিখতে পারেন। না লিখলেও চলে। পরের বার একই নাম আবার দেখানো হয়।';
  @override
  String get newFood =>
      'আরও খাবারের জায়গা এখন নিজে থেকেই ক্যাটাগরি পায়। কোনও দোকানের জন্য সব সময় একই ক্যাটাগরি বেছে থাকলে, তার ব্যাঙ্ক ডেবিট এখন না জিজ্ঞেস করেই যোগ হয়। তাই আগের মোট বাড়তে পারে।';
  @override
  String get newAdverts =>
      'PaisaPilot এখন আর ভাউচার ও পুরস্কারের বিজ্ঞাপনকে পেমেন্ট বলে ভুল করে না।';
  @override
  String get newDiscard =>
      'যাচাইয়ের কোনো অ্যালার্ট যদি আসলে পেমেন্টই না হয়, সেটা খুলে “$notTransaction” চাপুন। পরে ফেরানোও যায়।';
  @override
  String get newOpening =>
      'অ্যাপ খোলার সময় এখন প্রায় এক সেকেন্ড পুরো স্ক্রিনে লোগো দেখা যায়। ফোনে অ্যানিমেশন বন্ধ থাকলে অ্যাপ সরাসরি খোলে।';
  @override
  String get gotIt => 'বুঝেছি';
  String get inEnglish => 'এই পাতাটি ইংরেজিতে আছে।';
  String get newPrivacy =>
      'সেটিংসে এখন একটি প্রাইভেসি পলিসি আছে। অ্যাপ কী পড়ে, কী রাখে আর কী পাঠায়, তা সেখানে লেখা আছে। ইন্টারনেট ছাড়াও পড়া যায়।';
  String get refundTitle => 'এই রিফান্ডের কেনাকাটা পাওয়া যায়নি';
  String get refundDetail =>
      'এটা আগের কোন কেনাকাটার রিফান্ড, আমরা তা নিশ্চিত করতে পারিনি। কেনাকাটা আর রেফারেন্স দেখে '
      'নিন। আপনার মোট খরচ বদলায়নি।';
  String get whichOrder => 'এটা কোন অর্ডারের রিফান্ড?';
  String get leaveOut => 'মোট খরচে ধরবেন না';
  String takenOff(String category) => '$category ক্যাটাগরির খরচ থেকে বাদ দেওয়া হয়েছে।';
  String get isDuplicate => 'আগেই মোট খরচে ধরা হয়েছে এমন একটা পেমেন্টের দ্বিতীয় রেকর্ড।';
  String get isMerged => 'একই পেমেন্টের আরেকটা রেকর্ড। পেমেন্টটা একবারই মোট খরচে ধরা হয়েছে।';
  String get isPending => 'পেমেন্ট সফল না হলে এটা মোট খরচে ধরা হবে না।';
  String get isFailed => 'পেমেন্ট ব্যর্থ হয়েছে, তাই মোট খরচে ধরা হয়নি।';
  String get importedByYou => 'আপনি ইমপোর্ট করেছেন';
  String get oneOff => 'একবারের কেনাকাটা';
  String get oneOffCostly =>
      'এখানকার সাধারণ দামের তিন গুণেরও বেশি খরচ হয়েছে, তাই এটা সঞ্চয়ের পরামর্শ থেকে নিজে থেকেই '
      'বাদ রাখা হয়েছে।';
  String get oneOffDurable =>
      'মনে হচ্ছে এটা অনেক দিন চলার মতো জিনিস, তাই এটা সঞ্চয়ের পরামর্শ থেকে নিজে থেকেই বাদ রাখা '
      'হয়েছে।';
  String get oneOffChosen => 'আপনি এই কেনাকাটা সঞ্চয়ের পরামর্শ থেকে বাদ রেখেছেন।';
  String get oneOffNot => 'এই কেনাকাটা সঞ্চয়ের পরামর্শে ধরা হতে পারে।';
  String get stillSpending => 'এটা খরচে ধরাই থাকবে।';
  String get oneOffOut => 'সঞ্চয়ের পরামর্শ থেকে বাদ রাখা হয়েছে।';
  String get oneOffIn => 'এখন সঞ্চয়ের পরামর্শে ধরা হতে পারে।';
  String get oneOrTwoExpenses => 'একটা খরচ, না দুটো?';
  String get oneOrTwoRefunds => 'একটা রিফান্ড, না দুটো?';
  String anotherRecord(String amount, String merchant, String day, String? time) =>
      'আরেকটা রেকর্ডে আছে: $merchant, $amount, $day${time == null ? '' : ', $time'}। আপনি না '
      'জানানো পর্যন্ত এই এন্ট্রিটা মোট খরচে ধরা হবে না।';
  String get markDuplicate => 'ডুপ্লিকেট বলে চিহ্নিত করুন';
  String get leaveRecordOut => 'এই রেকর্ডটা মোট খরচে ধরা হবে না।';
  String get keepBothExpenses => 'দুটো খরচই রাখুন';
  String get keepBothRefunds => 'দুটো রিফান্ডই রাখুন';
  String get refundNeedsPurchase => 'এই রিফান্ডের কেনাকাটা এখনও পাওয়া যায়নি।';
  String get keepSeparate => 'এটা আলাদা লেনদেন হিসেবে রাখুন।';
  String weekTotal(String amount) => 'সপ্তাহের মোট $amount';
  String savedWeekTotal(String amount) => 'সেভ হয়েছে। সপ্তাহের মোট $amount।';
  String get whatFor => 'এটা কীসের খরচ?';
  String get alreadyCounted =>
      'এটা “ক্যাটাগরি নেই” হিসেবে আগেই মোট খরচে ধরা আছে। ঠিক ক্যাটাগরিটা বেছে নিন।';
  String get pickedByName => 'নাম দেখে এই ফোনেই বাছা হয়েছে। ভুল হলে বদলে দিন।';
  String get pickedByRule => 'আপনি মনে রাখতে বলেছিলেন, তাই এটা বাছা হয়েছে।';
  String get chosenByYou => 'আপনি বেছেছেন।';
  String always(String merchant) => '$merchant হলে সব সময় এই ক্যাটাগরি দিন';
  String get alwaysNote =>
      'এদের বাকি সব পেমেন্টেও, পুরনো হোক বা নতুন, এই ক্যাটাগরি বসবে। তবে যেগুলোর ক্যাটাগরি আপনি '
      'নিজে বেছেছেন, সেগুলো বদলাবে না। এটা শুধু এই ফোনেই মনে রাখা হয়।';
  String get saveCategory => 'ক্যাটাগরি সেভ করুন';
  String savedIn(String category) => '$category ক্যাটাগরিতে সেভ হয়েছে।';
  String filesWaiting(int count) =>
      '$count'
      'টি ফাইল অপেক্ষায় আছে';
  String get filesWaitingNote =>
      'আপনি অনুমতি না দেওয়া পর্যন্ত কিছুই পাঠানো হয় না। এগুলো পড়িয়ে নিন, বা নিজে লিখুন।';
  String checkEntries(int count) =>
      '$count'
      'টি এন্ট্রি যাচাই করুন';
  String afterRefund(String amount) => '$amount রিফান্ড বাদ দিয়ে';

  String whatWas(String amount) => '$amount কিসের জন্য ছিল?';
  String get askPrivate => 'একটি পেমেন্ট নিয়ে আপনার উত্তর দরকার';
  String get askType => 'লিখুন';
  String askAlways(String category) => 'সবসময় $category';
  String get askUnsure => 'এর সঙ্গে কোনো ক্যাটেগরি মেলেনি। একটি বেছে নিন, বা সব দেখতে ট্যাপ করুন।';
  String get askNotSaved => 'এখনও সেভ হয়নি। শেষ করতে ট্যাপ করুন।';
  String get askWaiting => 'একটি পেমেন্ট অ্যালার্ট অপেক্ষায় আছে';
  String get askWaitingBody => 'এটি সেভ করতে PaisaPilot খুলুন।';
  String get amountHidden => 'পরিমাণ লুকানো';
  String asideThisWeek(String amount) => 'এই সপ্তাহে $amount আলাদা রাখা হয়েছে';
  String get widgetNoGoal => 'PaisaPilot-এ একটি লক্ষ্য ঠিক করুন';
}
