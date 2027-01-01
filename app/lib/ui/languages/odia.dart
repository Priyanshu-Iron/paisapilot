// ignore_for_file: annotate_overrides
import '../../domain/calendar.dart';
import '../../domain/entry.dart';
import '../../domain/setup.dart';
import 'safety_in_english.dart';

/// No Odia reader has checked this yet. Names of months and days are from CLDR.
class Odia extends SafetyInEnglish {
  const Odia();

  AppLanguage get language => AppLanguage.odia;
  DateNames get dates => const DateNames(
    months: [
      'ଜାନୁଆରୀ',
      'ଫେବୃଆରୀ',
      'ମାର୍ଚ୍ଚ',
      'ଅପ୍ରେଲ',
      'ମଇ',
      'ଜୁନ',
      'ଜୁଲାଇ',
      'ଅଗଷ୍ଟ',
      'ସେପ୍ଟେମ୍ବର',
      'ଅକ୍ଟୋବର',
      'ନଭେମ୍ବର',
      'ଡିସେମ୍ବର',
    ],
    short: [
      'ଜାନୁଆରୀ',
      'ଫେବୃଆରୀ',
      'ମାର୍ଚ୍ଚ',
      'ଅପ୍ରେଲ',
      'ମଇ',
      'ଜୁନ',
      'ଜୁଲାଇ',
      'ଅଗଷ୍ଟ',
      'ସେପ୍ଟେମ୍ବର',
      'ଅକ୍ଟୋବର',
      'ନଭେମ୍ବର',
      'ଡିସେମ୍ବର',
    ],
    weekdays: ['ସୋମ', 'ମଙ୍ଗଳ', 'ବୁଧ', 'ଗୁରୁ', 'ଶୁକ୍ର', 'ଶନି', 'ରବି'],
  );

