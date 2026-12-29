import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/domain/entry.dart';

import '../fake_android.dart' show kotak811;
import '../shared.dart' show sharedDir;

const allowed = 'com.example.pay';
final at = DateTime.parse('2026-11-22T11:05:00+05:30');

final parser = AlertParser(allowedSources: {allowed}, newId: () => 'id-1');

Entry? read(String text, {String source = allowed}) =>
    parser.parse(source: source, text: text, receivedAt: at);

void main() {
  test('only exact allowlisted packages supply Paid via, never text or merchant', () {
    const packages = {
      'com.phonepe.app': PaymentPlatform.phonePe,
      'com.google.android.apps.nbu.paisa.user': PaymentPlatform.googlePay,
      'net.one97.paytm': PaymentPlatform.paytm,
      'in.org.npci.upiapp': PaymentPlatform.bhim,
      'com.phonepe.app.extra': PaymentPlatform.unknown,
      'COM.PHONEPE.APP': PaymentPlatform.unknown,
      allowed: PaymentPlatform.unknown,
    };
    const text = '₹60 paid to PAYTM PHONEPE via Google Pay.';
    expect(read(text, source: 'com.phonepe.app'), isNull);
    final selected = AlertParser(allowedSources: packages.keys.toSet(), newId: () => 'test');
    for (final MapEntry(key: package, value: platform) in packages.entries) {
      final entry = selected.parse(source: package, text: text, receivedAt: at)!;
      expect(entry.source, EntrySource.alert);
      expect(entry.paymentPlatform, platform);
    }
  });

  test('reconciliation fills a missing platform and preserves a known one', () {
    final original = read('₹30 payment to EXAMPLE is pending.')!;
    final settled = read('₹30 paid to EXAMPLE.')!
        .withDecision(paymentPlatform: PaymentPlatform.bhim);
    final combined = reconcile(original, settled);
    expect(combined.paymentPlatform, PaymentPlatform.bhim);
    expect(reconcile(combined, original).paymentPlatform, PaymentPlatform.bhim);
    expect(
      reconcile(
        combined,
        settled.withDecision(paymentPlatform: PaymentPlatform.paytm),
      ).paymentPlatform,
      PaymentPlatform.bhim,
    );
  });

  test('an update to a payment the person renamed is still about that payment', () {
    final pending = read('₹30 payment to EXAMPLE is pending.')!.withDecision(merchant: 'Chai');
    final settled = read('₹30 paid to EXAMPLE.')!;
    for (final now in [
      reconcile(pending, settled),
      placeInNotification(settled, [pending]),
    ]) {
      expect((now.merchant, now.recordedMerchant), ('Chai', 'Example'));
      expect((now.status, now.conflicting), (EntryStatus.settled, false));
    }
  });

  test('reads a settled purchase', () {
    final e = read('₹120.00 paid to SRI PRINT POINT via UPI. UPI Ref 512345678901.')!;
    expect(e.amountPaise, 12000);
    expect(e.merchant, 'Sri Print Point');
    expect(e.kind, EntryKind.expense);
    expect(e.status, EntryStatus.settled);
    expect(e.reference, '512345678901');
    expect(e.source, EntrySource.alert);
    expect(e.at, at);
  });

  test('a payment address is never a name, and doesn’t hide the one after it', () {
    for (final (text, name) in [
      ('Rs 99 debited to VPA asha@okbank (UPI Ref No 512345678901)', unknownPayee),
      ('Rs 99 debited to VPA asha@okbank ASHA REED (UPI Ref No 512345678901)', 'Asha Reed'),
    ]) {
      expect(read(text)!.merchant, name, reason: text);
    }
  });

  test('only complete numeric references survive, separately from the name', () {
    for (final label in [
      'UTR',
      'UPI UTR No.:',
      'UTR Number -',
      'UPI Ref. No.',
      'Reference ID#',
      'Txn ID:',
    ]) {
      final e = read('You paid ₹73 to Mira Fern $label 072000000001')!;
      expect(e.reference, '072000000001', reason: label);
      expect(e.merchant, 'Mira Fern');
      expect(e.direction, PaymentDirection.outgoing);
      expect(e.kind, EntryKind.unknown);
    }
    for (final other in [
      'UTR 12345',
      'UTR 123456789012345678901',
      'UTR 123456-AB',
      'Ref 123456@fiction',
      'Ref account 12345678',
      'account 123456789',
      'UPI ID 123456789',
    ]) {
      final e = read('You sent ₹73 to mira.fern@fiction. $other')!;
      expect(e.reference, isNull, reason: other);
      expect(e.merchant, unknownPayee);
      expect(e.toJson().toString(), isNot(contains('fiction')));
    }
  });

  test('explicit recipient phrases are incoming even though they include sent or paid', () {
    for (final text in [
      'Mira Fern sent you ₹73',
      'Mira Fern has paid you ₹73',
      'Mira Fern paid you ₹73',
      '₹73 paid to you by Mira Fern',
      'Payment received from Mira Fern ₹73',
    ]) {
      final e = read(text)!;
      expect(
        (e.direction, e.kind, e.merchant, e.conflicting),
        (PaymentDirection.incoming, EntryKind.income, 'Mira Fern', false),
        reason: text,
      );
    }
  });

  const receipt = 'MIRA FERN has sent ₹73 to your bank account FICTIONAL BANK-9876';

  test('a bank receipt identifies only its direct sender, with or without a title', () {
    for (final parts in [
      [receipt],
      ['Money received', receipt],
      ['Money received\n$receipt'],
      ['Money received $receipt'],
      ['Mira Fern sent Rs. 73.00 to your bank account'],
      ['  MIRA   FERN has SENT INR 73 TO YOUR BANK   ACCOUNT XX9876  '],
    ]) {
      final e = parser.parse(source: allowed, text: parts.join(' '), parts: parts, receivedAt: at)!;
      expect(
        (e.direction, e.kind, e.status, e.amountPaise, e.merchant, e.conflicting, e.reference),
        (
          PaymentDirection.incoming,
          EntryKind.income,
          EntryStatus.settled,
          7300,
          'Mira Fern',
          false,
          null,
        ),
        reason: parts.toString(),
      );
    }
  });

  test('only a labelled reference survives the bank and account details', () {
    final e = read('$receipt by Example Branch. UPI ID 123456789. UTR 720000000001')!;
    expect(e.reference, '720000000001');
    expect(e.merchant, 'Mira Fern');
    final stored = e.toJson().toString().toLowerCase();
    for (final part in ['fictional', 'bank', '9876', 'branch', '123456789', 'has sent']) {
      expect(stored, isNot(contains(part)));
    }
  });

  test('a receipt cannot turn a prefix, identifier or negation into a sender', () {
    for (final prefix in [
      'Alert: MIRA FERN has',
      'MIRA FERN has not',
      'MIRA FERN never',
      'mira@fiction',
      'A/C XX9876 MIRA FERN has',
      'One Two Three Four Five has',
    ]) {
      final e = read('$prefix sent ₹73 to your bank account by Fictional Bank')!;
      expect(e.merchant, unknownPayee, reason: prefix);
    }
    for (final negative in ['has not', 'never', 'hasn’t']) {
      final e = read('Mira Fern $negative sent ₹73 to your bank account')!;
      expect((e.status, e.conflicting), (EntryStatus.failed, false));
    }
    final disputed = read('Money received\nMira Fern has not sent ₹73 to your bank account')!;
    expect((disputed.status, disputed.conflicting), (EntryStatus.failed, true));
  });

  test('the explicit recipient covers only its own sent verb', () {
    for (final text in [
      'You sent ₹73 to Mira Fern',
      'You sent ₹73 to your bank account',
      'Mira Fern sent ₹73 to your bank',
      'Mira Fern sent ₹73 to another bank account',
    ]) {
      final e = read(text)!;
      expect((e.direction, e.conflicting), (PaymentDirection.outgoing, false), reason: text);
    }
    for (final text in [
      '$receipt and ₹73 debited',
      'You paid ₹73\n$receipt',
      '$receipt. You sent ₹73 to Mira Fern',
      'Money received\nYou sent ₹73 to Mira Fern',
    ]) {
      final e = read(text)!;
      expect(
        (e.direction, e.kind, e.conflicting, e.merchant),
        (PaymentDirection.unknown, EntryKind.unknown, true, unknownPayee),
        reason: text,
      );
    }
    for (final title in ['OTP', 'Payment request', 'Fraud warning', 'Cashback offer']) {
      expect(read('$title\n$receipt'), isNull);
    }
  });

  test('a debit to a food place is a purchase, and one to a person still isn’t', () {
    for (final (name, kind) in [
      ('SHARMA JUICE CORNER', EntryKind.expense),
      ('CHAAP MAHA', EntryKind.expense),
      ('BRIYANI HOUSE', EntryKind.expense),
      ('BIRYANI HOUSE', EntryKind.expense),
      ('FERN DHABA', EntryKind.expense),
      ('NEEM MOMOS', EntryKind.expense),
      ('FERN SWEETS', EntryKind.expense),
      ('NEEM TEA POINT', EntryKind.expense),
      ('SWIGGY', EntryKind.expense),
      ('MIRA FERN', EntryKind.unknown),
      ('ASHA TEA', EntryKind.unknown),
      ('ASHA HOUSE', EntryKind.unknown),
      ('ASHA PETROL', EntryKind.unknown),
    ]) {
      for (final text in [
        'Rs 60 debited from a/c XX1234 to $name via UPI. Ref 512345678901',
        'You paid ₹60 to $name. UPI Ref 512345678901',
        'Sent Rs.60 from a/c XX1234 to $name. UPI Ref 512345678901',
      ]) {
        expect(read(text)?.kind, kind, reason: text);
      }
    }
  });

  test('a bare success does not imply a purchase, and a mixed line cannot choose a side', () {
    expect(read('Payment successful ₹73')!.kind, EntryKind.unknown);
    expect(read('₹73 paid via UPI')!.kind, EntryKind.unknown);
    expect(read('You transferred ₹73 to Mira Fern')!.kind, EntryKind.transfer);
    for (final text in [
      'You paid ₹73 to Mira Fern and received ₹73 from Mira Fern',
      '₹73 received and ₹73 debited',
      '₹73 paid\nYou received ₹73',
      '₹73 sent to Mira Fern UTR 720000000001, ₹73 received UTR 720000000002',
    ]) {
      final e = read(text)!;
      expect(
        (e.conflicting, e.kind, e.direction, e.reference, e.merchant),
        (true, EntryKind.unknown, PaymentDirection.unknown, null, unknownPayee),
      );
    }
  });

  test('fraud warnings and payment prompts are not payment records', () {
    for (final text in [
      'Fraud alert: ₹73 paid to Test Store?',
      'Suspicious payment of ₹73',
      'Tap to pay ₹73',
      '₹73 sent? Report scam',
      'Tickets cost ₹73',
    ]) {
      expect(read(text), isNull, reason: text);
      expect(parser.looksLikePayment(text), isFalse);
    }
  });

  test('a negative verb is not a second, positive result', () {
    for (final text in [
      '₹100 could not be paid to TEST CAFE',
      '₹100 couldn’t be sent to TEST CAFE',
      'Refund of ₹40 from TEST CAFE was not credited',
      '₹40 was not refunded by TEST CAFE',
    ]) {
      final e = read(text)!;
      expect((e.status, e.conflicting), (EntryStatus.failed, false), reason: text);
    }
  });

  test('a refund needs affirmative settlement', () {
    for (final text in [
      'Refund initiated ₹40',
      'Refund of ₹40 from TEST CAFE',
      'Refund of ₹40 successfully initiated',
      'Your refund of ₹40 may be credited soon',
      'Reversal of ₹40',
      'Refund of ₹40 has not yet been credited',
      'Payment successful ₹40. Refund available',
      '₹40 is being refunded',
    ]) {
      final e = read(text)!;
      expect((e.kind, e.status), (EntryKind.refund, EntryStatus.unknown), reason: text);
    }
    for (final text in ['₹40 refunded by TEST CAFE', '₹40 reversed', 'Refund of ₹40 received']) {
      final e = read(text)!;
      expect((e.kind, e.status), (EntryKind.refund, EntryStatus.settled), reason: text);
    }
  });

  const variants = {
    'Rs. 1,808 debited from a/c XX1234 to BANYAN BASKET on 21-11-26. Ref no 512345678902': (
      'Banyan Basket',
      180800,
      EntryKind.expense,
      EntryStatus.settled,
    ),
    'INR 80 payment to GULMOHAR METRO is pending. UPI Ref 512345678903': (
      'Gulmohar Metro',
      8000,
      EntryKind.expense,
      EntryStatus.pending,
    ),
    'Payment of ₹308 to BANYAN BASKET failed. UPI Ref 512345678904': (
      'Banyan Basket',
      30800,
      EntryKind.expense,
      EntryStatus.failed,
    ),
    'Refund of ₹20 from BANYAN BASKET credited to your account. Ref 512345678905': (
      'Banyan Basket',
      2000,
      EntryKind.refund,
      EntryStatus.settled,
    ),
    'You received ₹500 from ASHA. UPI Ref 512345678906': (
      'Asha',
      50000,
      EntryKind.income,
      EntryStatus.settled,
    ),
    'You sent ₹400 to ASHA. UPI Ref 512345678907': (
      'Asha',
      40000,
      EntryKind.unknown,
      EntryStatus.settled,
    ),
    '₹500 debited from a/c XX1234 and credited to BANYAN BASKET. Ref 512345678910': (
      'Banyan Basket',
      50000,
      EntryKind.expense,
      EntryStatus.settled,
    ),
    'You have been paid ₹500 by ASHA. Ref 512345678911': (
      'Asha',
      50000,
      EntryKind.income,
      EntryStatus.settled,
    ),
    'Payment to NEEM CAFÉ of ₹250 failed. Your account was not debited': (
      'Neem Café',
      25000,
      EntryKind.expense,
      EntryStatus.failed,
    ),
    'Payment of ₹120 to SRI PRINT POINT was not successful': (
      'Sri Print Point',
      12000,
      EntryKind.expense,
      EntryStatus.failed,
    ),
    '₹200 added to your wallet. Ref 512345678908': (
      'Wallet top-up',
      20000,
      EntryKind.topUp,
      EntryStatus.settled,
    ),
  };
  variants.forEach((text, expected) {
    test('reads "${text.split('.').first}"', () {
      final e = read(text)!;
      expect((e.merchant, e.amountPaise, e.kind, e.status), expected);
    });
  });

  group('a fuel shop', () {
    test('that was paid is a purchase, however its name is written', () {
      for (final name in [
        'FERN PETROLEUM',
        'fern petroleum',
        'Fern Petroleums',
        'FERN PETROL PUMP',
        'FERN PETROL BUNK',
        'FERN FUEL STATION',
        'Fern Fuels',
        'FERN PETROLEUM PRODUCTS',
      ]) {
        final e = read('₹500.00 paid to $name via UPI. UPI Ref 512345678901.')!;
        expect(
          (e.merchant.toLowerCase(), e.kind, e.direction, e.status, e.conflicting),
          (
            name.toLowerCase(),
            EntryKind.expense,
            PaymentDirection.outgoing,
            EntryStatus.settled,
            false,
          ),
          reason: name,
        );
      }
    });

    test('is not read into another word or a person', () {
      for (final text in [
        '₹500 paid to PETROLEUMWALA ASHA',
        '₹500 paid to ASHA FUELWALA',
        '₹500 paid to ASHA for petrol',
        '₹500 paid to PETROL PUMP ASHA',
        '₹500 paid to ASHA PETROL',
        'You sent ₹500 to ASHA. Note: petroleum',
      ]) {
        expect(read(text)!.kind, EntryKind.unknown, reason: text);
      }
    });

    test('that didn’t end in a purchase is never one', () {
      for (final (text, kind, status) in [
        ('₹500 repaid to FERN PETROLEUM', EntryKind.transfer, EntryStatus.settled),
        ('You transferred ₹500 to FERN PETROLEUM', EntryKind.transfer, EntryStatus.settled),
        ('₹500 payment to FERN PETROLEUM is pending', EntryKind.expense, EntryStatus.pending),
        ('Payment of ₹500 to FERN PETROLEUM failed', EntryKind.expense, EntryStatus.failed),
        (
          'Refund of ₹500 from FERN PETROLEUM credited to your account',
          EntryKind.refund,
          EntryStatus.settled,
        ),
        ('You received ₹500 from FERN PETROLEUM', EntryKind.income, EntryStatus.settled),
      ]) {
        final e = read(text)!;
        expect((e.kind, e.status), (kind, status), reason: text);
      }
    });
  });

  test('keeps a payment it cannot classify for review instead of guessing', () {
    final e = read('UPI transaction of ₹75 at CORNER POINT. Ref 512345678909')!;
    expect(e.kind, EntryKind.unknown);
    expect(e.status, EntryStatus.unknown);
  });

  test('never reads an app that was not selected', () {
    expect(read('₹120 paid to SRI PRINT POINT', source: 'com.example.chat'), isNull);
  });

  const ignored = {
    'one-time password': '482913 is your OTP to pay ₹120 to SRI PRINT POINT. Do not share it.',
    'promotion': 'Get ₹50 cashback when you pay ₹120 or more. Offer ends today!',
    'payment request': 'ASHA has requested ₹400 from you. Tap to pay.',
    'upcoming autopay': '₹199 will be debited tomorrow for your subscription.',
    'balance': 'Your a/c XX1234 balance is ₹9,120.50',
    'no amount': 'Payment to SRI PRINT POINT successful',
    'two amounts paid': '₹120 paid to SRI PRINT POINT and ₹80 paid to TEA STALL',
  };
  ignored.forEach((name, text) {
    test('ignores $name', () => expect(read(text), isNull));
  });

  test('the same amount mentioned twice is one amount', () {
    final e = read(
      'Paid ₹120. ₹120.00 debited from a/c XX1234 to SRI PRINT POINT. Ref 512345678901',
    )!;
    expect(e.amountPaise, 12000);
    expect(e.merchant, 'Sri Print Point');
  });

  test('an amount that can’t be read is not hidden by one that can', () {
    expect(read('₹120 paid to SRI PRINT POINT. ₹120.505 debited'), isNull);
  });

  const hindi = {
    'a payment': '₹120 का भुगतान SRI PRINT POINT को किया गया। Ref 512345678901',
    'a failed payment': 'SRI PRINT POINT को ₹120 का भुगतान विफल हुआ।',
    'a transfer': 'आपने ASHA को ₹400 भेजे।',
    'a payment in रु.': 'रु. 120 का भुगतान SRI PRINT POINT को किया गया',
    'a payment in रुपये': '120 रुपये का भुगतान SRI PRINT POINT को किया गया',
    'a payment in Hindi digits': '₹१२० का भुगतान SRI PRINT POINT को किया गया',
    'a debit with a balance': 'आपके खाते से ₹120 कट गए। शेष ₹5,000',
    'a payment with a PIN warning': '₹120 का भुगतान सफल। अपना UPI पिन किसी को न बताएं।',
    'a debit mixed with English': '₹120 debited. SRI PRINT POINT को भुगतान विफल',
  };
  hindi.forEach((name, text) {
    test('does not guess at $name in Hindi, but knows it was missed', () {
      expect(read(text), isNull);
      expect(parser.looksLikePayment(text), isTrue);
    });
  });

  const missed = {
    'two different amounts': '₹120 paid to SRI PRINT POINT and ₹80 paid to TEA STALL',
    'an amount it can’t read': '₹120.505 paid to SRI PRINT POINT',
    'the amount in words': '120 rupees paid to SRI PRINT POINT',
    'a reward added on': '₹120 paid to SRI PRINT POINT. You won ₹10 cashback',
    'a mandate': 'Rs 199 debited from a/c XX1234 for TUNE BOX UPI mandate',
  };
  missed.forEach((name, text) {
    test('knows it missed a payment with $name', () {
      expect(read(text), isNull);
      expect(parser.looksLikePayment(text), isTrue);
    });
  });

  const notPayments = {
    'a one-time password': '482913 is your OTP to pay ₹120 to SRI PRINT POINT. Do not share it.',
    'a Hindi one-time password': '₹120 के भुगतान के लिए आपका ओटीपी 482913 है। साझा न करें।',
    'a Hindi offer': '₹500 के भुगतान पर ₹50 का कैशबैक पाएं',
    'a Hindi request': 'ASHA ने ₹400 के भुगतान का अनुरोध किया है',
    'a Hindi upcoming debit': '₹199 का भुगतान कल होगा',
    'a Hindi debit that has not happened': 'आपके खाते से ₹199 डेबिट किए जाएंगे',
    'a Hindi balance': 'खाते में उपलब्ध शेष राशि ₹9,120.50 है',
    'a Hindi request in other words': 'ASHA ने आपसे ₹400 मांगे हैं',
    'a mandate that has not run': 'UPI mandate: ₹199 to be debited on 5 Jan',
    'a reward for paying later': 'Get ₹50 cashback on your next payment of ₹500',
    'a promotion': 'Get ₹50 cashback when you pay ₹120 or more. Offer ends today!',
    'an upcoming debit': '₹199 will be debited tomorrow for your subscription.',
    'a balance': 'Your a/c XX1234 balance is ₹9,120.50. Last payment on 21 Nov.',
    'a message without an amount': 'Your payment settings were updated',
    'an amount without a payment': 'A train ticket costs ₹120 or ₹140',
    'a Hindi word that only contains a payment word': '₹120 और ₹140 की टिकटें',
  };
  notPayments.forEach((name, text) {
    test('$name is not a missed payment', () {
      expect(read(text), isNull);
      expect(parser.looksLikePayment(text), isFalse);
    });
  });

  test('agrees with Kotlin about which lost alerts could be payments', () {
    // `PaymentWordsTest.kt` reads the same file.
    final rows = File('${sharedDir.path}/golden/alert_kinds.tsv')
        .readAsLinesSync()
        .where((line) => !line.startsWith('#'))
        .map((line) => line.split('\t'));
    expect(rows.length, greaterThan(30));
    for (final [kind, text] in rows) {
      final matters = read(text) != null || parser.looksLikePayment(text);
      expect(matters ? 'payment' : 'other', kind, reason: text);
    }
  });

  test('does not keep account digits, payment addresses or the alert text', () {
    const text =
        'Rs 120 debited from a/c XX9876 to asha.rao@examplebank SRI PRINT POINT. Bal Rs 5,000. Ref 512345678901';
    final stored = read(text)!.toJson().toString();
    for (final secret in ['9876', 'asha.rao', 'examplebank', '5,000', '500000', 'debited']) {
      expect(stored, isNot(contains(secret)));
    }
  });

  test('uses a placeholder when no payee is readable', () {
    expect(read('₹120 debited via UPI. Ref 512345678901')!.merchant, 'Unknown payee');
  });

  group('a bank app', () {
    Entry? bank(String title, [String body = '']) => AlertParser(
      allowedSources: AlertParser.sources,
      newId: () => 'bank',
    ).parse(source: kotak811, text: '$title $body'.trim(), parts: [title, body], receivedAt: at);

    test('debit is one payment out, with nothing about the account kept', () {
      final e = bank('₹73.00 paid to MIRA FERN', 'Amount debited from XX1234. Check out details.')!;
      expect(e.amountPaise, 7300);
      expect(e.merchant, 'Mira Fern');
      expect((e.direction, e.status), (PaymentDirection.outgoing, EntryStatus.settled));
      expect(e.kind, EntryKind.unknown, reason: 'a name alone does not say what it was for');
      expect(e.conflicting, isFalse);
      // The account can be used from any UPI app, so the bank can't say which one it was.
      expect(e.paymentPlatform, PaymentPlatform.unknown);
      expect(e.toJson().toString(), isNot(contains('1234')));
      expect(e.alertSource, kotak811, reason: 'who reported it is known all the same');
    });

    test('is known by the app Android named, never by what the text says', () {
      final e = bank('₹73.00 paid to MIRA FERN via PhonePe', 'YONO SBI. Debit card XX1234.')!;
      expect(e.alertSource, kotak811);
      expect(e.paymentPlatform, PaymentPlatform.unknown);
    });

    test('debit still counts when the bank adds what to do if it wasn’t you', () {
      for (final tail in [
        'Not you? Report fraud on 1800 000 0000',
        'If this was not done by you, report the unauthorised transaction.',
        'Not done by you? Block your card.',
      ]) {
        final e = bank('₹73.00 paid to MIRA FERN', 'Amount debited from XX1234. $tail');
        expect((e?.amountPaise, e?.merchant, e?.status), (7300, 'Mira Fern', EntryStatus.settled));
      }
    });

    test('card purchase ignores the limit that is left', () {
      final e = bank('₹73.00 spent at GULMOHAR STORE', 'Avl limit: ₹41,000.00')!;
      expect((e.amountPaise, e.kind), (7300, EntryKind.expense));
    });

    const notPayments = {
      'a loan advert': ('Need money?', 'Get ₹5,00,000 credited to your account in minutes.'),
      'a pre-approved loan': ('Pre-approved loan', '₹2,00,000 can be credited today. Apply now!'),
      'an instant loan': ('Instant loan', 'Up to ₹2,00,000 credited to your account.'),
      'money off': ('Weekend deal', '₹100 off on your next UPI payment'),
      'a contest': ('Pay and win', 'Make a UPI payment of ₹100 and win a scooter'),
      'cashback': ('Kotak811', 'Pay ₹500 by UPI and get ₹50 cashback'),
      'a deposit advert': ('Grow your savings', 'Open an FD of ₹10,000 and earn 7% interest'),
      'a new payment limit': ('Limit updated', 'Your UPI payment limit is now ₹1,00,000'),
      'a balance': ('Account update', 'Available balance in a/c XX1234 is ₹5,432.10'),
      'a password': ('OTP', '482913 is your OTP to pay ₹73 to MIRA FERN'),
      'a request': ('Payment request', 'MIRA FERN has requested ₹73. Tap to pay.'),
      'a debit to come': ('AutoPay', '₹73 will be debited on 5 Jan for TUNE BOX'),
      'a bill': ('Card bill', 'Your bill of ₹2,340 is due on 5 Jan. Pay now.'),
    };
    notPayments.forEach((name, alert) {
      test('$name is neither a payment nor a miss', () {
        expect(bank(alert.$1, alert.$2), isNull);
        expect(parser.looksLikePayment('${alert.$1} ${alert.$2}'), isFalse);
      });
    });

    group('needs money to have moved', () {
      // Seen on a phone. It is only an advert, with nothing private in it.
      const title = '₹500 gift voucher awaits';
      const body = 'Transfer over \$1,000 via Kotak Remit & earn your gift voucher. T&C apply';

      test('so a voucher for transferring money is neither a payment nor a miss', () {
        for (final (title, body) in [
          (title, body),
          (title, ''),
          (title, '$body $body'),
          (title, 'Transfer over \$1,000 via Kotak Re…'),
          ('', 'Transfer ₹500 now via Kotak Remit'),
          ('', '$title $body'),
        ]) {
          expect(bank(title, body), isNull, reason: '$title|$body');
          expect(parser.looksLikePayment('$title $body'), isFalse, reason: '$title|$body');
        }
      });

      test('and a voucher that was paid for is a payment', () {
        for (final (text, payee) in [
          ('₹500 paid to FERN GIFTS for a gift voucher', 'Fern Gifts'),
          (
            'Rs 500 debited from a/c XX1234 to FERN GIFT VOUCHERS on 28-12-26. Ref no 512345678921',
            'Fern Gift Vouchers',
          ),
        ]) {
          final e = bank('Kotak811', text)!;
          expect((e.amountPaise, e.merchant), (50000, payee), reason: text);
          expect((e.direction, e.status), (PaymentDirection.outgoing, EntryStatus.settled));
        }
      });

      test('and an advert after a payment doesn’t hide it', () {
        final e = bank('Kotak811', 'Rs 640 debited from a/c XX1234 to ASHA REED. $body')!;
        expect((e.amountPaise, e.merchant, e.status), (64000, 'Asha Reed', EntryStatus.settled));
        final text = 'Rs 640 debited from a/c XX1234 to ASHA REED. $title. $body';
        expect(bank('Kotak811', text), isNull, reason: 'either amount could be the payment');
        expect(parser.looksLikePayment(text), isTrue, reason: 'so the person is told');
      });

      test('and an unclear transfer to a person still waits in Review', () {
        for (final text in [
          'Transfer of Rs 500 to ASHA REED on 28-12-26',
          'Rs 500 debited from a/c XX1234 to ASHA REED',
          'Rs 500 sent to ASHA REED',
          'Rs 500 deducted from a/c XX1234 for UPI payment to ASHA REED',
          'UPI payment to ASHA REED: Rs 500 withdrawn from a/c XX1234',
        ]) {
          expect((bank('', text)!.kind, bank('', text)!.amountPaise), (EntryKind.unknown, 50000));
        }
      });

      test('and a voucher or reward isn’t money', () {
        for (final (title, body) in [
          ('You received a ₹500 gift voucher', ''),
          ('You received', 'a ₹500 gift voucher'),
          ('Your ₹500 voucher has been credited', 'T&C apply'),
          ('Congratulations!', '₹500 shopping voucher credited to your account'),
          ('Kotak811', 'A gift card worth ₹500 has been added for you'),
          ('Kotak811', 'You have received a reward of ₹50'),
          ('Kotak811', '₹50 reward credited'),
          ('Kotak811', 'Get ₹50 cashback credited to your bank account'),
          ('Kotak811', 'Up to ₹50 cashback credited to your bank account'),
          ('Kotak811', '₹50 cashback will be credited to your bank account'),
        ]) {
          expect(bank(title, body), isNull, reason: '$title|$body');
          expect(parser.looksLikePayment('$title $body'), isFalse, reason: '$title|$body');
        }
      });

      test('unless it is money that reached the bank account', () {
        for (final (text, paise) in [
          ('₹50 cashback credited to your bank account', 5000),
          ('Cashback of Rs 50 has been credited to your a/c XX1234. Ref no 512345678941', 5000),
          ('Rs 50 cashback received in your a/c XX1234', 5000),
          ('Rs 50 reward credited to your a/c XX1234', 5000),
          ('₹500 voucher amount credited to your a/c XX1234', 50000),
          ('You received ₹500 from FERN GIFT CARDS', 50000),
          ('You received ₹500 from ASHA REED for a gift voucher', 50000),
        ]) {
          final e = bank('Kotak811', text)!;
          expect(
            (e.kind, e.direction),
            (EntryKind.income, PaymentDirection.incoming),
            reason: text,
          );
          expect((e.amountPaise, e.status), (paise, EntryStatus.settled), reason: text);
        }
      });

      test('and a reward for a payment leaves the payment as it is', () {
        final e = bank('Kotak811', 'Rs 640 spent at NEEM CAFE. You received a ₹500 gift voucher')!;
        expect((e.amountPaise, e.merchant, e.kind), (64000, 'Neem Cafe', EntryKind.expense));
        expect(e.conflicting, isFalse);
      });

      test('and money in is money in', () {
        final e = bank('Kotak811', 'Rs 500 credited to your a/c XX1234 by ASHA REED')!;
        expect((e.kind, e.direction), (EntryKind.income, PaymentDirection.incoming));
      });
    });

    test('debit with an advert attached is reported as missed, not dropped quietly', () {
      const text = '₹73.00 paid to MIRA FERN. Pre-approved loan for you. Apply now!';
      expect(bank(text), isNull);
      expect(parser.looksLikePayment(text), isTrue);
    });
  });
}
