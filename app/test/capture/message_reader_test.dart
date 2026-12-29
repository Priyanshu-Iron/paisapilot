import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/assistant/capture_client.dart';
import 'package:paisapilot/capture/message_reader.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/matching.dart';

import '../shared.dart';

/// Every message here is made up.
void main() {
  final now = DateTime.parse('2026-12-26T21:00:00+05:30');
  MessageRead? read(String text) => readMessage(text, now: now, batch: 'm1');

  group('a recharge or bill message', () {
    test('is one payment that nothing proves the person made', () {
      for (final (text, payee, paise) in [
        (
          'Recharge of Rs. 299.0 is successful for your Jio number 0000000000. '
              'Validity: 28 days. Transaction ID: BR000TEST0001',
          'Jio Recharge',
          29900,
        ),
        ('Your Airtel mobile has been recharged with Rs 199. Enjoy!', 'Airtel Recharge', 19900),
        ('Hi! Recharge successful. Pack: ₹349, 1.5GB/day till 20-Jan-27.', 'Recharge', 34900),
        ('Payment of Rs 640 received for your electricity bill. Thank you.', 'Bill payment', 64000),
        ('We have received your payment of Rs 500. Fern Broadband', 'Bill payment', 50000),
      ]) {
        final (:payment, :proven, :dayKnown) = read(text)!;
        expect(proven, isFalse, reason: text);
        expect(dayKnown, isFalse, reason: text);
        expect((payment.payee, payment.amountPaise), (payee, paise), reason: text);
        expect(payment.direction, PaymentDirection.outgoing, reason: text);
        expect(payment.source, EntrySource.message);
        expect(payment.status, EntryStatus.settled);
        expect(payment.reference, isNull, reason: 'an operator’s number isn’t a UPI reference');
        expect((IstDay.of(payment.at).toString(), payment.timeKnown), ('2026-12-26', false));
      }
    });

    test('with several amounts leaves the amount to the person', () {
      final found = read('Recharge of Rs 299 successful. Get Rs 50 off on your next one.')!;
      expect(found.payment.amountPaise, isNull);
    });

    test('that says money left an account is proven', () {
      final found = read(
        'Rs 299 debited from a/c XX1234 on 25-12-26 for Jio recharge. Ref no 512345678901',
      )!;
      expect(found.proven, isTrue);
      expect((found.payment.payee, found.payment.amountPaise), ('Jio Recharge', 29900));
      expect(found.payment.toEntry('a').kind, EntryKind.expense);
      expect(found.payment.reference, '512345678901');
    });

    test('that is an advert, a reminder, or didn’t go through isn’t a payment', () {
      for (final text in [
        'Recharge with Rs 299 and enjoy 2GB/day. Recharge now!',
        'Your Jio plan expires tomorrow. Recharge with Rs 299 to stay connected.',
        'Not recharged yet? Get unlimited calls for Rs 199.',
        'Your recharge of Rs 299 failed. The amount will be refunded in 3 days.',
        'Your recharge of Rs 299 is pending.',
        'Your electricity bill of Rs 640 is due on 5 Jan.',
        'Your Jio bill of Rs 499 has been generated.',
      ]) {
        expect(read(text), isNull, reason: text);
      }
    });
  });

  group('a recharge receipt with a labelled plan price', () {
    // Made up, but long and shaped like one. There is no currency sign anywhere.
    final receipt =
        'Recharge Successful!\nJio Number : 0000000000\nPlan Name : 29.00\n'
        'Transaction ID : BR000TEST0001\nBenefits : Data 2 GB, valid for 2 days. After that, speed '
        'may be reduced to 64 Kbps. Your data will be added to your current plan, and offers on '
        'your number are not affected.\n'
        'View details: https://www.example.com/r/abc123?plan=4999&number=0000000000&utm=recharge '
        'Download the app: https://example.com/app/${'x' * 500} '
        'To stop these messages, change your settings in the app. Never share your OTP with anyone.';

    test('is only a suggestion of what the person paid', () {
      final (:payment, :proven, :dayKnown) = read(receipt)!;
      expect((payment.payee, payment.amountPaise), ('Jio Recharge', 2900));
      expect((proven, dayKnown), (false, false));
      expect(payment.reference, isNull);
    });

    test('keeps no number, ID, link or text', () {
      final kept = '${read(receipt)!.payment.toEntry('a').toJson()}';
      for (final secret in ['0000', 'BR000', 'example', '4999', 'Benefits', 'Kbps', '64']) {
        expect(kept, isNot(contains(secret)));
      }
    });

    test('reads the price only from its own label', () {
      const start = 'Recharge successful! Jio Number: 0000000000. Transaction ID: 000012345678. ';
      for (final (said, paise) in [
        ('Plan Name : 29.00', 2900),
        ('Plan Name: 299', 29900),
        ('PLAN MRP - 1,299.00.', 129900),
        ('Plan Price : Rs 29.00', 2900),
        ('Plan Name : 29.00. Paid: Rs 29', 2900),
        // Not prices, or too many to tell.
        ('Plan Name : 2 GB/day', null),
        ('Plan Name : 1.5GB', null),
        ('Plan Name : 28 days', null),
        ('Plan Name : 0000000000', null),
        ('Plan Name : 12345678', null),
        ('Plan Name : 0.00', null),
        ('Plan Name : UNLIMITED 299', null),
        ('Plan Name : 29.00.12', null),
        ('Plan Name : 29.00. Get Rs 50 with your next one.', null),
        ('Plan Name : 29.00, MRP : 39.00', null),
        ('Validity : 28.00', null),
        ('29.00', null),
      ]) {
        final found = read('$start$said');
        expect(found, isNotNull, reason: said);
        expect(found!.payment.amountPaise, paise, reason: said);
        expect(found.proven, isFalse, reason: said);
      }
    });

    test('that didn’t happen, or only invites one, isn’t a payment', () {
      for (final text in [
        'Recharge failed. Jio Number : 0000000000, Plan Name : 29.00',
        'Recharge Successful? Not yet. Plan Name : 29.00. Status: pending',
        'Your recharge will be successful once you pay. Plan Name : 29.00',
        'Recharge not successful. Plan Name : 29.00',
        'Recharge now! Plan Name : 29.00. Benefits : 2 GB',
        'Your plan expires today. Plan Name : 29.00. Recharge to stay connected.',
        'Recharge successful only after you share OTP 482913. Plan Name : 29.00',
        '482913 is your one time password. Recharge successful. Plan Name : 29.00',
        'Your recharge is due. Plan Name : 29.00',
      ]) {
        expect(read(text), isNull, reason: text);
      }
    });

    test('that says the money left an account is proven by that, not by the label', () {
      final found = read('Rs 29 debited from a/c XX1234 for Jio recharge. Plan Name : 29.00')!;
      expect((found.proven, found.payment.amountPaise), (true, 2900));
    });
  });

  group('a card message', () {
    Entry entry(String text) => read(text)!.payment.toEntry('a');

    test('for a purchase is spending by card at that place', () {
      for (final text in [
        'INR 99 spent using your credit card at NEEM CAFE',
        'INR 99.00 spent using your Fern Bank Credit Card XX1234 at NEEM CAFE on 25-12-26. '
            'Avl Limit: INR 45,000.00',
        'Rs 99 was used on your card at NEEM CAFE',
        'Rs. 99 has been used on your debit card ending 1234 at NEEM CAFE on 25-12-26.',
        'Rs 99 spent on your Fern Bank card ending with 1234 at NEEM CAFE. '
            'Avl limit on card XX1234 is Rs 50,000. Not you? Call 0000000000',
        'Your credit card XX1234 was used for Rs 99 at NEEM CAFE on 25-12-26.',
        'Rs 99 debited from your debit card XX1234 at NEEM CAFE. Available balance as on '
            '25-12-26 is Rs 5,432.10',
        'Transaction of INR 99 on your credit card XX1234 at NEEM CAFE is successful. Total '
            'outstanding on card XX1234: INR 12,345.',
      ]) {
        final e = entry(text);
        expect(e.amountPaise, 9900, reason: text);
        expect(e.merchant, 'Neem Cafe', reason: text);
        expect(
          (e.kind, e.direction, e.status, e.conflicting),
          (EntryKind.expense, PaymentDirection.outgoing, EntryStatus.settled, false),
          reason: text,
        );
        expect(e.paymentPlatform, PaymentPlatform.card, reason: text);
        expect(read(text)!.proven, isTrue, reason: text);
      }
    });

    test('says Card only when the money can’t have gone through a UPI app', () {
      final e = entry('Rs 99 spent via UPI on your RuPay credit card at NEEM CAFE');
      expect((e.kind, e.paymentPlatform), (EntryKind.expense, PaymentPlatform.unknown));
    });

    test('for a refund or reversal is never spending or income', () {
      for (final text in [
        'Refund of Rs 99 from NEEM CAFE credited to your credit card XX1234',
        'Rs 99 refunded to your credit card by NEEM CAFE on 25-12-26',
        'Rs 99 has been reversed on your card XX1234 from NEEM CAFE',
      ]) {
        final e = entry(text);
        expect((e.kind, e.amountPaise), (EntryKind.refund, 9900), reason: text);
        expect(e.merchant, 'Neem Cafe', reason: text);
      }
      final both = entry('Rs 99 spent on your card XX1234 at NEEM CAFE has been reversed');
      final ledger = Ledger.resolve([both], rules: const {}, hints: hints);
      expect(ledger['a']!.contributionPaise, 0);
    });

    test('for paying the card’s bill is kept apart from spending and income', () {
      for (final (text, proven) in [
        ('Payment of Rs 5,000 received towards your credit card XX1234. Thank you.', false),
        ('Rs 5,000 credited to your credit card XX1234 on 25-12-26.', false),
        ('We have received your payment of Rs 5,000 for your credit card ending 1234', false),
        ('Rs 5,000 debited from a/c XX1234 towards credit card bill payment', true),
        ('Rs 5,000 debited from a/c XX1234 for credit card payment on 25-12-26', true),
        ('Rs 5,000 paid towards your Fern Bank credit card bill', false),
      ]) {
        final found = read(text)!;
        final e = found.payment.toEntry('a');
        expect((e.amountPaise, e.kind), (500000, EntryKind.unknown), reason: text);
        expect(e.merchant, 'Card bill payment', reason: text);
        expect(found.proven, proven, reason: text);
        final ledger = Ledger.resolve([e], rules: const {}, hints: hints);
        expect(ledger['a']!.contributionPaise, 0, reason: text);
        expect(ledger['a']!.review, ReviewReason.unclearType, reason: text);
      }
    });

    test('with only a limit, balance, bill, offer or password isn’t a payment', () {
      for (final text in [
        'Avl limit on card XX1234 is Rs 50,000',
        'Your credit card XX1234 has an available limit of INR 45,000 as on 25-12-26.',
        'Your credit card statement is ready. Total due Rs 5,000. Minimum due Rs 250.',
        'Payment of Rs 5,000 for your credit card is due on 5 Jan.',
        'Use your credit card at NEEM CAFE and get Rs 99 cashback.',
        '482913 is the OTP for Rs 99 at NEEM CAFE on your card XX1234.',
        'Rs 99 will be debited from your card XX1234 for NEEM CAFE',
        'Your credit card limit is now Rs 1,00,000',
      ]) {
        expect(read(text), isNull, reason: text);
      }
    });

    test('that was declined didn’t happen', () {
      final found = read('Transaction of Rs 99 on your card XX1234 at NEEM CAFE was declined');
      expect(found?.payment.status ?? EntryStatus.failed, EntryStatus.failed);
    });

    test('keeps no digit of the card', () {
      for (final card in [
        'card XX1234',
        'card ending 1234',
        'card ending with 1234',
        'card 1234',
      ]) {
        final kept = '${entry('Rs 99 spent on your credit $card at NEEM CAFE').toJson()}';
        expect(kept, isNot(contains('1234')), reason: card);
      }
    });

    group('and an alert about the same payment', () {
      Entry alert(PaymentPlatform platform, {String? reference, String at = '18:00'}) => Entry(
        id: 'alert',
        source: EntrySource.alert,
        paymentPlatform: platform,
        at: DateTime.parse('2026-12-25T$at:00+05:30'),
        merchant: platform == PaymentPlatform.unknown ? unknownPayee : 'Neem Cafe',
        amountPaise: 9900,
        kind: platform == PaymentPlatform.unknown ? EntryKind.unknown : EntryKind.expense,
        direction: PaymentDirection.outgoing,
        status: EntryStatus.settled,
        reference: reference,
      );
      const card = 'Rs 99 spent on your credit card at NEEM CAFE on 25-12-26. Ref no 512345678901';
      Match match(Entry known) => matchCandidates([
        read(card)!.payment,
      ], Ledger.resolve([known], rules: const {}, hints: hints)).single.$2;

      test('with the same reference is that payment', () {
        for (final platform in [PaymentPlatform.unknown, PaymentPlatform.phonePe]) {
          expect(match(alert(platform, reference: '512345678901')), isA<SamePayment>());
        }
      });

      test('without one is asked about, since a UPI app can charge a card', () {
        for (final platform in [PaymentPlatform.unknown, PaymentPlatform.phonePe]) {
          expect(match(alert(platform)), isA<MaybeSame>(), reason: '$platform');
        }
        expect(match(alert(PaymentPlatform.cash)), isA<NewPayment>());
      });

      test('that is recorded later is asked about too, whatever its time', () {
        for (final at in ['09:00', '22:30']) {
          for (final platform in [PaymentPlatform.unknown, PaymentPlatform.phonePe]) {
            // A bank alert alone waits for the person to say what it was for.
            final ledger = Ledger.resolve(
              [
                read(card)!.payment.toEntry('message'),
                alert(platform, at: at).withDecision(kind: EntryKind.expense),
              ],
              rules: const {},
              hints: hints,
            );
            final total = ledger.all.fold(0, (sum, r) => sum + r.contributionPaise);
            expect(total, 9900, reason: '$platform $at');
            expect(
              ledger.all.map((r) => r.review),
              contains(ReviewReason.possibleDuplicate),
              reason: '$platform $at',
            );
          }
        }
      });

      test('on another day, or with another reference, is another payment', () {
        final other = Entry(
          id: 'other',
          source: EntrySource.alert,
          paymentPlatform: PaymentPlatform.phonePe,
          at: DateTime.parse('2026-12-24T22:00:00+05:30'),
          merchant: 'Neem Cafe',
          amountPaise: 9900,
          kind: EntryKind.expense,
          direction: PaymentDirection.outgoing,
          status: EntryStatus.settled,
        );
        for (final known in [other, alert(PaymentPlatform.phonePe, reference: '512345678999')]) {
          final ledger = Ledger.resolve(
            [read(card)!.payment.toEntry('message'), known],
            rules: const {},
            hints: hints,
          );
          expect(ledger.all.fold(0, (sum, r) => sum + r.contributionPaise), 19800);
        }
      });
    });
  });

  group('a bank message', () {
    test('keeps its amount, day, reference and direction', () {
      final (:payment, :proven, :dayKnown) = read(
        'Rs. 1,808 debited from a/c XX1234 to BANYAN BASKET on 21-11-26. Ref no 512345678902',
      )!;
      expect((proven, dayKnown), (true, true));
      expect((payment.payee, payment.amountPaise), ('Banyan Basket', 180800));
      expect((payment.direction, payment.reference), (PaymentDirection.outgoing, '512345678902'));
      expect((IstDay.of(payment.at).toString(), payment.timeKnown), ('2026-11-21', false));
      final entry = payment.toEntry('a');
      expect((entry.kind, entry.paymentPlatform), (EntryKind.expense, PaymentPlatform.unknown));
      expect(entry.alertSource, isNull, reason: 'no app reported it');
    });

    test('doesn’t call money sent to a person spending', () {
      final entry = read('Rs 400 debited from a/c XX1234 to ASHA REED')!.payment.toEntry('a');
      expect((entry.kind, entry.direction), (EntryKind.unknown, PaymentDirection.outgoing));
    });

    test('keeps money in and refunds as they are', () {
      final income = read('Rs 500 credited to a/c XX1234 from ASHA REED')!.payment;
      expect(income.toEntry('a').kind, EntryKind.income);
      final refund = read('Refund of Rs 299 for your recharge credited to a/c XX1234')!.payment;
      expect(refund.toEntry('a').kind, EntryKind.refund);
    });

    test('is still read when it ends with safety advice', () {
      final found = read(
        'Rs 80 debited from a/c XX1234 to NEEM CAFE. Never share your OTP or PIN.',
      );
      expect(found!.payment.amountPaise, 8000);
    });

    test('that can’t be read for certain asks for the amount', () {
      final found = read('₹120 paid to SRI PRINT POINT and ₹80 paid to TEA STALL')!;
      expect((found.payment.amountPaise, found.proven), (null, true));
    });

    test('from tomorrow is taken as undated', () {
      expect(read('Rs 80 debited to NEEM CAFE on 27-12-26')!.dayKnown, isFalse);
    });
  });

  group('only what was surely bought is spending', () {
    Entry entry(String text) => read(text)!.payment.toEntry('a');

    test('a warning about a card doesn’t make a payment to a person a purchase', () {
      for (final text in [
        'Rs 500 paid to ASHA REED via UPI. Not you? Block your card by calling 0000000000',
        'Sent Rs.500.00 from Fern Bank a/c XX1234 to ASHA REED on 25-12-26. Ref 512345678901. '
            'Not you? SMS BLOCK CARD to 000',
        'Rs 500 debited from a/c XX1234 to ASHA REED. Manage your card in the app.',
      ]) {
        final e = entry(text);
        expect((e.kind, e.merchant), (EntryKind.unknown, 'Asha Reed'), reason: text);
        expect(e.paymentPlatform, PaymentPlatform.unknown, reason: text);
      }
    });

    test('money sent to a card is its bill', () {
      for (final text in [
        'Rs 5,000 paid to Fern Bank Credit Card via UPI',
        'Your payment of Rs 5,000 to FERN BANK CREDIT CARD was successful',
        'Rs 5,000 debited from a/c XX1234 to FERN CREDIT CARD on 25-12-26. Ref no 512345678901',
        'Rs 5,000 debited from a/c XX1234 to CRED CLUB for credit card on 25-12-26',
        'Rs 5,000 paid from Fern Bank to Fern Credit Card XX1234.',
      ]) {
        final e = entry(text);
        expect((e.kind, e.amountPaise), (EntryKind.unknown, 500000), reason: text);
        expect(e.merchant, 'Card bill payment', reason: text);
      }
    });

    test('a card is still what a purchase was paid with', () {
      for (final text in [
        'Rs 99 charged to your credit card at NEEM CAFE on 25-12-26',
        'Rs 99 at NEEM CAFE was charged to your credit card.',
        'Rs 99 paid at NEEM CAFE using your debit card XX1234',
        'Rs 99 paid to NEEM CAFE with your card. Not you? Call 0000000000',
      ]) {
        final e = entry(text);
        expect((e.kind, e.merchant), (EntryKind.expense, 'Neem Cafe'), reason: text);
        expect(e.paymentPlatform, PaymentPlatform.card, reason: text);
      }
    });

    test('cash from a machine waits, because it may be recorded again when it is spent', () {
      for (final text in [
        'Rs 2,000 debited at ATM MG ROAD on 25-12-26 with debit card XX1234',
        'Rs 2,000 withdrawn and debited from a/c XX1234 at FERN ATM on 25-12-26',
        'Cash withdrawal of Rs 2,000 debited from your debit card XX1234 at MG ROAD',
      ]) {
        expect(entry(text).kind, EntryKind.unknown, reason: text);
      }
    });

    test('a remark about a bill or recharge says nothing about a person', () {
      for (final text in [
        'Rs 640 debited from a/c XX1234 to ASHA REED for dinner bill on 25-12-26',
        'Rs 640 debited from a/c XX1234 to ASHA REED. Remark: recharge',
      ]) {
        expect((entry(text).kind, entry(text).merchant), (EntryKind.unknown, 'Asha Reed'));
      }
    });

    test('money received is never turned into money paid', () {
      for (final text in [
        'Payment received: Rs 500 from ASHA REED for electricity bill',
        'You received Rs 299 from ASHA REED for Jio recharge successfully',
        'You have received Rs 299 from ASHA REED for the bill',
      ]) {
        final e = entry(text);
        expect((e.kind, e.direction), (EntryKind.income, PaymentDirection.incoming), reason: text);
      }
    });

    test('an advert for a card, or the code for a payment, is no payment', () {
      for (final text in [
        'Your credit card can be used for Rs 50,000 at NEEM MART',
        'Your card can now be used for Rs 50,000 at NEEM MART',
        '482913 is the code for your payment of Rs 99 at NEEM CAFE. Do not share this OTP with '
            'anyone.',
        '482913 is your code for Rs 99 paid at NEEM CAFE.',
      ]) {
        expect(read(text), isNull, reason: text);
      }
    });

    test('what wasn’t charged, or came back, isn’t spending', () {
      for (final text in [
        'Rs 99 could not be charged to your card XX1234 at NEEM CAFE',
        'Rs 99 was not charged to your card XX1234 at NEEM CAFE',
        'Your card cannot be used for Rs 50,000 at NEEM MART',
        'Your card has not been used for Rs 50,000 at NEEM MART',
        'No fee is charged on purchases above Rs 5,000 at NEEM MART with your credit card',
      ]) {
        expect(read(text), isNull, reason: text);
      }
      for (final text in [
        'Rs 99 spent on your card XX1234 at NEEM CAFE. If not you, call 0000000000. '
            'Amount has been reversed',
        'Rs 99 spent on your card XX1234 at NEEM CAFE. Not you? Call 0000000000. '
            'Transaction declined',
        'Rs 99 spent on your card XX1234 at NEEM CAFE. The shop did not get it.',
      ]) {
        expect(entry(text).kind, EntryKind.unknown, reason: text);
      }
      expect(
        read(
          'Recharge of Rs 299 is successful. Transaction ID: BR000TEST0001. Not you? Call '
          '0000000000. Recharge reversed',
        ),
        isNull,
      );
    });

    test('a denial or a word about cash leaves money that came in as it is', () {
      for (final text in [
        'You received Rs 500 from ASHA REED. This cannot be changed.',
        'You received Rs 500 from ASHA REED at FERN ATM',
      ]) {
        final e = entry(text);
        expect((e.kind, e.direction), (EntryKind.income, PaymentDirection.incoming), reason: text);
      }
    });

    test('a payment to a person isn’t a purchase, whatever comes after it', () {
      for (final text in [
        'Rs 299 debited from a/c XX1234 to VPA asha.reed@okbank on 25-12-26. Remark: recharge',
        'Rs 299 debited from a/c XX1234 to 0000000000. Remark: recharge',
        'Rs 500 debited from a/c XX1234 to ASHA REED\nTo report call the number on the back of '
            'your card',
        'Rs 500 paid to ASHA REED via UPI - for disputes call number on your debit card',
        'Rs 299 debited from a/c XX1234 to JIO THOMAS for recharge',
      ]) {
        expect(entry(text).kind, EntryKind.unknown, reason: text);
        expect(entry(text).paymentPlatform, PaymentPlatform.unknown, reason: text);
      }
      final plan = entry('Rs 299 debited from a/c XX1234 to JIO PREPAID for recharge');
      expect(plan.kind, EntryKind.expense);
    });

    test('any payee that is a card waits', () {
      for (final text in [
        'Rs 5,000 paid to FERN CREDIT CARD A/C XX1234 using debit card XX5678',
        'Rs 5,000 paid from your debit card to FERN CARDS on 25-12-26',
        'Rs 5,000 paid to Fern Credit Card Services on 25-12-26',
        'Rs 5,000 debited from a/c XX1234 to FERN CARDS LTD on 25-12-26',
      ]) {
        final e = entry(text);
        expect((e.kind, e.amountPaise), (EntryKind.unknown, 500000), reason: text);
        expect(e.paymentPlatform, PaymentPlatform.unknown, reason: text);
      }
    });

    test('cash is known by its other names too', () {
      for (final text in [
        'Rs 2,000 debited from your debit card XX1234 at MG ROAD CASH WDL',
        'Cash advance of Rs 2,000 debited from your credit card at FERN BANK',
      ]) {
        expect(entry(text).kind, EntryKind.unknown, reason: text);
      }
    });

    test('a biller’s thanks isn’t money that came in', () {
      for (final text in [
        'Recharge of Rs 299 is successful. You have received 28 days of unlimited calls',
        'Payment of Rs 640 received from a/c XX1234 for your electricity bill. Thank you',
        'Received payment of Rs 499 from 0000000000 for your Airtel bill',
      ]) {
        final (:payment, :proven, dayKnown: _) = read(text)!;
        expect((payment.direction, proven), (PaymentDirection.outgoing, false), reason: text);
      }
      final sent = entry('Rs 500 received from a/c XX1234 for dinner bill');
      expect(sent.direction, PaymentDirection.incoming);
    });

    test('paise in the amount change nothing', () {
      for (final text in [
        'Payment of Rs 99.00 made at GULMOHAR BOOKS using your debit card XX1234',
        'Transaction of INR 99.00 on your credit card XX1234 at GULMOHAR BOOKS',
      ]) {
        final payment = read(text)!.payment;
        expect((payment.kind, payment.amountPaise), (EntryKind.expense, 9900), reason: text);
      }
    });

    test('advice about codes after a payment doesn’t hide it', () {
      for (final text in [
        'Recharge of Rs 299 is successful. Do not share the OTP with anyone',
        'Rs 99 debited from a/c XX1234 to NEEM CAFE. Do not share the OTP with anyone',
      ]) {
        expect(read(text), isNotNull, reason: text);
      }
      expect(
        read('Use 482913 for Rs 99 paid at NEEM CAFE. Do not share the OTP with anyone'),
        isNull,
      );
    });

    test('a refund with the reference of its purchase takes the money back', () {
      final bought = Entry(
        id: 'bought',
        source: EntrySource.alert,
        paymentPlatform: PaymentPlatform.googlePay,
        at: DateTime.parse('2026-12-25T18:00:00+05:30'),
        merchant: 'Neem Cafe',
        amountPaise: 9900,
        kind: EntryKind.expense,
        direction: PaymentDirection.outgoing,
        status: EntryStatus.settled,
        reference: '512345678901',
      );
      final known = Ledger.resolve([bought], rules: const {}, hints: hints);
      for (final text in [
        'UPI payment of Rs 99 to NEEM CAFE reversed on 25-12-26. Ref no 512345678901',
        'Rs 99 refunded to your credit card by NEEM CAFE on 25-12-26. Ref no 512345678901',
        'Refund of Rs 99 from NEEM CAFE sent to your bank account. Ref no 512345678901',
        'Refund of Rs 99 from NEEM CAFE credited to a/c XX1234. Ref no 512345678901',
      ]) {
        final payment = read(text)!.payment;
        expect(payment.direction, PaymentDirection.incoming, reason: text);
        expect(
          matchCandidates([payment], known).single.$2,
          isNot(isA<SamePayment>()),
          reason: text,
        );
        final after = Ledger.resolve(
          [bought, payment.toEntry('back')],
          rules: const {},
          hints: hints,
        );
        expect(after['back']!.state, isNot(EntryState.merged), reason: text);
      }
    });

    test('the day of a balance isn’t the day of the payment', () {
      final found = read(
        'As on 24-12-26 avl bal Rs 500. Rs 80 debited from a/c XX1234 to NEEM CAFE on 25-12-26',
      )!;
      expect(IstDay.of(found.payment.at).toString(), '2026-12-25');
    });
  });

  test('passwords, requests, offers and other words are never a payment', () {
    for (final text in [
      '482913 is your OTP to pay ₹73 to MIRA FERN. Do not share it with anyone.',
      'Use 482913 as the one time password for your Jio recharge of Rs 299. Recharge successful '
          'only after this.',
      'MIRA FERN has requested ₹73. Tap to pay.',
      'Get ₹5,00,000 credited to your account in minutes.',
      'Available balance in a/c XX1234 is ₹5,432.10',
      'See you at 5?',
      '',
      'Rs 80 debited to NEEM CAFE. ${'x' * 1600}',
    ]) {
      expect(read(text), isNull, reason: text);
    }
  });

  test('nothing that is kept holds an account number, phone number or the text', () {
    final kept =
        '${read('Rs 299 debited from a/c XX1234 for Jio recharge of 0000000000 by asha@okbank')!.payment.toEntry('a').toJson()}';
    for (final secret in ['1234', '0000000000', 'okbank', 'debited']) {
      expect(kept, isNot(contains(secret)));
    }
  });

  test('a debit and a credit that share a reference stay two records', () {
    final out = read('Rs 500 debited from a/c XX1234 to NEEM CAFE. Ref no 512345678901')!;
    final back = read('Rs 500 credited to a/c XX1234 from NEEM CAFE. Ref no 512345678901')!;
    final ledger = Ledger.resolve(
      [out.payment.toEntry('out'), back.payment.toEntry('back')],
      rules: const {},
      hints: hints,
    );
    expect(ledger.all.where((e) => e.state == EntryState.merged), isEmpty);
    expect(ledger['out']!.contributionPaise, 50000);
  });

  test('that stays so once v0.5.0 has saved them without the word for a message', () {
    Entry older(Entry e) => Entry.fromJson(e.toJson()..remove('from_message'));
    final out = read('Rs 500 debited from a/c XX1234 to NEEM CAFE. Ref no 512345678901')!;
    final back = read('Rs 500 credited to a/c XX1234 from NEEM CAFE. Ref no 512345678901')!;
    final ledger = Ledger.resolve(
      [older(out.payment.toEntry('out')), older(back.payment.toEntry('back'))],
      rules: const {},
      hints: hints,
    );
    expect(ledger['out']!.contributionPaise, 50000);
    expect(ledger['back']!.contributionPaise, 0);
  });

  test('the gateway is told a name that it knows', () {
    final body = pairsBody([(read(_bank)!.payment, read(_bank)!.payment.toEntry('a'))]);
    expect('"source":"manual"'.allMatches(body), hasLength(2));
    expect(body, isNot(contains('message')));
  });
}

const _bank = 'Rs 80 debited from a/c XX1234 to NEEM CAFE on 25-12-26. Ref no 512345678901';