  String get conflictSummary => 'ତଥ୍ୟ ମେଳ ଖାଉନାହିଁ, ଖର୍ଚ୍ଚରେ ଧରାଯାଇନାହିଁ';
  String get shakySummary => 'ସ୍ପଷ୍ଟ ପଢ଼ି ହେଲା ନାହିଁ, ଏପର୍ଯ୍ୟନ୍ତ ମୋଟ ଖର୍ଚ୍ଚରେ ଧରାଯାଇନାହିଁ';
  String get shakyTitle => 'ଆମେ ଠିକ୍ ବୁଝିଛୁ କି?';
  String get shakyHelp =>
      'ଏହାର କିଛି ଅଂଶ ସ୍ପଷ୍ଟ ନଥିଲା, ତେଣୁ ଏହା ମୋଟ ଖର୍ଚ୍ଚରେ ଧରାଯାଇନାହିଁ। ଟଙ୍କା ପରିମାଣ ଓ ଦିନ '
      'ଦେଖିନିଅନ୍ତୁ।';
  String get shakyRight => 'ହଁ, ଯୋଡ଼ନ୍ତୁ';
  String get shakyFix => 'ବଦଳାନ୍ତୁ';
  String get shakyRemove => 'ହଟାନ୍ତୁ';
  String get unclearType => 'ପ୍ରକାର ବାଛନ୍ତୁ, ଖର୍ଚ୍ଚରେ ଧରାଯାଇନାହିଁ';
  String get transaction => 'ଟ୍ରାଞ୍ଜାକସନ';
  String get partyUnknown => 'ନାମ ମିଳିଲା ନାହିଁ';
  String get chooseType => 'କ’ଣ ହୋଇଥିଲା?';
  String get changeType => 'ଟ୍ରାଞ୍ଜାକସନର ପ୍ରକାର ବଦଳାନ୍ତୁ';
  String get typeHelp => 'ନିଜ ପେମେଣ୍ଟ ଆପ୍‌ରେ ଦେଖନ୍ତୁ। କେବଳ କିଣାକିଣି ଖର୍ଚ୍ଚରେ ଯୋଡ଼ାଯାଏ।';
  String get conflictHelp =>
      'ତଥ୍ୟ ମେଳ ଖାଉନାହିଁ। ପେମେଣ୍ଟ ଆପ୍‌ରେ ଟଙ୍କା ପରିମାଣ ଓ ରେଫରେନ୍ସ ଦେଖନ୍ତୁ। ଯାହା ଆପଣ ନିଶ୍ଚିତ '
      'ଜାଣନ୍ତି, କେବଳ ତାହା ବାଛନ୍ତୁ।';
  String get receivedMoney => 'ଟଙ୍କା ଆସିଛି';
  String get transferMoney => 'ଟଙ୍କା ପଠାଇବା ବା ଧାର ଶୁଝିବା';
  String get purchase => 'କିଣାକିଣି';
  String get outgoing => 'ଟଙ୍କା ଯାଇଛି';
  String get refundType => 'ରିଫଣ୍ଡ';
  String get notSpent => 'ଖର୍ଚ୍ଚରେ ଧରାଯାଇନାହିଁ';
  String get gotMoney => 'ମୋତେ ଟଙ୍କା ମିଳିଛି';
  String get sentMoney => 'ଟଙ୍କା ପଠାଇଛି ବା ଧାର ଶୁଝିଛି (ଖର୍ଚ୍ଚ ନୁହେଁ)';
  String get bought => 'ମୁଁ କିଣାକିଣି କରିଛି';
  String get wentThrough => 'ପେମେଣ୍ଟ ସଫଳ ହୋଇଛି କି?';
  String get checkStatus => 'ନିଜ ପେମେଣ୍ଟ ଆପ୍‌ରେ ଷ୍ଟାଟସ୍ ଦେଖନ୍ତୁ।';
  String get succeeded => 'ହଁ, ସଫଳ ହୋଇଛି';
  String get didFail => 'ପେମେଣ୍ଟ ବିଫଳ ହୋଇଛି';
  String get later => 'ପରେ ସ୍ଥିର କରିବି';
  String get typeSaved => 'ସେଭ୍ ହୋଇଗଲା। ଆପଣଙ୍କ ମୋଟ ଖର୍ଚ୍ଚ ଅପଡେଟ୍ ହୋଇଛି।';
  String get paymentRef => 'ରେଫରେନ୍ସ';
  String get fromAlert => 'ପେମେଣ୍ଟ ଆଲର୍ଟରୁ';
  String get fromScreenshot => 'ସ୍କ୍ରିନସଟ୍‌ରୁ ପଢ଼ାଯାଇଛି';
  String get fromVoice => 'କହିକରି ଯୋଡ଼ାଯାଇଛି';
  String get fromStatement => 'ଷ୍ଟେଟମେଣ୍ଟରୁ ପଢ଼ାଯାଇଛି';
  String get fromMessage => 'ମେସେଜ୍‌ରୁ ପଢ଼ାଯାଇଛି';
  String reportedBy(String name) => '$name ଜଣାଇଛି';
  String get edit => 'ଏଡିଟ୍ କରନ୍ତୁ';
  String get recordedAs => 'ରେକର୍ଡରେ ନାମ:';
  String get back => 'ପଛକୁ ଯାଆନ୍ତୁ';
  String get saveFailed =>
      'ଏହି ଫୋନରେ ସେଭ୍ ହୋଇପାରିଲା ନାହିଁ, ତେଣୁ କିଛି ବଦଳିନାହିଁ। ଷ୍ଟୋରେଜ୍ ଦେଖି ପୁଣି ଚେଷ୍ଟା କରନ୍ତୁ।';
  String get undo => 'ଆଗ ପରି କରନ୍ତୁ';
  String get retry => 'ପୁଣି ଚେଷ୍ଟା କରନ୍ତୁ';
  String get invalidGoal =>
      'ସେଭ୍ ହୋଇଥିବା ଲକ୍ଷ୍ୟ ପଢ଼ି ହେଲା ନାହିଁ। ଏହା ବଦଳରେ ନୂଆ ଲକ୍ଷ୍ୟ ରଖନ୍ତୁ। ଆପଣଙ୍କ ଏଣ୍ଟ୍ରିଗୁଡ଼ିକ '
      'ଯେମିତି ଥିଲା, ସେମିତି ଅଛି।';
  String get cancel => 'ବାତିଲ କରନ୍ତୁ';
  String get chooseLanguage => 'ଭାଷା ବାଛନ୍ତୁ';
  String get languageCoverage =>
      'ନିତିଦିନିଆ ସ୍କ୍ରିନଗୁଡ଼ିକ ଓଡ଼ିଆରେ ଅଛି: ଆଜି, ଟ୍ରାଞ୍ଜାକସନ, ବିଶ୍ଳେଷଣ, ଖର୍ଚ୍ଚ ଫର୍ମ ଓ ଲକ୍ଷ୍ୟ। '
      'ସଞ୍ଚୟ, ଫାଇଲ୍ ପଢ଼ିବା, Sarvam ଓ ସେଟିଂସ୍ ଏପର୍ଯ୍ୟନ୍ତ ଇଂରାଜୀରେ ଅଛି। ଆକ୍ସେସ୍, ଆପଣଙ୍କ Sarvam ଚାବି '
      'ଓ ଡାଟା ଲିଭାଇବା ବିଷୟରେ ମେସେଜ୍ ମଧ୍ୟ ଇଂରାଜୀରେ ଅଛି। ଓଡ଼ିଆ ପଢ଼ୁଥିବା କେହି ଏହି ଶବ୍ଦଗୁଡ଼ିକ '
      'ଏପର୍ଯ୍ୟନ୍ତ ଯାଞ୍ଚ କରିନାହାନ୍ତି।';
  String step(int number, int total) => 'ଷ୍ଟେପ୍ $number/$total';
  String get welcomeFirst => 'ଆପଣଙ୍କ ହିସାବ';
  String get welcomeSecond => 'ଆପଣଙ୍କ ପାଖରେ ହିଁ।';
  String get welcomeBody =>
      'ଟଙ୍କା କେଉଁଠି ଯାଉଛି ଦେଖନ୍ତୁ, ଯାହା ସ୍ପଷ୍ଟ ନୁହେଁ ତାହା ଯାଞ୍ଚ କରନ୍ତୁ, ଏବଂ କେତେ ସଞ୍ଚୟ କରିପାରିବେ '
      'ତାହାର ପ୍ଲାନ୍ କରନ୍ତୁ।';
  String get sampleLedger => 'ନମୁନା ହିସାବ';
  String get sampleDate => '22 ନଭେମ୍ବର';
  String get sampleTotal => 'ସେଦିନର ଖର୍ଚ୍ଚ';
  String get sampleNote => 'ଏହା ଏକ ମନଗଢ଼ା ଉଦାହରଣ। ଆପଣଙ୍କ ନିଜ ହିସାବ ଆରମ୍ଭରେ ଖାଲି ଥିବ।';
  String get localTitle => 'ଆପଣଙ୍କ ହିସାବ ଏନକ୍ରିପ୍ଟ ହୋଇ ରହେ';
  String get localBody =>
      'ହିସାବ ଏଠାରେ ହିଁ ଏନକ୍ରିପ୍ଟ ହୋଇ ରହେ। କୌଣସି ଆକାଉଣ୍ଟ, ବ୍ୟାଙ୍କ ଲଗଇନ୍ ବା ଟ୍ରାକିଂ ନାହିଁ। ଆମ ପାଖରେ '
      'ଏହାର କପି ନାହିଁ, ତେଣୁ ଫୋନ୍ ହଜିଗଲେ ଆମେ ଏହାକୁ ଫେରାଇ ଆଣିପାରିବୁ ନାହିଁ।';
  String get offlineTitle => 'ଇଣ୍ଟରନେଟ୍ ବିନା ଚାଲେ';
  String get offlineBody => 'ଖର୍ଚ୍ଚ ଯୋଡ଼ିବା ବା ମୋଟ ହିସାବ କରିବା ପାଇଁ କେବେ ବି ଇଣ୍ଟରନେଟ୍ ଦରକାର ନାହିଁ।';
  String get approvalTitle => 'ଆସିଷ୍ଟାଣ୍ଟର ପ୍ରତ୍ୟେକ ମେସେଜ୍ ପାଇଁ ଆପଣଙ୍କ ଅନୁମତି ଦରକାର';
  String get approvalBody =>
      'Sarvam ଆସିଷ୍ଟାଣ୍ଟ ଜରୁରୀ ନୁହେଁ ଏବଂ ଏବେ ବନ୍ଦ ଅଛି। ଚାଲୁ କଲେ ମଧ୍ୟ ପ୍ରତ୍ୟେକ ମେସେଜ୍, ସ୍କ୍ରିନସଟ୍ '
      'ବା ରେକର୍ଡିଂ ଆପଣ ଦେଖି “Send once” ଦବାଇଲେ ହିଁ ପଠାଯାଏ।';
  String get getStarted => 'ଆରମ୍ଭ କରନ୍ତୁ';
  String get captureTitle => 'ଖର୍ଚ୍ଚ କେମିତି ଯୋଡ଼ିବେ?';
  String get captureBody => 'ଏଠାରେ ଯାହା ବି ବାଛନ୍ତୁ, ନିଜେ ଲେଖି ଖର୍ଚ୍ଚ ସବୁବେଳେ ଯୋଡ଼ିପାରିବେ।';
  String get manualTitle => 'ନିଜେ ଲେଖନ୍ତୁ';
  String get manualBody => 'ଟଙ୍କା ପରିମାଣ ଓ ଦୋକାନର ନାମ ଲେଖନ୍ତୁ। କୌଣସି ଅନୁମତି ଦରକାର ନାହିଁ।';
  String get manualApps =>
      '“ପେମେଣ୍ଟ ମାଧ୍ୟମ” ତାଲିକାରେ ଏହି ଫୋନରେ ମିଳିଥିବା UPI ଆପ୍ ଦେଖାଯାଏ। UPI ଲିଙ୍କ୍ ଖୋଲୁଥିବା ବ୍ୟାଙ୍କ '
      'ଆପ୍ ମଧ୍ୟ ଏଥିରେ ଥାଏ।';
  String get useManual => 'ନିଜେ ଲେଖି ଯୋଡ଼ନ୍ତୁ';
  String get manualOnly =>
      'ଖର୍ଚ୍ଚ ଆପଣଙ୍କୁ ନିଜେ ଯୋଡ଼ିବାକୁ ହେବ। iPhone କୌଣସି ଆପ୍‌କୁ ଅନ୍ୟ ଆପ୍‌ର ଆଲର୍ଟ ପଢ଼ିବାକୁ ଦିଏ '
      'ନାହିଁ, ତେଣୁ PaisaPilot ଆପେ ଆପେ ପେମେଣ୍ଟ ଯୋଡ଼ିପାରିବ ନାହିଁ।';
  String get optional => 'ଜରୁରୀ ନୁହେଁ';
  String get changeLater => 'ଏହାକୁ ସେଟିଂସ୍‌ରେ ଯେକୌଣସି ସମୟରେ ବଦଳାଇପାରିବେ।';
  String get continueWithAlerts => 'ଆଗକୁ ବଢ଼ନ୍ତୁ';
  String get continueManually => 'ନିଜେ ଲେଖି ଆଗକୁ ବଢ଼ନ୍ତୁ';
  String get setGoal => 'ସଞ୍ଚୟ ଲକ୍ଷ୍ୟ ରଖନ୍ତୁ';
  String get goalOffer => 'ଜରୁରୀ ନୁହେଁ। ଗୋଟିଏ ଲକ୍ଷ୍ୟ ଆଖି ଆଗରେ ରଖନ୍ତୁ।';
  String get goalBody =>
      'ଏହା ଜରୁରୀ ନୁହେଁ। PaisaPilot ଲକ୍ଷ୍ୟକୁ “ଆଜି” ସ୍କ୍ରିନରେ ଦେଖାଏ। ଏହି ଆପ୍ ଆପଣଙ୍କ ଟଙ୍କା କେଉଁଠିକୁ ବି ପଠାଏ ନାହିଁ। ଆପଣ ଅଲଗା ରଖିଛନ୍ତି ବୋଲି କହୁଥିବା ଟଙ୍କା ହିଁ ଗଣାଯାଏ।';
  String get goalName => 'କେଉଁଥି ପାଇଁ ଟଙ୍କା ସଞ୍ଚୟ କରୁଛନ୍ତି?';
  String get goalNameError => 'ଛୋଟ ନାମଟିଏ ଲେଖନ୍ତୁ';
  String get goalAmount => 'ଲକ୍ଷ୍ୟ (ଟଙ୍କାରେ)';
  String get goalAmountError => '12000 ପରି ପରିମାଣ ଲେଖନ୍ତୁ, ₹1 କୋଟି ପର୍ଯ୍ୟନ୍ତ';
  String get saveGoal => 'ଲକ୍ଷ୍ୟ ସେଭ୍ କରନ୍ତୁ';
  String get skipGoal => 'ଏବେ ଥାଉ';
  String get editGoal => 'ଆପଣଙ୍କ ସଞ୍ଚୟ ଲକ୍ଷ୍ୟ';
  String get removeGoal => 'ଲକ୍ଷ୍ୟ ହଟାନ୍ତୁ';
  String get goalSaved => 'ଲକ୍ଷ୍ୟ ସେଭ୍ ହୋଇଗଲା।';
  String get goalRemoved => 'ଲକ୍ଷ୍ୟ ହଟାଇ ଦିଆଗଲା।';
  String goalTarget(String amount) => 'ଲକ୍ଷ୍ୟ $amount। ଏପର୍ଯ୍ୟନ୍ତ କିଛି ଅଲଗା ରଖାଯାଇନାହିଁ।';
  String goalProgress(String saved, String target) => '$target ମଧ୍ୟରୁ $saved ଅଲଗା ରଖାଯାଇଛି';
  String goalReached(String saved, String target) =>
      'ଲକ୍ଷ୍ୟ ପୂରଣ ହେଲା: $target ମଧ୍ୟରୁ $saved ଅଲଗା ରଖାଯାଇଛି';
  String get asideAmount => 'ଅଲଗା ରଖିଥିବା ପରିମାଣ (ଟଙ୍କାରେ)';
  String get addAside => 'ଲକ୍ଷ୍ୟରେ ଯୋଡ଼ନ୍ତୁ';
  String asideAdded(String amount) => 'ଲକ୍ଷ୍ୟରେ $amount ଯୋଡ଼ାଗଲା।';
  String takeBackAside(String amount, String date) => '$date ର $amount ହଟାନ୍ତୁ';
  String get takeOutAside => 'କିଛି ଟଙ୍କା କାଢ଼ିଲି';
  String asideTakenOut(String amount) => 'ଲକ୍ଷ୍ୟରୁ $amount କମାଗଲା।';
  String asideTooMuch(String amount) => 'ଲକ୍ଷ୍ୟରେ ଏତେ ଟଙ୍କା ନାହିଁ। ଏବେ $amount ଅଛି।';
  String asideTakenBack(String amount) => '$amount ହଟାଇ ଦିଆଗଲା।';
  String get alertStalled =>
      'ଗୋଟିଏ ଆଲର୍ଟ ସେଭ୍ ହୋଇପାରିଲା ନାହିଁ। ଷ୍ଟୋରେଜ୍ ଦେଖନ୍ତୁ ଓ ଛାଡ଼ି ଯାଇଥିବା ପେମେଣ୍ଟ ନିଜେ ଯୋଡ଼ନ୍ତୁ।';
  String get alertsUnsaved =>
      'କିଛି ଆଲର୍ଟ ଏପର୍ଯ୍ୟନ୍ତ ସେଭ୍ ହୋଇନାହିଁ। ଅଳ୍ପ ସମୟ ପାଇଁ ପୁଣି ଚେଷ୍ଟା ଚାଲିଛି।';
  String get coverageTitle => 'ଆଜି ରେକର୍ଡ ହୋଇଛି';
  String get coverageNone => 'ଆଜି ଏପର୍ଯ୍ୟନ୍ତ କୌଣସି ପେମେଣ୍ଟ ରେକର୍ଡ ହୋଇନାହିଁ।';
  String get coverageHeld => 'ଯାଞ୍ଚ ଅପେକ୍ଷାରେ';
  String get checkBalance => 'ବ୍ୟାଙ୍କ ବାଲାନ୍ସ ମିଳାନ୍ତୁ';
  String get balanceLeavesOut =>
      'ନଗଦ ଓ କାର୍ଡ ପେମେଣ୍ଟ ଏଥିରେ ନାହିଁ, ଏବଂ ଆପେ ଆପେ କିଛି ଯୋଡ଼ାଯାଏ ନାହିଁ।';
  String get balanceDetail =>
      'ଆପଣଙ୍କ ବ୍ୟାଙ୍କ ଏବେ ଯେଉଁ ବାଲାନ୍ସ ଦେଖାଉଛି, ତାହା ଲେଖନ୍ତୁ। PaisaPilot ତାକୁ ଆଗର ବାଲାନ୍ସ ସହ '
      'ମିଳାଏ। ଏହା ଏହି ଡିଭାଇସରେ ହିଁ ରହେ।';
  String get balanceNow => 'ଏବର ବାଲାନ୍ସ';
  String get balanceUnclear => '12,450 ପରି ପରିମାଣ ଲେଖନ୍ତୁ';
  String get balanceSay => 'କହନ୍ତୁ';
  String get balanceSave => 'ବାଲାନ୍ସ ସେଭ୍ କରନ୍ତୁ';
  String get balancesForget => 'ବାଲାନ୍ସ ଲିଭାନ୍ତୁ';
  String get balancesForgotten => 'ବାଲାନ୍ସ ଲିଭାଇ ଦିଆଗଲା।';
  String coverageTally(int count, String total) =>
      '$count'
      'ଟି ପେମେଣ୍ଟ · $total';
  String balanceFirst(String balance) =>
      'ବାଲାନ୍ସ ଲେଖି ରଖାଗଲା: $balance। ପରେ ପୁଣି ମିଳାଇଲେ କ’ଣ ଛାଡ଼ି ଯାଇଛି ଜଣାପଡ଼ିବ।';
  String balanceGap(String amount, String since) => '$since ଠାରୁ ହିସାବ ମିଳୁନାହିଁ: $amount';
  String balanceMore(String amount, String since) =>
      '$since ଠାରୁ ଯେତେ ରେକର୍ଡ ହୋଇଛି, ତା’ଠାରୁ $amount ଅଧିକ ଆସିଛି';
  String balanceFits(String since) => '$since ଠାରୁ ସବୁ ହିସାବ ମିଳିଗଲା';
  String sourceName(EntrySource source) => switch (source) {
    EntrySource.alert => 'ପେମେଣ୍ଟ ଆଲର୍ଟ',
    EntrySource.screenshot => 'ସ୍କ୍ରିନସଟ୍',
    EntrySource.voice => 'କହିକରି',
    EntrySource.manual => 'ଆପଣ ଯୋଡ଼ିଛନ୍ତି',
    EntrySource.statement => 'ଷ୍ଟେଟମେଣ୍ଟ',
    EntrySource.message => 'ମେସେଜ୍',
    EntrySource.import => 'ଇମ୍ପୋର୍ଟ ହୋଇଛି',
  };
  String get alertsNotRunning => 'ପେମେଣ୍ଟ ଆଲର୍ଟ ବନ୍ଦ ଅଛି। ଛାଡ଼ି ଯାଇଥିବା ପେମେଣ୍ଟ ନିଜେ ଯୋଡ଼ନ୍ତୁ।';
  String lastAlert(String when) => 'ଶେଷ ପେମେଣ୍ଟ ଆଲର୍ଟ ରେକର୍ଡ ହୋଇଛି: $when।';
  String unreadAlerts(int count) => count == 1
      ? '1ଟି ପେମେଣ୍ଟ ଆଲର୍ଟ ପଢ଼ି ହେଲା ନାହିଁ। ତାହାକୁ ନିଜେ ଯୋଡ଼ନ୍ତୁ।'
      : '$count'
            'ଟି ପେମେଣ୍ଟ ଆଲର୍ଟ ପଢ଼ି ହେଲା ନାହିଁ। ସେଗୁଡ଼ିକୁ ନିଜେ ଯୋଡ଼ନ୍ତୁ।';
  String droppedAlerts(int count) =>
      '$count'
      'ଟି ଆଲର୍ଟ ଛାଡ଼ି ଯାଇଛି। କୌଣସି ପେମେଣ୍ଟ ବାଦ୍ ପଡ଼ିଛି କି ନାହିଁ ଦେଖିନିଅନ୍ତୁ।';
  String get today => 'ଆଜି';
  String get transactions => 'ଟ୍ରାଞ୍ଜାକସନ';
  String get save => 'ସଞ୍ଚୟ';
  String get settings => 'ସେଟିଂସ୍';
  String get recordedSpend => 'ରେକର୍ଡ ହୋଇଥିବା ଖର୍ଚ୍ଚ';
  String get week => 'ସପ୍ତାହ';
  String get month => 'ମାସ';
  String get addExpense => 'ଖର୍ଚ୍ଚ ଯୋଡ଼ନ୍ତୁ';
  String get addScreenshot => 'ସ୍କ୍ରିନସଟ୍‌ରୁ ଯୋଡ଼ନ୍ତୁ';
  String get addFile => 'PDF, CSV ବା Excel ରୁ ଯୋଡ଼ନ୍ତୁ';
  String get addMessage => 'ମେସେଜ୍‌ରୁ ଯୋଡ଼ନ୍ତୁ';
  String get addVoice => 'କହିକରି ଯୋଡ଼ନ୍ତୁ';
  String get emptyTitle => 'ଏପର୍ଯ୍ୟନ୍ତ କୌଣସି ଖର୍ଚ୍ଚ ରେକର୍ଡ ହୋଇନାହିଁ';
  String get emptyBody =>
      'ପ୍ରଥମ ଖର୍ଚ୍ଚ ଯୋଡ଼ନ୍ତୁ, ₹20 ର ଚା ହେଲେ ବି ଚଳିବ। ଆପଣଙ୍କ ସପ୍ତାହ ଏଠାରୁ ଆରମ୍ଭ ହୁଏ।';
  String get recent => 'ସାମ୍ପ୍ରତିକ ଟ୍ରାଞ୍ଜାକସନ';
  String get viewAll => 'ସବୁ ଦେଖନ୍ତୁ';
  String get insights => 'ବିଶ୍ଳେଷଣ';
  String get insightsEmptyTitle => 'ଟଙ୍କା କେଉଁଠି ଯାଉଛି ଦେଖନ୍ତୁ';
  String get insightsEmptyBody =>
      'ଗୋଟିଏ ଖର୍ଚ୍ଚ ବା ବ୍ୟାଙ୍କ ଷ୍ଟେଟମେଣ୍ଟ ଯୋଡ଼ନ୍ତୁ। ତା’ପରେ ଏଠାରେ ପେମେଣ୍ଟ ଆପ୍, କ୍ୟାଟେଗୋରୀ ଓ ସମୟ '
      'ଅନୁସାରେ ଆପଣଙ୍କ ଖର୍ଚ୍ଚ ଦେଖାଯିବ।';
  String get nothingInPeriod => 'ଏହି ସମୟରେ କୌଣସି ଖର୍ଚ୍ଚ ରେକର୍ଡ ହୋଇନାହିଁ।';
  String get askMoney => 'ଆପଣଙ୍କ ଖର୍ଚ୍ଚକୁ ପଚାରନ୍ତୁ';
  String get askMoneyDetail =>
      'କେଉଁଠାରୁ ଆରମ୍ଭ କରିବେ, କ’ଣ ବଢ଼ିଲା ଓ କ’ଣ ବାରମ୍ବାର ହେଉଛି। ଏହି ପେଜ୍ ଇଂରାଜୀରେ ଅଛି।';
  String get earlierPeriod => 'ଆଗର ସମୟ';
  String get laterPeriod => 'ପରର ସମୟ';
  String get byApp => 'ପେମେଣ୍ଟ ଆପ୍ ଅନୁସାରେ';
  String get byCategory => 'କ୍ୟାଟେଗୋରୀ ଅନୁସାରେ';
  String get topPlaces => 'ସବୁଠାରୁ ଅଧିକ କେଉଁଠି ଗଲା';
  String get notKnown => 'ଜଣାନାହିଁ';
  String get nameTheApp =>
      'ଆପଣ କେଉଁ ଆପ୍ ବ୍ୟବହାର କରିଛନ୍ତି, ତାହା ଷ୍ଟେଟମେଣ୍ଟରେ ପ୍ରାୟ ଲେଖା ନଥାଏ। ତାହା ଯୋଡ଼ିବା ପାଇଁ '
      '“ଜଣାନାହିଁ” ଦବାନ୍ତୁ, ଗୋଟିଏ ପେମେଣ୍ଟ ଖୋଲନ୍ତୁ ଓ “ଏଡିଟ୍ କରନ୍ତୁ” ଦବାନ୍ତୁ। ସେହି ଫାଇଲର ସବୁ ପେମେଣ୍ଟ '
      'ପାଇଁ “ପେମେଣ୍ଟ ମାଧ୍ୟମ” ଏକାଥରେ ବାଛିପାରିବେ।';
  String get workedOutHere =>
      'PaisaPilot ରେ ରେକର୍ଡ ହୋଇଥିବା ତଥ୍ୟରୁ ଏହି ଡିଭାଇସରେ ହିଁ ହିସାବ କରାଯାଇଛି।';
  String soFar(String period) => '$period, ଏପର୍ଯ୍ୟନ୍ତ';
  String payments(int count) =>
      '$count'
      'ଟି ପେମେଣ୍ଟ';
  String comparedWith(String amount, int way, String before, {required bool sameDays}) {
    final when = sameDays ? '$before ର ଠିକ୍ ଏହି ଦିନଗୁଡ଼ିକ' : before;
    return way == 0 ? '$when ସହ ସମାନ' : '$when ଅପେକ୍ଷା $amount ${way > 0 ? 'ଅଧିକ' : 'କମ୍'}';
  }

