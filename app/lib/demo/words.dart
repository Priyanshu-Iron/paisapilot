import '../ui/strings.dart';

/// What only the browser demo says: which parts of the page are pretend.
abstract class DemoWords {
  const DemoWords();

  static DemoWords of(Strings strings) =>
      strings == Strings.hindi ? const _Hindi() : const _English();

  String get webDemo;
  String get welcome;
  String get phone;
  String get sarvam;
  String get sending;
  String get answer;
  String get exampleSuggestion;
  String get examplePlan;
  String get key;
  String get useKey;

  // The bar above the app
  String get options;
  String get skip;
  String get loadWeek;
  String get loadMonth;
  String get monthLoaded;
  String get skipWeek;
  String get weekSkipped;
  String get playAlert;
  String get missed;
  String get startAgain;
  String get startAgainDetail;
  String get keepGoing;
  String get about;
  String get aboutPhone;
  String get aboutSarvam;
  String get aboutGateway;
  String get aboutData;
  String get close;

  // A sample alert
  String alertFrom(String app);
  String get alertKept;
  String get readAlert;
  String alertsOff(String app);
  String get allowAndRead;
  String get notNow;
  String alertRead(String amount, String shop);
  String get alertIgnored;

  // The stand-in for Android's notification access page
  String get accessTitle;
  String get accessPretend;
  String get accessSwitch;
  String get allowTitle;
  String get allowDetail;
  String get allow;
  String get deny;
  String get backToApp;
}

class _English extends DemoWords {
  const _English();
  @override
  String get webDemo => 'Web demo';
  @override
  String get welcome =>
      'This is how PaisaPilot first opens on Android. The phone, its apps and alerts here are '
      'pretend and nothing is saved, so use made-up details. Only the app encrypts your ledger.';
  @override
  String get phone =>
      'Pretend phone. These apps aren’t from your device, and your browser won’t ask for any '
      'permission. Only the Android app can read payment alerts.';
  @override
  String get sarvam =>
      'Pretend Sarvam. This page can’t contact Sarvam or our server. Prepared examples answer '
      'instead, and no real trial request is used.';
  @override
  String get sending =>
      'Web demo: nothing leaves this page. A prepared example will answer. On a phone, the rest of '
      'this sheet applies.';
  @override
  String get answer => 'Prepared for this demo. Not a live answer from Sarvam.';
  @override
  String get exampleSuggestion => 'Example suggestion';
  @override
  String get examplePlan => 'Example plan';
  @override
  String get key =>
      'On a phone you’d paste your key here. This page never asks for one, so don’t enter a real '
      'key anywhere in it. It uses a pretend key instead.';
  @override
  String get useKey => 'Use a pretend key';

  @override
  String get options => 'Demo options';
  @override
  String get skip => 'Skip to sample week';
  @override
  String get loadWeek => 'Load sample week';
  @override
  String get loadMonth => 'Try Save with a month of payments';
  @override
  String get monthLoaded =>
      'It’s now 30 November, with four weeks of sample payments instead of the sample week. '
      'Open Save to see what repeats.';
  @override
  String get skipWeek => 'Skip to the end of the week';
  @override
  String get weekSkipped =>
      'It’s now 7 December, with a week of sample payments. Open Save to see how it went.';
  @override
  String get playAlert => 'Play a sample alert';
  @override
  String get missed => 'Find missed payments';
  @override
  String get startAgain => 'Start again';
  @override
  String get startAgainDetail =>
      'This clears everything you added here and goes back to the first page.';
  @override
  String get keepGoing => 'Keep going';
  @override
  String get about => 'About this demo';
  @override
  String get aboutPhone =>
      'You’re using the same screens and money rules as the Android app, v0.5.2. The phone is '
      'pretend: its UPI apps, notification access and alerts are made up. iPhone doesn’t let apps '
      'read other apps’ alerts, and the iPhone app isn’t released.';
  @override
  String get aboutSarvam =>
      'Sarvam’s answers here are prepared examples. The free trial and own-key choices work '
      'without using a real trial request or key.';
  @override
  String get aboutGateway =>
      'This build is connected to a gateway. With an access code, messages you approve do reach '
      'Sarvam.';
  @override
  String get aboutData =>
      'Everything stays in this page’s memory and is gone when you reload. The date is '
      '22 November 2026 so the sample week makes sense, and moves on if you load the month.';
  @override
  String get close => 'Close';

