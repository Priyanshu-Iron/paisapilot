import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/payment_app.dart';

void main() {
  PaymentApp app(String package, String name) => PaymentApp.of(package, name)!;

  test('app names are one short line with nothing hidden in them', () {
    const names = {
      'Kotak Bank': 'Kotak Bank',
      '  Kotak \n\t Bank  ': 'Kotak Bank',
      'Kotak\u0000Bank': 'Kotak Bank',
      'Kotak\u2028Bank': 'Kotak Bank',
      // Would show the rest of the line backwards.
      '\u202EknaB\u202C Kotak': 'knaB Kotak',
      'Ko\u200Btak\uFEFF': 'Kotak',
      '': null,
      ' \u200B\n': null,
      '\u200D': null,
      '***': null,
    };
    names.forEach((name, clean) => expect(cleanAppName(name), clean, reason: name));
    for (final other in [null, 7, true, <String>[]]) {
      expect(cleanAppName(other), isNull);
    }
  });

  test('joiners that Indian scripts need are kept', () {
    const name = 'क्\u200Dष पे';
    expect(cleanAppName(name), name);
  });

  test('a long name is cut to 40 characters without splitting one', () {
    expect(cleanAppName('x' * 500), 'x' * 40);
    expect(cleanAppName('a${'😀' * 60}'), 'a${'😀' * 39}');
  });

  test('cleaning a clean name changes nothing', () {
    for (final name in ['${'x' * 39} yz', 'Kotak \u202E Bank', 'a${'😀' * 60}']) {
      final once = cleanAppName(name);
      expect(cleanAppName(once), once);
    }
  });

  test('needs an Android package name and a name to show', () {
    expect(app('com.example.kotak', ' Kotak ').name, 'Kotak');
    for (final package in [
      null,
      7,
      '',
      'kotak',
      'com.',
      '.com.example',
      'com.1example',
      'com.example app',
      'com.example.kotak\n',
      'com.${'x' * 300}',
    ]) {
      expect(PaymentApp.of(package, 'Kotak'), isNull, reason: '$package');
    }
    expect(PaymentApp.of('com.example.kotak', ''), isNull);
  });

  test('survives JSON and skips what it can’t read', () {
    final kotak = app('com.example.kotak', 'Kotak Bank');
    final again = PaymentApp.fromJson(kotak.toJson())!;
    expect((again.package, again.name), ('com.example.kotak', 'Kotak Bank'));
    for (final other in [null, 'com.example.kotak', <String, Object?>{}]) {
      expect(PaymentApp.fromJson(other), isNull);
    }
  });

  test('Paid via offers each name once and never repeats a built-in one', () {
    expect(
      paidViaNames([
        app('com.example.kotak', 'Kotak Bank'),
        app('com.example.kotak.two', 'kotak bank'),
        app('com.example.fake', 'PHONEPE'),
        app('com.example.hdfc', 'HDFC Bank'),
      ]),
      ['Kotak Bank', 'HDFC Bank'],
    );
    expect(paidViaNames(const []), isEmpty);
  });

  group('an entry', () {
    Entry entry({PaymentPlatform platform = PaymentPlatform.otherUpi, String? paymentApp}) => Entry(
      id: 'e1',
      source: EntrySource.manual,
      at: DateTime.utc(2026, 11, 22),
      merchant: 'Tea Stall',
      amountPaise: 4000,
      kind: EntryKind.expense,
      status: EntryStatus.settled,
      paymentPlatform: platform,
      paymentApp: paymentApp,
    );

    test('shows the app’s own name, or the built-in one', () {
      expect(entry(paymentApp: 'Kotak Bank').paidVia, 'Kotak Bank');
      expect(entry().paidVia, 'Other UPI');
      expect(entry(platform: PaymentPlatform.paytm).paidVia, 'Paytm');
    });

    test('keeps the name through JSON and leaves the field out when there is none', () {
      final saved = entry(paymentApp: 'Kotak Bank').toJson();
      expect(saved['payment_app'], 'Kotak Bank');
      expect(Entry.fromJson(saved).paymentApp, 'Kotak Bank');
      expect(entry().toJson(), isNot(contains('payment_app')));
    });

    test('still says Other UPI to a version that doesn’t know the new field', () {
      final saved = entry(paymentApp: 'Kotak Bank').toJson()..remove('payment_app');
      expect(Entry.fromJson(saved).paidVia, 'Other UPI');
    });

    test('ignores a stored name that is damaged or belongs to another platform', () {
      final saved = entry().toJson();
      for (final damaged in [null, 7, '', ' \n ']) {
        expect(Entry.fromJson({...saved, 'payment_app': damaged}).paidVia, 'Other UPI');
      }
      final paytm = {...saved, 'payment_platform': 'paytm', 'payment_app': 'Kotak Bank'};
      expect(Entry.fromJson(paytm).paymentApp, isNull);
      expect(Entry.fromJson(paytm).paidVia, 'Paytm');
    });

    test('keeps the name through decisions, and replaces it with the platform', () {
      final kotak = entry(paymentApp: 'Kotak Bank');
      final decided = kotak.withDecision(category: Category.food);
      expect(decided.paidVia, 'Kotak Bank');
      expect(decided.withDecisionsOf(entry()).paidVia, 'Kotak Bank');
      expect(kotak.withDecision(paymentPlatform: PaymentPlatform.paytm).paidVia, 'Paytm');
    });
  });
}
