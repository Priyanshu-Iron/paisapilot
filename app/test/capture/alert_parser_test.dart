import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/domain/entry.dart';

const allowed = 'com.example.pay';
final at = DateTime.parse('2026-11-22T11:05:00+05:30');

Entry? read(String text, {String source = allowed}) => AlertParser(
  allowedSources: {allowed},
  newId: () => 'id-1',
).parse(source: source, text: text, receivedAt: at);

void main() {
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
}