  @override
  String alertFrom(String app) => 'Sample alert from $app';
  @override
  String get alertKept =>
      'PaisaPilot keeps the shop, amount, time and reference, then drops this text. The alert is '
      'made up.';
  @override
  String get readAlert => 'Read this alert';
  @override
  String alertsOff(String app) =>
      'Alerts from $app are off on the pretend phone, so PaisaPilot wouldn’t read this one.';
  @override
  String get allowAndRead => 'Turn on alerts and read it';
  @override
  String get notNow => 'Not now';
  @override
  String alertRead(String amount, String shop) => 'Read $amount at $shop.';
  @override
  String get alertIgnored => 'Ignored. That isn’t a payment.';

  @override
  String get accessTitle => 'Notification access';
  @override
  String get accessPretend =>
      'This stands in for a page in Android’s settings. It changes nothing on your device.';
  @override
  String get accessSwitch => 'Allow notification access';
  @override
  String get allowTitle => 'Allow PaisaPilot to read notifications?';
  @override
  String get allowDetail =>
      'On a real phone, this lets PaisaPilot see notifications from every app, including names and '
      'messages. PaisaPilot only reads those from the payment apps you turned on.';
  @override
  String get allow => 'Allow';
  @override
  String get deny => 'Don’t allow';
  @override
  String get backToApp => 'Back to PaisaPilot';
}

class _Hindi extends DemoWords {
  const _Hindi();
  @override
  String get webDemo => 'वेब डेमो';
  @override
  String get welcome =>
      'Android पर PaisaPilot पहली बार ऐसे खुलता है। यहाँ फ़ोन, उसके ऐप और अलर्ट नकली हैं और कुछ सेव नहीं '
      'होता, इसलिए बनाई हुई जानकारी ही डालें। हिसाब सिर्फ़ असली ऐप में एन्क्रिप्ट होता है।';
  @override
  String get phone =>
      'नकली फ़ोन। ये ऐप आपके डिवाइस से नहीं लिए गए हैं, और ब्राउज़र कोई अनुमति नहीं माँगेगा। पेमेंट अलर्ट '
      'सिर्फ़ Android ऐप पढ़ सकता है।';
  @override
  String get sarvam =>
      'नकली Sarvam। यह पेज Sarvam या हमारे सर्वर से संपर्क नहीं कर सकता। जवाब पहले से तैयार उदाहरण हैं, '
      'और कोई असली ट्रायल अनुरोध खर्च नहीं होता।';
  @override
  String get sending =>
      'वेब डेमो: इस पेज से कुछ बाहर नहीं जाता। जवाब पहले से तैयार उदाहरण होगा। नीचे लिखी बाकी बातें फ़ोन पर '
      'लागू होती हैं।';
  @override
  String get answer => 'इस डेमो के लिए पहले से तैयार। यह Sarvam का लाइव जवाब नहीं है।';
  @override
  String get exampleSuggestion => 'उदाहरण सुझाव';
  @override
  String get examplePlan => 'उदाहरण योजना';
  @override
  String get key =>
      'फ़ोन पर आप अपनी key यहाँ पेस्ट करते। यह पेज key कभी नहीं माँगता, इसलिए यहाँ कहीं भी असली key न '
      'डालें। इसकी जगह नकली key इस्तेमाल होती है।';
  @override
  String get useKey => 'नकली key इस्तेमाल करें';

