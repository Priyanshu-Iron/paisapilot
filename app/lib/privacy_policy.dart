/// The privacy policy, in the two languages somebody has checked. It is compiled in, so it can be
/// read offline. `dart run tool/privacy_page.dart` writes the same words to the website, and a test
/// fails if the two differ.
library;

/// Goes up when the policy changes in a way people have to be told about. Everyone then reads a
/// notice once, and whoever has payment alerts on is asked again.
const privacyVersion = 1;

/// When the text last changed, and the first version of the app it fits.
const policyDate = (english: '29 December 2026', hindi: '29 दिसंबर 2026');
const policyFrom = 'v0.5.4';

String policyDated({required bool hindi}) => hindi
    ? 'आखिरी बदलाव ${policyDate.hindi} को। PaisaPilot $policyFrom और उसके बाद के लिए।'
    : 'Last changed on ${policyDate.english}. For PaisaPilot $policyFrom and later.';

/// A line that starts with “• ” is an item in a list.
typedef PolicySection = ({String title, List<String> text});

const englishPolicy = <PolicySection>[
  (
    title: 'In short',
    text: [
      '• Your ledger is encrypted and kept on your phone. There’s no account and no bank login. There are no ads and no analytics or tracking. We don’t have a copy of your ledger.',
      '• Reading payment alerts is optional and Android only. It stays off until you agree. It happens on your phone, and the text of an alert is never saved to storage or sent.',
      '• Sarvam’s AI is optional and off until you choose it. You see each thing before it goes, and it goes only when you tap Send once.',
      '• We can’t control or take back what Sarvam has received. How long it keeps it depends on the Sarvam product and the account’s settings.',
      '• PaisaPilot is a beta. For now, please use it with made-up payments only.',
    ],
  ),
  (
    title: 'What PaisaPilot keeps on your phone',
    text: [
      'Your ledger holds what you add or let PaisaPilot read: the shop or person, amount, time, payment app, reference and category of each payment. It also holds your goal, plans, corrections, remembered shops, bank balances you enter and settings. We use these to show your spending and help you save.',
      'The ledger is an encrypted database. Its key is in your phone’s secure storage. An alert you mark as not a transaction stays in the ledger, hidden, so that it isn’t added again.',
      'A few things are kept outside the encrypted ledger, in storage that other apps can’t open:',
      '• Screenshots and PDFs that are waiting to be read. They go once they’re read, when you remove them, or the first time you open the app after 7 days.',
      '• The lines your home-screen widgets show. They have amounts only if you turn that on, and never a shop or a name.',
      '• Which payment apps you turned on, counts of alerts that were missed, and your reminder and notification settings.',
      '• A recording, in a temporary file while you record. It’s deleted when you stop. If the app is closed first, it’s deleted the next time the app starts.',
      'Your own Sarvam key, a trial pass or an access code is kept in your phone’s secure storage. CSV and Excel statements, their passwords, and messages you share or paste are read in memory and not kept. Only the payments you add from them are.',
    ],
  ),
  (
    title: 'Payment alerts on Android',
    text: [
      'If you agree, PaisaPilot reads payment alerts to add payments for you. It does this even when the app is closed.',
      'Android’s notification access is broad. It passes the notifications of every app to PaisaPilot. PaisaPilot first checks which app sent one, and ignores it unless you turned that app on. You can choose from 10 payment and bank apps, and all of them start off.',
      'For an app you turned on, it looks at the text on your phone and keeps the shop or person, amount, time, reference and app of a payment. It drops the rest, including passwords and one-time codes.',
      'While the app is closed, up to 50 alerts with their text can wait in the phone’s memory for up to 24 hours. They are never saved to storage, logged or sent.',
      'If you turned alerts on in an earlier version, updating doesn’t stop them. PaisaPilot keeps reading the apps you had turned on until you answer its notice about this, or turn them off in Settings. If a share, a link or a widget opens the app, the notice waits until the next time the app starts.',
      'What PaisaPilot took from an alert is then part of your ledger. If you ask Sarvam about your payments, details that came from alerts can be sent, as the next part explains. The text of the alert never is.',
    ],
  ),
  (
    title: 'What can be sent, if you choose Sarvam',
    text: [
      'Each of these needs its own Send once. You see the whole message, each file, or how long the recording is first.',
      '• A category suggestion sends 1 to 5 general words that you pick from a list.',
      '• A plan sends 3 choices that you pick from lists.',
      '• Ask your money sends facts rounded to the nearest 5 percent: the share of your spending in each category, whether it went up or repeats, how much isn’t sorted yet, and how far along your goal is. It has no amounts, shops or dates, and doesn’t name health, study or bills.',
      '• Reading screenshots or PDFs sends the whole file, with every name, UPI ID and balance in it. A locked PDF goes unlocked, without its password.',
      '• Writing down a recording sends up to 30 seconds of sound, with every voice in it.',
      '• Reading a list aloud sends its names and amounts. This has its own switch, which starts off.',
      '• Comparing payments that may be the same sends the name, amount, direction, date, time and source of each, for up to 10 pairs.',
      'These are never sent: the text of alerts, messages you share or paste, CSV and Excel statements, passwords, and your ledger as a whole.',
      'If you choose the free trial, the app also contacts our server to start or check the trial, and to wake it when you open a page that can send something. Those requests have nothing about you or your ledger in them.',
    ],
  ),
  (
    title: 'Who receives it',
    text: [
      '• Sarvam, an AI company in India (Axonwise Private Limited). It processes what you send and returns an answer. Its own policy is at www.sarvam.ai/privacy-policy.',
      '• With your own Sarvam key, the app sends straight to api.sarvam.ai, and your agreement with Sarvam applies. We never receive your key or what you send.',
      '• With the free trial, it goes through our server, which runs at Render in Singapore. The server passes your request to Sarvam from memory. It doesn’t store or log what’s in it.',
      '• Our server stores counts of requests, and for each trial a hash of its pass, its last day and how many requests it used. To limit misuse, it also holds scrambled IP addresses in memory until it restarts.',
      '• Render can see your IP address when the app contacts our server, and may keep its own logs.',
      'We don’t sell your data or give it to anyone else.',
    ],
  ),
  (
    title: 'How long it’s kept',
    text: [
      '• On your phone: until you delete it, use Erase everything or uninstall the app.',
      '• On our server: what you send isn’t kept. The counts and trial hashes have no set end date. They don’t say who you are, so we can’t look yours up.',
      '• At Sarvam: its own pages don’t agree. Its Document AI page, about screenshots and PDFs, says files and results are kept for 45 days by default. Its page about account settings says data is kept with no end date until the account’s owner sets a period. Its privacy policy says 30 days after last access by default. We can’t tell which one applies. PaisaPilot doesn’t ask Sarvam to delete a file after reading it.',
      '• Training: Sarvam’s privacy policy says it uses what it receives to train its models unless the account opts out.',
      'With your own key, check both in your Sarvam account. For the free trial, the account is ours, and we haven’t confirmed how these two are set. So we can’t promise that Sarvam deletes what you send in a trial by a certain day, or that it won’t train its models on it.',
    ],
  ),
  (
    title: 'Your choices',
    text: [
      '• You can say no to all of this. Adding expenses by hand, statements in CSV or Excel, totals and plans work offline.',
      '• To stop alerts, turn off the app or turn on Pause in Settings. To take back Android’s access as well, tap Change or remove access there.',
      '• To stop using Sarvam, choose Stay offline in Settings. You can delete your key there too.',
      '• You can refuse the microphone and notifications, or take them back in Android’s settings.',
      '• You can see and correct every entry in the app. Ones that were read for you can also be removed one by one.',
      '• Erase everything deletes the ledger, waiting files, widget lines, settings, keys and passes from this phone. It doesn’t remove Android’s notification access, and it can’t delete what Sarvam already has. For your own key, ask Sarvam.',
    ],
  ),
  (
    title: 'Permissions',
    text: [
      '• Notification access reads payment alerts, only if you give it.',
      '• The microphone records what you spent, only when you tap Start recording.',
      '• Notifications show your reminder and questions about payments, only if you turn them on.',
      '• Internet is for Sarvam and the free trial. Starting after a reboot sets your reminder again.',
      'PaisaPilot has no permission to read SMS, contacts, location or calls, or to use the camera or accessibility access. It never asks for your bank password, UPI PIN or one-time code.',
    ],
  ),
  (
    title: 'Security and its limits',
    text: [
      'Requests to Sarvam and our server are encrypted on the way. PaisaPilot asks Android and iPhone to leave its data out of backups. We haven’t checked that on an iPhone.',
      'PaisaPilot has no lock of its own, so anyone who can unlock your phone can open it. If you lose the phone, we can’t recover your ledger. No app can promise perfect security.',
    ],
  ),
  (
    title: 'This website and the web demos',
    text: [
      'The website has no cookies, ads or analytics from us, and it doesn’t send us anything you enter. It’s hosted by GitHub, which can see your IP address and may keep its own logs.',
      'The web demo keeps what you type only until you reload the page, and sends nothing to Sarvam. The missed payments page sends the name of a made-up sample to our server when you tap Send once. With an access code it can also send a file or recording that you choose, as described above.',
    ],
  ),
  (
    title: 'Changes and questions',
    text: [
      'If we change how your data is used, we’ll change this page and its date, and the app will tell you before you go on. An update never turns on alerts or Sarvam for you.',
      'PaisaPilot is an open-source project on GitHub. Ask a question at github.com/Priyanshu-Iron/paisapilot/issues. That page is public, so please leave out payment details. To report a security problem privately, use github.com/Priyanshu-Iron/paisapilot/security.',
    ],
  ),
];

