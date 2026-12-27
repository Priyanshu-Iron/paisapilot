import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/capture/extract_reader.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/candidate.dart';
import 'package:paisapilot/domain/entry.dart';

/// Shaped like the real answer to the made-up receipt of 26 December 2026.
Map<String, Object?> field(
  double confidence, {
  String? normalized,
  List<double>? box,
  List<double>? region,
  String file = '1.png',
}) => {
  'confidence': confidence,
  'normalized_value': ?normalized,
  'sources': [
    {'page_num': 1, 'filename': file, 'bbox_norm': ?box, 'region_norm': ?region},
  ],
};

void main() {
  final taken = DateTime.parse('2026-12-26T21:00:00+05:30');

  List<Candidate> read(
    ExtractKind kind,
    Map<String, Object?> result, {
    Map<String, Object?> annotations = const {},
    List<DateTime>? takenAt,
  }) => readExtract(
    Extracted(kind: kind, result: result, annotations: annotations, pages: 1),
    takenAt: takenAt ?? [taken],
    batch: 'b1',
  );

  final sure = {'amount_inr': field(1), 'date': field(1)};

  Candidate row(Map<String, Object?> values, {Map<String, Object?>? marks}) => read(
    ExtractKind.history,
    {
      'source': 'PhonePe',
      'rows': [values],
    },
    annotations: {
      'rows': [marks ?? sure],
    },
  ).single;

  const receipt = {
    'status': 'Successful',
    'direction': 'debit',
    'amount_inr': 73,
    'payee_name': 'MIRA FERN',
    'payee_upi_id': 'mira.fern@example',
    'date': '2026-12-26',
    'time': '20:15',
    'upi_reference': '000000000073',
    'app_name': 'PhonePe',
    'paid_from': 'Sample Bank XX1234',
  };

  test('a receipt becomes one payment, without the payment address or account', () {
    final c = read(
      ExtractKind.receipt,
      receipt,
      annotations: {
        'amount_inr': field(0.9953, box: [0.07, 0.17, 0.28, 0.26]),
        'date': field(0.79, normalized: '2026-12-26', region: [0.06, 0.46, 0.55, 0.51]),
      },
    ).single;
    expect((c.amountPaise, c.payee, c.reference), (7300, 'Mira Fern', '000000000073'));
    expect((c.direction, c.status), (PaymentDirection.outgoing, EntryStatus.settled));
    expect((c.platform, c.source), (PaymentPlatform.phonePe, EntrySource.screenshot));
    expect(c.at.isAtSameMomentAs(DateTime.parse('2026-12-26T20:15:00+05:30')), isTrue);
    expect((c.timeKnown, c.shaky, c.batch), (true, false, 'b1'));
    final entry = c.toEntry('e1').toJson().toString();
    for (final secret in ['mira.fern@example', '1234', 'Sample Bank']) {
      expect(entry, isNot(contains(secret)));
    }
  });

  group('the day', () {
    IstDay day(String? date, {DateTime? shot}) => IstDay.of(
      read(
        ExtractKind.history,
        {
          'rows': [
            {'amount_inr': 20, 'date': date},
          ],
        },
        takenAt: [shot ?? taken],
      ).single.at,
    );

    test('yesterday counts back from the screenshot, not from today', () {
      final shot = DateTime.parse('2026-11-02T10:00:00+05:30');
      expect(day('Yesterday', shot: shot).toString(), '2026-11-01');
      expect(day('Today', shot: shot).toString(), '2026-11-02');
      expect(day('कल', shot: shot).toString(), '2026-11-01');
      expect(day('आज', shot: shot).toString(), '2026-11-02');
    });

    test('just after midnight in India is already the next day', () {
      expect(day('Today', shot: DateTime.utc(2026, 12, 26, 18, 45)).toString(), '2026-12-27');
    });

    test('a weekday is the last one before the screenshot', () {
      // 26 December 2026 is a Saturday.
      expect(day('Friday').toString(), '2026-12-25');
      expect(day('Mon').toString(), '2026-12-21');
      expect(day('Saturday').toString(), '2026-12-19', reason: 'apps write Today for the same day');
    });

    test('a date with no year is the latest one that has already passed', () {
      final shot = DateTime.parse('2027-01-02T10:00:00+05:30');
      expect(day('31 Dec', shot: shot).toString(), '2026-12-31');
      expect(day('1 January', shot: shot).toString(), '2027-01-01');
      expect(day('Dec 5', shot: shot).toString(), '2026-12-05');
    });

    test('day comes before month', () {
      expect(day('05/12/2026').toString(), '2026-12-05');
      expect(day('5-12-26').toString(), '2026-12-05');
      expect(day('24 Dec 2026, 8:15 pm').toString(), '2026-12-24');
    });

    test('one that can’t be read, or is still to come, is the screenshot’s and needs a check', () {
      for (final date in [null, 'last week', '2026-02-31', '2027-03-01', '99/99/9999']) {
        expect(day(date).toString(), '2026-12-26', reason: '$date');
        expect(row({'amount_inr': 20, 'date': date}).shaky, isTrue, reason: '$date');
      }
    });

    test('belongs to the screenshot that the row is on', () {
      final found = read(
        ExtractKind.history,
        {
          'rows': [
            {'amount_inr': 20, 'date': 'Yesterday'},
            {'amount_inr': 30, 'date': 'Yesterday'},
          ],
        },
        annotations: {
          'rows': [
            {
              'amount_inr': field(1, box: [0, 0, 1, 1]),
            },
            {
              'amount_inr': field(1, box: [0, 0, 1, 1], file: '2.png'),
            },
          ],
        },
        takenAt: [taken, DateTime.parse('2026-12-20T10:00:00+05:30')],
      );
      expect(found.map((c) => IstDay.of(c.at).toString()), ['2026-12-25', '2026-12-19']);
      expect(found.map((c) => c.page), [0, 1]);
    });
  });

  group('the time', () {
    test('is noon and marked unknown when it isn’t shown or can’t be read', () {
      for (final time in [null, '25:10', 'noon', '']) {
        final c = row({'amount_inr': 20, 'date': '2026-12-25', 'time': time});
        expect(c.timeKnown, isFalse, reason: '$time');
        expect(c.at.isAtSameMomentAs(DateTime.parse('2026-12-25T12:00:00+05:30')), isTrue);
      }
    });

    test('is read with am and pm too', () {
      for (final (text, hour) in [
        ('20:15', 20),
        ('8:15 PM', 20),
        ('08:15 am', 8),
        ('12:15 am', 0),
        ('12:15 pm', 12),
      ]) {
        final at = row({'amount_inr': 20, 'date': '2026-12-25', 'time': text}).at;
        expect(istTime(at), '${'$hour'.padLeft(2, '0')}:15', reason: text);
      }
    });
  });

  test('an amount is exact paise, or nothing', () {
    for (final (value, paise) in <(Object?, int?)>[
      (140.5, 14050),
      (20, 2000),
      (20.0, 2000),
      (0.5, 50),
      ('1,240.50', 124050),
      (10000000, 1000000000),
      (0, null),
      (-73, null),
      (10000000.5, null),
      (73.123, null),
      (null, null),
      ('about 20', null),
    ]) {
      final c = row({'amount_inr': value, 'date': '2026-12-25'});
      expect(c.amountPaise, paise, reason: '$value');
      expect(c.shaky, paise == null, reason: '$value');
    }
  });

  test('an amount or date below 0.8 is shaky, 0.8 is not', () {
    Candidate marked({double amount = 1, double date = 1, String? normalized}) => row(
      {'amount_inr': 20, 'date': '2026-12-25', 'payee_name': 'Fern'},
      marks: {
        'amount_inr': field(amount),
        'date': field(date, normalized: normalized),
        'payee_name': field(0.1),
      },
    );
    expect(marked(amount: 0.8, date: 0.8).shaky, isFalse, reason: 'a weak name alone is fine');
    expect(marked(amount: 0.79).shaky, isTrue);
    expect(marked(date: 0.79).shaky, isTrue);
    // Sarvam scores a date it rewrote at 0.79, and adds this only if it can be read one way.
    expect(marked(date: 0.79, normalized: '2026-12-25').shaky, isFalse);
    expect(marked(date: 0.79, normalized: '2026-12-15').shaky, isTrue);
  });

  test('a row that came back without a confidence is shaky', () {
    const values = {'amount_inr': 20, 'date': '2026-12-25'};
    expect(row(values).shaky, isFalse);
    expect(row(values, marks: const {}).shaky, isTrue);
    expect(row(values, marks: {'amount_inr': field(1)}).shaky, isTrue);
    expect(row(values, marks: {'date': field(1)}).shaky, isTrue);
  });

  test('a box is read from bbox_norm or region_norm, and ignored if it makes no sense', () {
    Mark? mark(Map<String, Object?> amount) =>
        row({'amount_inr': 20, 'date': 'Today'}, marks: {'amount_inr': amount}).marks['amount_inr'];
    expect(mark(field(0.5, box: [0.1, 0.2, 0.3, 0.4]))!.box, (0.1, 0.2, 0.3, 0.4));
    expect(mark(field(0.5, region: [0, 0, 1, 1]))!.box, (0.0, 0.0, 1.0, 1.0));
    expect(mark(field(0.5, box: [0.3, 0.2, 0.1, 0.4]))!.box, isNull);
    expect(mark(field(0.5, box: [0, 0, 2, 1]))!.box, isNull);
    expect(mark(const {'confidence': 'high', 'sources': 'none'}), isNull);
  });

  test('failed and pending words in English and Hindi set the status', () {
    for (final (word, status) in [
      ('Successful', EntryStatus.settled),
      ('Paid', EntryStatus.settled),
      ('सफल', EntryStatus.settled),
      (null, EntryStatus.settled),
      ('Failed', EntryStatus.failed),
      ('Unsuccessful', EntryStatus.failed),
      ('विफल', EntryStatus.failed),
      ('Pending', EntryStatus.pending),
      ('Processing', EntryStatus.pending),
      ('लंबित', EntryStatus.pending),
      ('Refunded', EntryStatus.unknown),
      ('Something else', EntryStatus.unknown),
    ]) {
      final c = row({'amount_inr': 20, 'date': 'Today', 'status': word});
      expect(c.status, status, reason: '$word');
      expect(c.shaky, status == EntryStatus.unknown, reason: '$word');
    }
    expect(read(ExtractKind.receipt, {...receipt, 'status': null}).single.shaky, isTrue);
  });

  test('money in is not spending, and a row without a direction needs a check', () {
    final credit = row({'amount_inr': 20, 'date': 'Today', 'direction': 'credit'});
    expect(credit.direction, PaymentDirection.incoming);
    expect(credit.toEntry('x').kind, EntryKind.income);
    final debit = row({'amount_inr': 20, 'date': 'Today', 'direction': 'debit'});
    expect(debit.toEntry('x').kind, EntryKind.expense);
    // Review asks what this was.
    expect(row({'amount_inr': 20, 'date': 'Today'}).toEntry('x').kind, EntryKind.unknown);
  });

  test('rows that look the same are both kept', () {
    const tea = {'payee_name': 'Fern Tea', 'amount_inr': 10, 'date': 'Today', 'time': '09:05'};
    final found = read(ExtractKind.history, {
      'rows': [tea, tea],
    });
    expect(found, hasLength(2));
  });

  test('a row with nothing in it is left out, and no rows is not an error', () {
    expect(read(ExtractKind.history, {'rows': null}), isEmpty);
    expect(read(ExtractKind.history, const {}), isEmpty);
    expect(
      read(ExtractKind.history, {
        'rows': [
          {'payee_name': null, 'amount_inr': null, 'date': null},
        ],
      }),
      isEmpty,
    );
  });

  test('names are cleaned, and long ones are shortened', () {
    String name(Object? text) => row({'payee_name': text, 'amount_inr': 1, 'date': 'Today'}).payee;
    expect(name('  MIRA   FERN '), 'Mira Fern');
    expect(name('Neem Café'), 'Neem Café');
    expect(name('mira@bank'), unknownPayee);
    expect(name('Mira Fern 000000000073 XX1234'), 'Mira Fern');
    expect(name('0000000000'), unknownPayee);
    expect(name(''), unknownPayee);
    expect(name(null), unknownPayee);
    expect(name('A' * 80).length, lessThanOrEqualTo(40));
  });

  group('a bank’s line about a UPI payment', () {
    // Made up, in the shapes Indian banks print.
    const lines = {
      'UPI/MIRA FERN/SBIN/ /UPI': 'Mira Fern',
      'UPI/MIRA/UBIN/UPI': 'Mira',
      'UPI/Mira Fern/000000000073/UPI': 'Mira Fern',
      'TO TRANSFER-UPI/DR/000000000073/MIRA FERN/SBIN/mira@bank/Payment': 'Mira Fern',
      'BY TRANSFER-UPI/CR/000000000073/MIRA FERN/HDFC/mira@bank/UPI--': 'Mira Fern',
      'UPI-NEEM CAFE-NEEMCAFE@BANK-SBIN0000001-000000000073-UPI': 'Neem Cafe',
      'UPI/P2M/000000000073/NEEM CAFE/Payment/HDFC BANK': 'Neem Cafe',
      'UPI/000000000073/NEEM CAFE/neem@bank/STATE BANK OF INDIA': 'Neem Cafe',
      'WDL TFR UPI/DR/000000000073/Neem Cafe/YESB/neem@bank/UPI': 'Neem Cafe',
      'IMPS-000000000073-ASHA REED-KKBK-XXXXXXX0001-RENT': 'Asha Reed',
      'MMT/IMPS/000000000073/ASHA REED/ICIC0000001': 'Asha Reed',
      'NEFT CR-SBIN0000001-ASHA REED-SALARY': 'Asha Reed',
      'UPI/MOB/000000000073/FERN TEA': 'Fern Tea',
      'BIL/ONL/000000000073/FERN ELECTR/12345': 'Fern Electr',
      'UPI/000000000073/10:15:20/UPI/neem@bank/UPI': unknownPayee,
      'UPI/DR/000000000073/UPI': unknownPayee,
      'UPI/mira@bank/000000000073': unknownPayee,
    };
    lines.forEach((line, name) {
      test('“$line” is about $name', () => expect(payeeOf(line), name));
    });

    test('that was saved before is shown by its name too', () {
      for (final (saved, name) in [
        ('Upi/mira/ubin/upi', 'Mira'),
        ('Upi/mira Fern/sbin/ /upi', 'Mira Fern'),
      ]) {
        for (final source in ['screenshot', 'statement']) {
          final json =
              row({'amount_inr': 20, 'date': 'Today', 'payee_name': 'Fern'}).toEntry('e1').toJson()
                ..['merchant'] = saved
                ..['source'] = source;
          expect(Entry.fromJson(json).merchant, name, reason: saved);
        }
      }
    });

    test('keeps a category that was remembered for it', () {
      final data = LedgerData.fromJson(const {
        'rules': {
          'upi/mira fern/sbin/ /upi': 'food',
          'upi/ /upi': 'other',
          'neem books': 'education',
        },
      });
      expect(data.rules['mira fern'], Category.food);
      expect(data.rules['neem books'], Category.education);
      expect(data.rules.keys, isNot(contains(merchantKeyOf(unknownPayee))));
    });

    test('names a bank only if the bank itself was paid', () {
      expect(
        payeeOf('UPI/DR/000000000073/FERN BANK LIMITED/UTIB/card@bank/Bill'),
        'Fern Bank Limited',
      );
      expect(payeeOf('UPI/000000000073/Payment/mira@bank/FERN BANK'), unknownPayee);
    });

    test('is the only thing that changes: shop names stay as they are', () {
      for (final name in [
        'Neem Café', 'A-One Store', 'Fern/Reed Books', 'Upi Snacks', 'Bank Road Tea', //
        'Mira-Fern', 'Sbin Traders', '24/7 Mart',
      ]) {
        expect(payeeOf(name), name);
      }
    });
  });

  test('a statement is its own source', () {
    final c = read(ExtractKind.statement, {
      'rows': [
        {'amount_inr': 20, 'date': '2026-12-01', 'direction': 'debit'},
      ],
    }).single;
    expect(c.source, EntrySource.statement);
  });

  group('the screenshot’s own date', () {
    test('is read from names Android phones give', () {
      for (final name in [
        'Screenshot_20261225-201500_PhonePe.png',
        'Screenshot_2026-12-25-20-15-00-12_abc.jpg',
        'Screenshot 2026-12-25 at 8.15.00 PM.png',
        'IMG_20261225_201500.jpg',
      ]) {
        expect(IstDay.of(dayInName(name)!).toString(), '2026-12-25', reason: name);
      }
    });

    test('is not guessed from other numbers', () {
      for (final name in ['receipt.png', '1.png', 'T2612252015001234567.pdf', '20269925.png']) {
        expect(dayInName(name), isNull, reason: name);
      }
    });
  });

  test('an entry keeps where it came from, and an old ledger file still opens', () {
    final c = row({'amount_inr': 20, 'date': 'last week', 'payee_name': 'Fern'});
    final saved = Entry.fromJson(
      jsonDecode(jsonEncode(c.toEntry('e1').toJson())) as Map<String, dynamic>,
    );
    expect((saved.source, saved.batch), (EntrySource.screenshot, 'b1'));
    expect((saved.timeKnown, saved.needsCheck), (false, true));
    expect(saved.alsoFrom, isEmpty);

    final old = LedgerData.fromJson(const {
      'entries': [
        {
          'id': 'm1',
          'source': 'manual',
          'at': '2026-11-22T05:35:00.000Z',
          'merchant': 'Tea Stall',
          'amount_paise': 2000,
          'kind': 'expense',
          'status': 'settled',
        },
      ],
    }).entries.single;
    expect((old.timeKnown, old.needsCheck, old.batch), (true, false, null));
    expect(old.alsoFrom, isEmpty);
    expect(old.toJson().keys, isNot(contains('batch')));
  });
}