  @override
  String get options => 'डेमो के विकल्प';
  @override
  String get skip => 'सीधे नमूना हफ़्ता देखें';
  @override
  String get loadWeek => 'नमूना हफ़्ता जोड़ें';
  @override
  String get loadMonth => 'एक महीने के भुगतान के साथ बचत देखें';
  @override
  String get monthLoaded =>
      'अब 30 नवंबर है और नमूना हफ़्ते की जगह चार हफ़्तों के नमूना भुगतान हैं। क्या बार-बार होता है, यह देखने '
      'के लिए “${Strings.hindi.save}” खोलें।';
  @override
  String get skipWeek => 'सीधे हफ़्ते के आख़िर में जाएँ';
  @override
  String get weekSkipped =>
      'अब 7 दिसंबर है और एक हफ़्ते के नमूना भुगतान जुड़ गए हैं। हफ़्ता कैसा रहा, यह देखने के लिए '
      '“${Strings.hindi.save}” खोलें।';
  @override
  String get playAlert => 'नमूना अलर्ट चलाएँ';
  @override
  String get missed => 'छूटे हुए भुगतान ढूँढें';
  @override
  String get startAgain => 'फिर से शुरू करें';
  @override
  String get startAgainDetail => 'यहाँ जोड़ी गई सारी जानकारी मिट जाएगी और पहला पेज खुलेगा।';
  @override
  String get keepGoing => 'जारी रखें';
  @override
  String get about => 'इस डेमो के बारे में';
  @override
  String get aboutPhone =>
      'स्क्रीन और हिसाब के नियम वही हैं जो Android ऐप v0.5.2 में हैं। फ़ोन नकली है: उसके UPI ऐप, '
      'नोटिफ़िकेशन एक्सेस और अलर्ट बनाए हुए हैं। iPhone में कोई ऐप दूसरे ऐप के अलर्ट नहीं पढ़ सकता, और '
      'iPhone ऐप अभी जारी नहीं हुआ है।';
  @override
  String get aboutSarvam =>
      'यहाँ Sarvam के जवाब पहले से तैयार उदाहरण हैं। मुफ़्त ट्रायल और अपनी key वाले विकल्प बिना असली '
      'ट्रायल अनुरोध या key के चलते हैं।';
  @override
  String get aboutGateway =>
      'यह बिल्ड एक गेटवे से जुड़ा है। एक्सेस कोड डालने पर आपके मंज़ूर किए संदेश सच में Sarvam तक जाते हैं।';
  @override
  String get aboutData =>
      'सब कुछ इस पेज की मेमोरी में रहता है और पेज दोबारा खोलने पर मिट जाता है। नमूना हफ़्ता सही दिखे, इसलिए '
      'तारीख़ 22 नवंबर 2026 रहती है, और महीने के भुगतान जोड़ने पर आगे बढ़ती है।';
  @override
  String get close => 'बंद करें';

  @override
  String alertFrom(String app) => '$app का नमूना अलर्ट';
  @override
  String get alertKept =>
      'PaisaPilot दुकान, रकम, समय और रेफ़रेंस रखता है और यह टेक्स्ट हटा देता है। यह अलर्ट बनाया हुआ है।';
  @override
  String get readAlert => 'यह अलर्ट पढ़ें';
  @override
  String alertsOff(String app) =>
      'नकली फ़ोन पर $app के अलर्ट बंद हैं, इसलिए PaisaPilot इसे नहीं पढ़ता।';
  @override
  String get allowAndRead => 'अलर्ट चालू करके पढ़ें';
  @override
  String get notNow => 'अभी नहीं';
  @override
  String alertRead(String amount, String shop) => '$shop पर $amount पढ़ा गया।';
  @override
  String get alertIgnored => 'छोड़ दिया गया। यह पेमेंट नहीं है।';

  @override
  String get accessTitle => 'नोटिफ़िकेशन एक्सेस';
  @override
  String get accessPretend =>
      'यह Android की Settings के पेज की जगह दिखाया गया है। इससे आपके डिवाइस पर कुछ नहीं बदलता।';
  @override
  String get accessSwitch => 'नोटिफ़िकेशन एक्सेस दें';
  @override
  String get allowTitle => 'PaisaPilot को नोटिफ़िकेशन पढ़ने दें?';
  @override
  String get allowDetail =>
      'असली फ़ोन पर इससे PaisaPilot को हर ऐप के नोटिफ़िकेशन दिख सकते हैं, नाम और संदेश भी। PaisaPilot '
      'सिर्फ़ आपके चालू किए पेमेंट ऐप के नोटिफ़िकेशन पढ़ता है।';
  @override
  String get allow => 'अनुमति दें';
  @override
  String get deny => 'अनुमति न दें';
  @override
  String get backToApp => 'PaisaPilot पर वापस जाएँ';
}