const hindiPolicy = <PolicySection>[
  (
    title: 'संक्षेप में',
    text: [
      '• आपका हिसाब एन्क्रिप्ट होकर आपके फ़ोन पर रहता है। कोई अकाउंट या बैंक लॉगिन नहीं है। न विज्ञापन हैं, न एनालिटिक्स या ट्रैकिंग। हमारे पास आपके हिसाब की कॉपी नहीं है।',
      '• पेमेंट अलर्ट पढ़ना ज़रूरी नहीं है और सिर्फ़ Android पर होता है। आपकी सहमति तक यह बंद रहता है। यह काम आपके फ़ोन पर होता है, और अलर्ट का टेक्स्ट कभी स्टोरेज में सेव नहीं होता, न भेजा जाता है।',
      '• Sarvam का AI ज़रूरी नहीं है और आपके चुनने तक बंद रहता है। हर चीज़ भेजने से पहले आपको दिखती है, और तभी जाती है जब आप Send once दबाएँ।',
      '• Sarvam को जो मिल चुका है, उस पर हमारा नियंत्रण नहीं है और हम उसे वापस नहीं ले सकते। वह उसे कितने समय तक रखता है, यह Sarvam के प्रॉडक्ट और अकाउंट की सेटिंग पर निर्भर है।',
      '• PaisaPilot अभी बीटा है। फ़िलहाल इसे सिर्फ़ बनावटी पेमेंट के साथ इस्तेमाल करें।',
    ],
  ),
  (
    title: 'PaisaPilot आपके फ़ोन पर क्या रखता है',
    text: [
      'आपके हिसाब में वह रहता है जो आप जोड़ते हैं या PaisaPilot को पढ़ने देते हैं: हर पेमेंट की दुकान या व्यक्ति, रकम, समय, पेमेंट ऐप, रेफ़रेंस और कैटेगरी। इसमें आपका लक्ष्य, योजनाएँ, सुधार, याद रखी गई दुकानें, आपका डाला हुआ बैंक बैलेंस और सेटिंग भी रहती हैं। इनसे हम आपका खर्च दिखाते हैं और बचत में मदद करते हैं।',
      'हिसाब एक एन्क्रिप्टेड डेटाबेस में है। उसकी चाबी आपके फ़ोन के सुरक्षित स्टोरेज में रहती है। जिस अलर्ट को आप लेन-देन नहीं बताते हैं, वह हिसाब में छिपा रहता है, ताकि वह दोबारा न जुड़े।',
      'कुछ चीज़ें एन्क्रिप्टेड हिसाब के बाहर रहती हैं, ऐसे स्टोरेज में जिसे दूसरे ऐप नहीं खोल सकते:',
      '• वे स्क्रीनशॉट और PDF जो पढ़े जाने का इंतज़ार कर रहे हैं। पढ़े जाने पर, आपके हटाने पर, या 7 दिन के बाद पहली बार ऐप खोलने पर ये मिट जाते हैं।',
      '• होम स्क्रीन के विजेट पर दिखने वाली लाइनें। इनमें रकम तभी होती है जब आप उसे चालू करें, और दुकान या नाम कभी नहीं।',
      '• आपने कौन-से पेमेंट ऐप चालू किए, छूटे हुए अलर्ट की गिनती, और आपके रिमाइंडर और नोटिफ़िकेशन की सेटिंग।',
      '• रिकॉर्डिंग, रिकॉर्ड होते समय एक अस्थायी फ़ाइल में। रोकते ही यह मिट जाती है। ऐप पहले बंद हो जाए, तो अगली बार ऐप शुरू होने पर मिटती है।',
      'आपकी Sarvam key, ट्रायल पास या एक्सेस कोड फ़ोन के सुरक्षित स्टोरेज में रहता है। CSV और Excel स्टेटमेंट, उनके पासवर्ड, और आपके शेयर या पेस्ट किए संदेश सिर्फ़ मेमोरी में पढ़े जाते हैं और रखे नहीं जाते। उनसे जो पेमेंट आप जोड़ते हैं, सिर्फ़ वे रहते हैं।',
    ],
  ),
  (
    title: 'Android पर पेमेंट अलर्ट',
    text: [
      'आप सहमत हों, तो PaisaPilot पेमेंट अलर्ट पढ़कर आपके पेमेंट अपने आप जोड़ता है। ऐप बंद होने पर भी यह काम चलता है।',
      'Android का नोटिफ़िकेशन एक्सेस बहुत व्यापक है। इससे हर ऐप के नोटिफ़िकेशन PaisaPilot तक पहुँचते हैं। PaisaPilot पहले देखता है कि नोटिफ़िकेशन किस ऐप का है, और अगर आपने वह ऐप चालू नहीं किया है तो उसे छोड़ देता है। आप 10 पेमेंट और बैंक ऐप में से चुन सकते हैं, और शुरू में सभी बंद रहते हैं।',
      'चालू किए गए ऐप का टेक्स्ट यह आपके फ़ोन पर देखता है और पेमेंट की दुकान या व्यक्ति, रकम, समय, रेफ़रेंस और ऐप का नाम रखता है। बाकी सब छोड़ देता है, पासवर्ड और एक बार के कोड भी।',
      'ऐप बंद हो, तो ज़्यादा से ज़्यादा 50 अलर्ट अपने टेक्स्ट के साथ 24 घंटे तक फ़ोन की मेमोरी में रुक सकते हैं। वे कभी स्टोरेज में सेव, लॉग या भेजे नहीं जाते।',
      'अगर आपने किसी पुराने वर्शन में अलर्ट चालू किए थे, तो अपडेट करने से वे बंद नहीं होते। जब तक आप इस बारे में PaisaPilot की सूचना का जवाब न दें या सेटिंग में उन्हें बंद न करें, वह आपके चालू किए ऐप के अलर्ट पढ़ता रहता है। अगर ऐप किसी शेयर, लिंक या विजेट से खुले, तो यह सूचना ऐप के अगली बार शुरू होने तक रुकती है।',
      'अलर्ट से जो जानकारी ली गई, वह फिर आपके हिसाब का हिस्सा है। अगर आप अपने पेमेंट के बारे में Sarvam से पूछते हैं, तो अलर्ट से आई जानकारी भेजी जा सकती है, जैसा अगले हिस्से में बताया है। अलर्ट का टेक्स्ट कभी नहीं भेजा जाता।',
    ],
  ),
  (
    title: 'Sarvam चुनने पर क्या भेजा जा सकता है',
    text: [
      'इनमें से हर एक के लिए अलग से Send once दबाना होता है। पहले आपको पूरा संदेश, हर फ़ाइल, या रिकॉर्डिंग की लंबाई दिखती है।',
      '• कैटेगरी के सुझाव के लिए 1 से 5 सामान्य शब्द जाते हैं, जो आप सूची से चुनते हैं।',
      '• योजना के लिए 3 विकल्प जाते हैं, जो आप सूचियों से चुनते हैं।',
      '• “Ask your money” में 5 प्रतिशत के नज़दीकी अंक तक ये बातें जाती हैं: हर कैटेगरी में खर्च का हिस्सा, वह बढ़ा है या बार-बार होता है, कितना खर्च अभी किसी कैटेगरी में नहीं है, और आप अपने लक्ष्य के कितने पास हैं। इसमें रकम, दुकान या तारीख नहीं होती, और सेहत, पढ़ाई या बिल का नाम नहीं होता।',
      '• स्क्रीनशॉट या PDF पढ़वाने पर पूरी फ़ाइल जाती है, उसमें दिखने वाले हर नाम, UPI ID और बैलेंस के साथ। लॉक की हुई PDF खुलकर जाती है, अपने पासवर्ड के बिना।',
      '• रिकॉर्डिंग लिखवाने पर 30 सेकंड तक की आवाज़ जाती है, उसमें आई हर आवाज़ के साथ।',
      '• सूची बोलकर सुनने पर उसके नाम और रकम जाते हैं। इसका अपना स्विच है, जो शुरू में बंद रहता है।',
      '• एक जैसे लगने वाले पेमेंट की तुलना में हर पेमेंट का नाम, रकम, दिशा, तारीख, समय और स्रोत जाता है, ज़्यादा से ज़्यादा 10 जोड़ों के लिए।',
      'ये कभी नहीं भेजे जाते: अलर्ट का टेक्स्ट, आपके शेयर या पेस्ट किए संदेश, CSV और Excel स्टेटमेंट, पासवर्ड, और आपका पूरा हिसाब।',
      'मुफ़्त ट्रायल चुनने पर ऐप हमारे सर्वर से भी संपर्क करता है: ट्रायल शुरू करने या जाँचने के लिए, और कुछ भेज सकने वाला पेज खोलने पर सर्वर को जगाने के लिए। इन अनुरोधों में आपके या आपके हिसाब के बारे में कुछ नहीं होता।',
    ],
  ),
  (
    title: 'यह किसे मिलता है',
    text: [
      '• Sarvam को, जो भारत की एक AI कंपनी है (Axonwise Private Limited)। वह आपकी भेजी चीज़ पर काम करके जवाब लौटाती है। उसकी अपनी पॉलिसी www.sarvam.ai/privacy-policy पर है।',
      '• अपनी Sarvam key के साथ ऐप सीधे api.sarvam.ai को भेजता है, और Sarvam के साथ आपका समझौता लागू होता है। आपकी key या भेजी हुई चीज़ हमें कभी नहीं मिलती।',
      '• मुफ़्त ट्रायल में यह हमारे सर्वर से होकर जाता है, जो सिंगापुर में Render पर चलता है। सर्वर आपका अनुरोध मेमोरी से ही Sarvam को भेजता है। उसमें जो है, उसे वह सेव या लॉग नहीं करता।',
      '• हमारा सर्वर अनुरोधों की गिनती रखता है, और हर ट्रायल के पास का हैश, उसका आखिरी दिन और इस्तेमाल हुए अनुरोध। दुरुपयोग रोकने के लिए वह बदले हुए रूप में IP पते भी मेमोरी में रखता है, जब तक वह दोबारा शुरू न हो।',
      '• ऐप जब हमारे सर्वर से संपर्क करता है, तो Render आपका IP पता देख सकता है और अपने लॉग रख सकता है।',
      'हम आपका डेटा बेचते नहीं और किसी और को नहीं देते।',
    ],
  ),
  (
    title: 'यह कब तक रहता है',
    text: [
      '• आपके फ़ोन पर: जब तक आप उसे मिटाएँ नहीं, “सब कुछ मिटाएँ” न चुनें या ऐप न हटाएँ।',
      '• हमारे सर्वर पर: आपकी भेजी चीज़ नहीं रखी जाती। गिनती और ट्रायल के हैश की कोई तय अंतिम तारीख नहीं है। उनसे पता नहीं चलता कि आप कौन हैं, इसलिए हम आपका रिकॉर्ड खोज नहीं सकते।',
      '• Sarvam के पास: उसके अपने पेज एक जैसी बात नहीं कहते। स्क्रीनशॉट और PDF वाला Document AI का पेज कहता है कि फ़ाइलें और नतीजे डिफ़ॉल्ट रूप से 45 दिन रखे जाते हैं। अकाउंट सेटिंग वाला पेज कहता है कि जब तक अकाउंट का मालिक अवधि तय न करे, डेटा बिना अंतिम तारीख के रखा जाता है। उसकी प्राइवेसी पॉलिसी कहती है कि डिफ़ॉल्ट अवधि आखिरी इस्तेमाल के बाद 30 दिन है। हम नहीं बता सकते कि इनमें से कौन-सी बात लागू होती है। PaisaPilot पढ़ने के बाद Sarvam से फ़ाइल मिटाने को नहीं कहता।',
      '• मॉडल को सिखाना: Sarvam की प्राइवेसी पॉलिसी कहती है कि अकाउंट मना न करे तो वह मिली हुई चीज़ों से अपने मॉडल को सिखाता है।',
      'अपनी key के साथ ये दोनों बातें अपने Sarvam अकाउंट में देख लें। मुफ़्त ट्रायल का अकाउंट हमारा है, और हमने अभी पक्का नहीं किया है कि उसमें ये दोनों कैसे तय हैं। इसलिए हम वादा नहीं कर सकते कि ट्रायल में भेजी चीज़ Sarvam किसी तय दिन तक मिटा देगा, या उससे अपने मॉडल को नहीं सिखाएगा।',
    ],
  ),
  (
    title: 'आपके विकल्प',
    text: [
      '• आप इन सबको मना कर सकते हैं। खुद लिखकर खर्च जोड़ना, CSV या Excel स्टेटमेंट, कुल और योजनाएँ इंटरनेट के बिना चलती हैं।',
      '• अलर्ट रोकने के लिए सेटिंग में वह ऐप बंद करें या रोकने का स्विच चालू करें। Android का एक्सेस भी वापस लेने के लिए वहीं “एक्सेस बदलें या हटाएँ” दबाएँ।',
      '• Sarvam का इस्तेमाल रोकने के लिए सेटिंग में ऑफ़लाइन रहना चुनें। अपनी key भी वहीं मिटा सकते हैं।',
      '• आप माइक्रोफ़ोन और नोटिफ़िकेशन को मना कर सकते हैं, या Android की Settings में वापस ले सकते हैं।',
      '• ऐप में आप हर एंट्री देख और सुधार सकते हैं। जो एंट्री आपके लिए पढ़ी गई हैं, उन्हें एक-एक करके हटा भी सकते हैं।',
      '• “सब कुछ मिटाएँ” इस फ़ोन से हिसाब, इंतज़ार में रखी फ़ाइलें, विजेट की लाइनें, सेटिंग, key और पास मिटाता है। इससे Android का नोटिफ़िकेशन एक्सेस नहीं हटता, और Sarvam के पास जो पहुँच चुका है वह नहीं मिटता। अपनी key से भेजी चीज़ों के लिए Sarvam से कहें।',
    ],
  ),
  (
    title: 'अनुमतियाँ',
    text: [
      '• नोटिफ़िकेशन एक्सेस से पेमेंट अलर्ट पढ़े जाते हैं, सिर्फ़ तब जब आप इसे दें।',
      '• माइक्रोफ़ोन आपका बोला हुआ खर्च रिकॉर्ड करता है, सिर्फ़ तब जब आप रिकॉर्डिंग शुरू करें।',
      '• नोटिफ़िकेशन आपका रिमाइंडर और पेमेंट के सवाल दिखाते हैं, सिर्फ़ तब जब आप इन्हें चालू करें।',
      '• इंटरनेट Sarvam और मुफ़्त ट्रायल के लिए है। फ़ोन दोबारा चालू होने पर ऐप आपका रिमाइंडर फिर से लगाता है।',
      'PaisaPilot के पास SMS, संपर्क, लोकेशन या कॉल पढ़ने की, और कैमरा या एक्सेसिबिलिटी एक्सेस इस्तेमाल करने की अनुमति नहीं है। यह आपसे बैंक का पासवर्ड, UPI PIN या एक बार का कोड कभी नहीं माँगता।',
    ],
  ),
  (
    title: 'सुरक्षा और उसकी सीमाएँ',
    text: [
      'Sarvam और हमारे सर्वर को जाने वाले अनुरोध रास्ते में एन्क्रिप्टेड रहते हैं। PaisaPilot, Android और iPhone से अपना डेटा बैकअप से बाहर रखने को कहता है। iPhone पर हमने इसकी जाँच नहीं की है।',
      'PaisaPilot का अपना कोई लॉक नहीं है, इसलिए जो आपका फ़ोन खोल सकता है वह इसे भी खोल सकता है। फ़ोन खो जाए, तो हम आपका हिसाब वापस नहीं ला सकते। कोई भी ऐप पूरी सुरक्षा का वादा नहीं कर सकता।',
    ],
  ),
  (
    title: 'यह वेबसाइट और वेब डेमो',
    text: [
      'वेबसाइट पर हमारी ओर से कोई कुकी, विज्ञापन या एनालिटिक्स नहीं है, और आप वहाँ जो डालते हैं वह हमें नहीं भेजा जाता। यह GitHub पर है, जो आपका IP पता देख सकता है और अपने लॉग रख सकता है।',
      'वेब डेमो में आपका लिखा हुआ सिर्फ़ पेज दोबारा लोड होने तक रहता है, और वह Sarvam को कुछ नहीं भेजता। छूटे हुए पेमेंट वाला पेज Send once दबाने पर एक बनावटी नमूने का नाम हमारे सर्वर को भेजता है। एक्सेस कोड हो, तो वह आपकी चुनी हुई फ़ाइल या रिकॉर्डिंग भी भेज सकता है, जैसा ऊपर बताया है।',
    ],
  ),
  (
    title: 'बदलाव और सवाल',
    text: [
      'अगर हम आपके डेटा के इस्तेमाल का तरीका बदलते हैं, तो यह पेज और इसकी तारीख बदलेंगे, और ऐप आपके आगे बढ़ने से पहले बताएगा। कोई अपडेट आपके लिए अलर्ट या Sarvam चालू नहीं करता।',
      'PaisaPilot, GitHub पर एक ओपन-सोर्स प्रोजेक्ट है। सवाल github.com/Priyanshu-Iron/paisapilot/issues पर पूछें। वह पेज सबको दिखता है, इसलिए पेमेंट की जानकारी न लिखें। सुरक्षा की समस्या निजी तौर पर बताने के लिए github.com/Priyanshu-Iron/paisapilot/security पर जाएँ।',
    ],
  ),
];