  String get howTotal => 'ଏହି ମୋଟ କିପରି ହିସାବ କରାଗଲା';
  String get notInTotal => 'ଏହି ମୋଟରେ ଧରାଯାଇନଥିବା';
  String smallRepeats(String shop, int count, String limit, String amount) =>
      '$shop: $limit କିମ୍ବା ତା’ଠାରୁ କମ୍ ରାଶିର $count'
      'ଟି ପେମେଣ୍ଟ, ମୋଟ $amount।';
  String grewMost(String category, String amount) => 'ସବୁଠାରୁ ଅଧିକ ବଢ଼ିଛି $category, $amount।';
  String waitingNotCounted(int count) =>
      '$count'
      'ଟି ଏଣ୍ଟ୍ରି ଯାଞ୍ଚ ଅପେକ୍ଷାରେ ଅଛି, ମୋଟ ଖର୍ଚ୍ଚରେ ଧରାଯାଇନାହିଁ।';
  List<String> get categories => const [
    'ଖାଦ୍ୟ',
    'ଯାତାୟାତ',
    'ତେଜରାତି',
    'ସପିଂ',
    'ବିଲ୍',
    'ସ୍ୱାସ୍ଥ୍ୟ',
    'ପାଠପଢ଼ା',
    'ମନୋରଞ୍ଜନ',
    'ଅନ୍ୟାନ୍ୟ',
    'କ୍ୟାଟେଗୋରୀ ନାହିଁ',
  ];
  String get otherUpi => 'ଅନ୍ୟ UPI';
  String get card => 'କାର୍ଡ';
  String get cash => 'ନଗଦ';
  String get bankTransfer => 'ବ୍ୟାଙ୍କ ଟ୍ରାନ୍ସଫର';
  String get otherWay => 'ଅନ୍ୟାନ୍ୟ';
  String get unknownWay => 'ଜଣାନାହିଁ';
  String get paidViaLabel => 'ପେମେଣ୍ଟ ମାଧ୍ୟମ';
  String get anotherApp => 'ଅନ୍ୟ ଆପ୍';
  String get newExpense => 'ନୂଆ ଖର୍ଚ୍ଚ';
  String get amountInRupees => 'ଟଙ୍କା ପରିମାଣ';
  String get amountError => '250 ବା 99.50 ପରି ପରିମାଣ ଲେଖନ୍ତୁ';
  String get whereSpent => 'କେଉଁଠି ଖର୍ଚ୍ଚ କଲେ?';
  String get whereError => 'ଦୋକାନର ନାମ ବା କିଛି ନୋଟ୍ ଲେଖନ୍ତୁ';
  String get category => 'କ୍ୟାଟେଗୋରୀ';
  String get saveExpense => 'ଖର୍ଚ୍ଚ ସେଭ୍ କରନ୍ତୁ';
  String added(String amount) => '$amount ଯୋଡ଼ାଗଲା।';
  String optionalLabel(String label) => '$label (ଜରୁରୀ ନୁହେଁ)';
  String get editTitle => 'ଟ୍ରାଞ୍ଜାକସନ ଏଡିଟ୍ କରନ୍ତୁ';
  String get name => 'ନାମ';
  String get nameError => 'ନାମ ଲେଖନ୍ତୁ';
  String alsoForOthers(int count) =>
      'ଏହା ସହ ଯୋଡ଼ାଯାଇଥିବା ଅନ୍ୟ $count'
      'ଟି ପେମେଣ୍ଟ ପାଇଁ ମଧ୍ୟ ଏହା ହିଁ ବ୍ୟବହାର କରନ୍ତୁ';
  String get alsoForOthersNote => 'କେବଳ ସେଗୁଡ଼ିକ ପାଇଁ, ଯେଉଁଥିରେ ପେମେଣ୍ଟ ମାଧ୍ୟମ ଲେଖାନାହିଁ।';
  String get fixedByAlert => 'ଟଙ୍କା ପରିମାଣ ଓ ଦିନ ପେମେଣ୍ଟ ଆଲର୍ଟରୁ ଆସିଛି, ତେଣୁ ଏହା ବଦଳିବ ନାହିଁ।';
  String get fixedByRecords => 'ଟଙ୍କା ପରିମାଣ ଓ ଦିନ ଏକରୁ ଅଧିକ ରେକର୍ଡରୁ ଆସିଛି, ତେଣୁ ଏହା ବଦଳିବ ନାହିଁ।';
  String get saveChanges => 'ପରିବର୍ତ୍ତନ ସେଭ୍ କରନ୍ତୁ';
  String get review => 'ଯାଞ୍ଚ';
  String get nothingToCheck => 'ଯାଞ୍ଚ କରିବାକୁ କିଛି ନାହିଁ';
  String get allIncluded => 'ଆମେ ପଢ଼ିପାରିଥିବା ସବୁ ପେମେଣ୍ଟ ଆପଣଙ୍କ ମୋଟ ଖର୍ଚ୍ଚରେ ଧରାଯାଇଛି।';
  String get onlyYou =>
      'ଏଗୁଡ଼ିକ କେବଳ ଆପଣ ହିଁ ସ୍ଥିର କରିପାରିବେ। ଚାହିଁଲେ ଯେକୌଣସିଟିକୁ ପରେ ଦେଖିବା ପାଇଁ ଛାଡ଼ିଦିଅନ୍ତୁ।';
  String get searchHint => 'ଦୋକାନ ବା ଟଙ୍କା ପରିମାଣ ଖୋଜନ୍ତୁ';
  String get all => 'ସବୁ';
  String get expenses => 'ଖର୍ଚ୍ଚ';
  String get refunds => 'ରିଫଣ୍ଡ';
  String get noMatches => 'ଏମିତି କୌଣସି ଟ୍ରାଞ୍ଜାକସନ ମିଳିଲା ନାହିଁ';
  String get clearSearch => 'ସର୍ଚ୍ଚ ଓ ଫିଲ୍ଟର ହଟାନ୍ତୁ';
  String get whenPaid => 'ତାରିଖ';
  String get chooseDates => 'ତାରିଖ ବାଛନ୍ତୁ';
  String get resetFilters => 'ଫିଲ୍ଟର ହଟାନ୍ତୁ';
  String cameBack(String amount) =>
      '$amount ଅନ୍ୟ ପେମେଣ୍ଟ ପାଇଁ ଫେରିଛି, ତେଣୁ ଏହି ଅଂଶଗୁଡ଼ିକର ଯୋଗ ମୋଟଠାରୁ ଅଧିକ।';
  String spent(String amount) => '$amount ଖର୍ଚ୍ଚ';
  String get recorded => 'ରେକର୍ଡ ହୋଇଛି';
  String get samePayment => 'ସେହି ପେମେଣ୍ଟ';
  String get duplicate => 'ଡୁପ୍ଲିକେଟ୍';
  String get pending => 'ପେଣ୍ଡିଂ';
  String get failed => 'ବିଫଳ';
  String get needsCategory => 'ଖର୍ଚ୍ଚରେ ଧରାଯାଇଛି, କ୍ୟାଟେଗୋରୀ ବାଛନ୍ତୁ';
  String get maybeDuplicate => 'ବୋଧହୁଏ ଡୁପ୍ଲିକେଟ୍, ମୋଟ ଖର୍ଚ୍ଚରେ ଧରାଯାଇନାହିଁ';
  String get maybeFailed => 'ବୋଧହୁଏ ସଫଳ ହୋଇନାହିଁ, ମୋଟ ଖର୍ଚ୍ଚରେ ଧରାଯାଇନାହିଁ';
  String get refundAlone => 'ରିଫଣ୍ଡର କିଣାକିଣି ମିଳିଲା ନାହିଁ, ମୋଟ ଖର୍ଚ୍ଚରେ ଧରାଯାଇନାହିଁ';
  String get entryRemoved => 'ଏହି ଏଣ୍ଟ୍ରି ହଟାଇ ଦିଆଯାଇଛି।';
  @override
  String get notTransaction => 'ଏହା କୌଣସି କାରବାର ନୁହେଁ';
  @override
  String newIn(String version) => 'v$version ରେ ନୂଆ';
  @override
  String get newShops =>
      'ବ୍ୟାଙ୍କ ଡେବିଟ୍‌ରେ ଗ୍ୟାରେଜ୍, ଔଷଧ ଦୋକାନ କିମ୍ବା ତେଜରାତି ଦୋକାନ ପରି କୌଣସି ବ୍ୟବସାୟର ସ୍ପଷ୍ଟ ନାମ ଥିଲେ, ତାହା ଏବେ ନ ପଚାରି ଖର୍ଚ୍ଚରେ ଯୋଡ଼ାଯାଏ। କୌଣସି ବ୍ୟକ୍ତିଙ୍କ ନାମରେ ଡେବିଟ୍ ହେଲେ ଏବେ ବି ପଚାରାଯାଏ। ତେଣୁ ଆଗର ମୋଟ ବଢ଼ିପାରେ।';
  @override
  String get newRefunds =>
      'ରିଫଣ୍ଡକୁ ଏବେ ତାହାର କିଣାକିଣି ସହ ମିଳାଯାଏ, ଆଉ ଗୋଟିଏ ପେମେଣ୍ଟର ଖବର ଦୁଇଥର ଆସିଲେ ତାହା ଥରେ ମାତ୍ର ଗଣାଯାଏ। ଯେଉଁ ଦିନ ଖର୍ଚ୍ଚଠାରୁ ରିଫଣ୍ଡ ଅଧିକ, ସେହି ଦିନର ମୋଟ ମାଇନସ୍‌ରେ ଦେଖାଯାଏ। ତେଣୁ ଆଗର ମୋଟ କମିପାରେ।';
  @override
  String get newMissing =>
      'ବ୍ୟାଙ୍କ ଷ୍ଟେଟମେଣ୍ଟ ଖୋଲିବା ପରେ, ଗତ 7 କିମ୍ବା 30 ଦିନର ଯେଉଁ ପେମେଣ୍ଟ ଆପଣଙ୍କ ହିସାବରେ ନାହିଁ, ସେଗୁଡ଼ିକୁ ଏବେ ଖୋଜିପାରିବେ। କ’ଣ ଯୋଡ଼ିବେ ତାହା ଆପଣ ବାଛନ୍ତି, ଆଉ ଯାହା ଯୋଡ଼ିଲେ ତାହା ଥରକେ ଫେରାଇ ନେଇପାରିବେ।';
  @override
  String get newPlace =>
      'ଯେଉଁ ପେମେଣ୍ଟ ଆପେ ଆପେ ପଢ଼ାଯାଇଛି, ତାହା କେଉଁଠି ଖର୍ଚ୍ଚ କଲେ ଏବେ ଲେଖିପାରିବେ। ଏହା ଜରୁରୀ ନୁହେଁ। ପରଥର ସେହି ନାମ ପୁଣି ଦେଖାଯାଏ।';
  @override
  String get newFood =>
      'ଅଧିକ ଖାଇବା ଜାଗାକୁ ଏବେ ଆପେ ଆପେ କ୍ୟାଟେଗୋରୀ ମିଳେ। କୌଣସି ଦୋକାନ ପାଇଁ ସବୁବେଳେ ଗୋଟିଏ କ୍ୟାଟେଗୋରୀ ବାଛିଥିଲେ, ତାହାର ବ୍ୟାଙ୍କ ଡେବିଟ୍ ଏବେ ନ ପଚାରି ଯୋଡ଼ାଯାଏ। ତେଣୁ ଆଗର ମୋଟ ବଢ଼ିପାରେ।';
  @override
  String get newAdverts =>
      'PaisaPilot ଏବେ ଭାଉଚର ଓ ପୁରସ୍କାରର ବିଜ୍ଞାପନକୁ ପେମେଣ୍ଟ ବୋଲି ଭୁଲ ବୁଝେ ନାହିଁ।';
  @override
  String get newDiscard =>
      'ଯାଞ୍ଚରେ ଥିବା କୌଣସି ଆଲର୍ଟ ପ୍ରକୃତରେ ପେମେଣ୍ଟ ନ ଥିଲେ, ତାହା ଖୋଲି “$notTransaction” ଦବାନ୍ତୁ। ଏହାକୁ ଫେରାଇ ମଧ୍ୟ ହେବ।';
  @override
  String get newOpening =>
      'ଆପ ଖୋଲିବା ବେଳେ ଏବେ ପ୍ରାୟ ଏକ ସେକେଣ୍ଡ ପୂରା ସ୍କ୍ରିନରେ ତାର ଲୋଗୋ ଦେଖାଯାଏ। ଫୋନରେ ଆନିମେସନ ବନ୍ଦ ଥିଲେ ଆପ ସିଧା ଖୋଲେ।';
  @override
  String get gotIt => 'ବୁଝିଲି';
  String get inEnglish => 'ଏହି ପୃଷ୍ଠା ଇଂରାଜୀରେ ଅଛି।';
  String get newPrivacy =>
      'ସେଟିଂସ୍‌ରେ ଏବେ ପ୍ରାଇଭେସି ପଲିସି ଅଛି। ଆପ୍ କ’ଣ ପଢ଼େ, କ’ଣ ରଖେ ଓ କ’ଣ ପଠାଏ, ତାହା ସେଥିରେ ଲେଖାଅଛି। ଇଣ୍ଟରନେଟ୍ ବିନା ମଧ୍ୟ ପଢ଼ିହେବ।';
  String get refundTitle => 'ଏହି ରିଫଣ୍ଡର କିଣାକିଣି ମିଳିଲା ନାହିଁ';
  String get refundDetail =>
      'ଏହା ଆଗର କେଉଁ କିଣାକିଣିର ରିଫଣ୍ଡ, ତାହା ଆମେ ନିଶ୍ଚିତ କରିପାରିଲୁ ନାହିଁ। କିଣାକିଣି ଓ ରେଫରେନ୍ସ '
      'ଦେଖିନିଅନ୍ତୁ। ଆପଣଙ୍କ ମୋଟ ଖର୍ଚ୍ଚ ବଦଳିନାହିଁ।';
  String get whichOrder => 'ଏହା କେଉଁ ଅର୍ଡରର ରିଫଣ୍ଡ?';
  String get leaveOut => 'ମୋଟ ଖର୍ଚ୍ଚରେ ଧରନ୍ତୁ ନାହିଁ';
  String takenOff(String category) => '$category ଖର୍ଚ୍ଚରୁ କମାଇ ଦିଆଗଲା।';
  String get isDuplicate => 'ଏହା ଆଗରୁ ମୋଟ ଖର୍ଚ୍ଚରେ ଧରାଯାଇଥିବା ପେମେଣ୍ଟର ଦ୍ୱିତୀୟ ରେକର୍ଡ।';
  String get isMerged =>
      'ଏହା ସେହି ପେମେଣ୍ଟର ଆଉ ଗୋଟିଏ ରେକର୍ଡ। ପେମେଣ୍ଟଟି ଥରେ ମାତ୍ର ମୋଟ ଖର୍ଚ୍ଚରେ ଧରାଯାଇଛି।';
  String get isPending => 'ପେମେଣ୍ଟ ସଫଳ ନହେଲେ ଏହା ମୋଟ ଖର୍ଚ୍ଚରେ ଧରାଯିବ ନାହିଁ।';
  String get isFailed => 'ପେମେଣ୍ଟ ବିଫଳ ହୋଇଛି, ତେଣୁ ମୋଟ ଖର୍ଚ୍ଚରେ ଧରାଯାଇନାହିଁ।';
  String get importedByYou => 'ଆପଣ ଇମ୍ପୋର୍ଟ କରିଛନ୍ତି';
  String get oneOff => 'ଏକକାଳୀନ କିଣାକିଣି';
  String get oneOffCostly =>
      'ଏଠାକାର ସାଧାରଣ ଦାମର ତିନି ଗୁଣରୁ ଅଧିକ ଖର୍ଚ୍ଚ ହୋଇଛି, ତେଣୁ ଏହାକୁ ସଞ୍ଚୟ ପରାମର୍ଶରୁ ଆପେ ଆପେ ବାଦ୍ '
      'ଦିଆଯାଇଛି।';
  String get oneOffDurable =>
      'ଏହା ବହୁଦିନ ଚାଲିବା ଜିନିଷ ପରି ଲାଗୁଛି, ତେଣୁ ଏହାକୁ ସଞ୍ଚୟ ପରାମର୍ଶରୁ ଆପେ ଆପେ ବାଦ୍ ଦିଆଯାଇଛି।';
  String get oneOffChosen => 'ଆପଣ ଏହି କିଣାକିଣିକୁ ସଞ୍ଚୟ ପରାମର୍ଶରୁ ବାଦ୍ ଦେଇଛନ୍ତି।';
  String get oneOffNot => 'ଏହି କିଣାକିଣି ସଞ୍ଚୟ ପରାମର୍ଶରେ ଧରାଯାଇପାରେ।';
  String get stillSpending => 'ଏହା ଖର୍ଚ୍ଚରେ ଧରାହୋଇ ରହିବ।';
  String get oneOffOut => 'ସଞ୍ଚୟ ପରାମର୍ଶରୁ ବାଦ୍ ଦିଆଗଲା।';
  String get oneOffIn => 'ଏବେ ସଞ୍ଚୟ ପରାମର୍ଶରେ ଧରାଯାଇପାରେ।';
  String get oneOrTwoExpenses => 'ଗୋଟିଏ ଖର୍ଚ୍ଚ ନା ଦୁଇଟି?';
  String get oneOrTwoRefunds => 'ଗୋଟିଏ ରିଫଣ୍ଡ ନା ଦୁଇଟି?';
  String anotherRecord(String amount, String merchant, String day, String? time) =>
      'ଆଉ ଗୋଟିଏ ରେକର୍ଡରେ ଅଛି: $merchant, $amount, $day${time == null ? '' : ', $time'}। ଆପଣ ସ୍ଥିର '
      'ନକରିବା ପର୍ଯ୍ୟନ୍ତ ଏହି ଏଣ୍ଟ୍ରି ମୋଟ ଖର୍ଚ୍ଚରେ ଧରାଯିବ ନାହିଁ।';
  String get markDuplicate => 'ଡୁପ୍ଲିକେଟ୍ ବୋଲି ମାନନ୍ତୁ';
  String get leaveRecordOut => 'ଏହି ରେକର୍ଡ ମୋଟ ଖର୍ଚ୍ଚରେ ଧରାଯିବ ନାହିଁ।';
  String get keepBothExpenses => 'ଉଭୟ ଖର୍ଚ୍ଚ ରଖନ୍ତୁ';
  String get keepBothRefunds => 'ଉଭୟ ରିଫଣ୍ଡ ରଖନ୍ତୁ';
  String get refundNeedsPurchase => 'ଏହି ରିଫଣ୍ଡର କିଣାକିଣି ଏପର୍ଯ୍ୟନ୍ତ ମିଳିନାହିଁ।';
  String get keepSeparate => 'ଏହାକୁ ଅଲଗା ଟ୍ରାଞ୍ଜାକସନ ଭାବେ ରଖନ୍ତୁ।';
  String weekTotal(String amount) => 'ସପ୍ତାହର ମୋଟ $amount';
  String savedWeekTotal(String amount) => 'ସେଭ୍ ହୋଇଗଲା। ସପ୍ତାହର ମୋଟ $amount।';
  String get whatFor => 'ଏହା କେଉଁଥି ପାଇଁ ଖର୍ଚ୍ଚ?';
  String get alreadyCounted =>
      'ଏହା “କ୍ୟାଟେଗୋରୀ ନାହିଁ” ଭାବେ ଆଗରୁ ମୋଟ ଖର୍ଚ୍ଚରେ ଧରାଯାଇଛି। ଠିକ୍ କ୍ୟାଟେଗୋରୀ ବାଛନ୍ତୁ।';
  String get pickedByName => 'ନାମ ଦେଖି ଏହି ଫୋନରେ ହିଁ ବଛାଯାଇଛି। ଭୁଲ ହେଲେ ବଦଳାନ୍ତୁ।';
  String get pickedByRule => 'ଆପଣ ମନେ ରଖିବାକୁ କହିଥିଲେ, ତେଣୁ ଏହା ବଛାଯାଇଛି।';
  String get chosenByYou => 'ଆପଣ ବାଛିଛନ୍ତି।';
  String always(String merchant) => '$merchant ପାଇଁ ସବୁବେଳେ ଏହି କ୍ୟାଟେଗୋରୀ ରଖନ୍ତୁ';
  String get alwaysNote =>
      'ଏହାଙ୍କର ଅନ୍ୟ ପେମେଣ୍ଟରେ ମଧ୍ୟ, ପୁରୁଣା ହେଉ ବା ନୂଆ, ଏହି କ୍ୟାଟେଗୋରୀ ଲାଗିବ। ଯେଉଁଥିରେ ଆପଣ ନିଜେ '
      'କ୍ୟାଟେଗୋରୀ ବାଛିଛନ୍ତି, ତାହା ବଦଳିବ ନାହିଁ। ଏହା କେବଳ ଏହି ଫୋନରେ ମନେ ରହେ।';
  String get saveCategory => 'କ୍ୟାଟେଗୋରୀ ସେଭ୍ କରନ୍ତୁ';
  String savedIn(String category) => '$category କ୍ୟାଟେଗୋରୀରେ ସେଭ୍ ହୋଇଗଲା।';
  String filesWaiting(int count) =>
      '$count'
      'ଟି ଫାଇଲ୍ ଅପେକ୍ଷାରେ ଅଛି';
  String get filesWaitingNote =>
      'ଆପଣ ଅନୁମତି ନଦେବା ପର୍ଯ୍ୟନ୍ତ କିଛି ପଠାଯାଏ ନାହିଁ। ଏଗୁଡ଼ିକୁ ପଢ଼ାଇ ନିଅନ୍ତୁ, ବା ନିଜେ ଲେଖନ୍ତୁ।';
  String checkEntries(int count) =>
      '$count'
      'ଟି ଏଣ୍ଟ୍ରି ଯାଞ୍ଚ କରନ୍ତୁ';
  String afterRefund(String amount) => '$amount ରିଫଣ୍ଡ ବାଦ୍ ଦେଇ';

