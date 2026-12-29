import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/ui/strings.dart';

void main() {
  for (final (s, screenshot, recording) in [
    (Strings.english, 'screenshot', 'recording'),
    (Strings.hindi, 'स्क्रीनशॉट', 'रिकॉर्डिंग'),
  ]) {
    test('the $screenshot promise says what Sarvam can be sent, and that it is seen first', () {
      for (final text in [s.aiPromise, s.assistantConsent, s.approvalBody]) {
        final said = text.toLowerCase();
        expect(said, contains(screenshot));
        expect(said, contains(recording));
        expect(text, contains('Send once'));
      }
    });
  }

  test('the promise covers what alerts became, and what Sarvam may do with it', () {
    for (final s in [Strings.english, Strings.hindi]) {
      for (final text in [s.aiPromise, s.assistantConsent]) {
        expect(
          text,
          contains(s == Strings.english ? 'come from payment alerts' : 'पेमेंट अलर्ट से आए'),
        );
        expect(text, contains(s == Strings.english ? 'train its models' : 'मॉडल को सिखा सकता है'));
      }
      expect(s.broadAccess, contains('Send once'));
    }
  });

  test('nothing in the app claims a period that Sarvam doesn’t promise', () {
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      for (final line in file.readAsLinesSync().where((l) => l.contains(RegExp('45 (days|दिन)')))) {
        // It is Document AI's default. Another of Sarvam's pages says otherwise, so it never
        // stands alone.
        expect(line, contains(RegExp('no end date|अंतिम तारीख')), reason: file.path);
        expect(line, contains(RegExp('default|डिफ़ॉल्ट')), reason: file.path);
      }
    }
  });

  test('reading a bank app doesn’t promise that nothing can ever be sent', () {
    // A shop, amount and time go to Prism if the person asks it about two similar payments.
    expect(Strings.english.bankConsentBody, contains('Nothing is sent unless you approve it'));
    expect(Strings.hindi.bankConsentBody, contains('आपकी मंज़ूरी के बिना कुछ नहीं भेजा जाता'));
  });
}