  String whatWas(String amount) => '$amount କେଉଁଥିପାଇଁ ଥିଲା?';
  String get askPrivate => 'ଗୋଟିଏ ପେମେଣ୍ଟ ପାଇଁ ଆପଣଙ୍କ ଉତ୍ତର ଦରକାର';
  String get askType => 'ଲେଖନ୍ତୁ';
  String askAlways(String category) => 'ସବୁବେଳେ $category';
  String get askUnsure =>
      'ଏହା ସହ କୌଣସି ବର୍ଗ ମେଳ ଖାଇଲା ନାହିଁ। ଗୋଟିଏ ବାଛନ୍ତୁ, କିମ୍ବା ସବୁ ଦେଖିବାକୁ ଟ୍ୟାପ୍ କରନ୍ତୁ।';
  String get askNotSaved => 'ଏପର୍ଯ୍ୟନ୍ତ ସେଭ୍ ହୋଇନାହିଁ। ଶେଷ କରିବାକୁ ଟ୍ୟାପ୍ କରନ୍ତୁ।';
  String get askWaiting => 'ଗୋଟିଏ ପେମେଣ୍ଟ ଆଲର୍ଟ ଅପେକ୍ଷାରେ ଅଛି';
  String get askWaitingBody => 'ଏହାକୁ ସେଭ୍ କରିବାକୁ PaisaPilot ଖୋଲନ୍ତୁ।';
  String get amountHidden => 'ପରିମାଣ ଲୁଚାଯାଇଛି';
  String asideThisWeek(String amount) => 'ଏହି ସପ୍ତାହରେ $amount ଅଲଗା ରଖାଗଲା';
  String get widgetNoGoal => 'PaisaPilotରେ ଲକ୍ଷ୍ୟ ରଖନ୍ତୁ';
}
