import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/capture/excel.dart';
import 'package:paisapilot/capture/table_reader.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/candidate.dart';
import 'package:paisapilot/domain/entry.dart';

/// A workbook with this as its only sheet.
Uint8List workbook(String sheet) {
  final name = utf8.encode('xl/worksheets/sheet1.xml');
  final data = ZLibEncoder(raw: true).convert(utf8.encode(sheet));
  List<int> le(int value, int bytes) => [for (var i = 0; i < bytes; i++) value >> 8 * i & 0xff];
  final sizes = [...le(0, 4), ...le(data.length, 4), ...le(sheet.length, 4), ...le(name.length, 2)];
  final file = [...le(0x04034b50, 4), 20, 0, 0, 0, 8, 0, ...le(0, 4), ...sizes, 0, 0, ...name];
  final entry = [...le(0x02014b50, 4), 20, 0, 20, 0, 0, 0, 8, 0, ...le(0, 4), ...sizes];
  final list = [...entry, ...le(0, 16), ...name];
  final end = [...le(0x06054b50, 4), ...le(0, 4), 1, 0, 1, 0, ...le(list.length, 4)];
  return Uint8List.fromList([
    ...[...file, ...data],
    ...list,
    ...[...end, ...le(file.length + data.length, 4), 0, 0],
  ]);
}

/// Every statement here is made up, in the shapes that Indian banks and payment apps export.
void main() {
  final now = DateTime.parse('2026-12-26T21:00:00+05:30');

  Future<TableOutcome> readBytes(List<int> bytes) =>
      readTable(Uint8List.fromList(bytes), now: now, batch: 'b1');
  Future<TableRead> read(String text) async => await readBytes(utf8.encode(text)) as TableRead;

  /// Day, name, signed rupees.
  String brief(Candidate c) =>
      '${IstDay.of(c.at)} ${c.payee} '
      '${switch (c.direction) {
        PaymentDirection.outgoing => '-',
        PaymentDirection.incoming => '+',
        PaymentDirection.unknown => '?',
      }}${c.amountPaise! / 100}';

  test('a bank statement with lines above and below the table', () async {
    final table = await read('''
Fern Bank Ltd,,,,,,
Account holder,MIRA FERN,,,,,
Statement from 01/12/2026 to 26/12/2026,,,,,,

Date,Narration,Chq./Ref.No.,Value Dt,Withdrawal Amt.,Deposit Amt.,Closing Balance
01/12/26,UPI-NEEM CAFE-NEEMCAFE@BANK-SBIN0000001-000000000073-UPI,0000000000000073,01/12/26,250.00,,"4,750.00"
02/12/26,NEFT CR-SBIN0000001-ASHA REED-SALARY,N0000000001,02/12/26,,"1,20,000.00","1,24,750.00"
13/12/26,"POS 000000XXXXXX0001 GULMOHAR BOOKS, PUNE",0000000000000075,13/12/26,"1,140.50",0.00,"1,23,609.50"

STATEMENT SUMMARY,,,,,,
Opening Balance,Dr Count,Cr Count,Debits,Credits,Closing Bal,
"5,000.00",2,1,"1,390.50","1,20,000.00","1,23,609.50",
''');
    expect(table.payments.map(brief), [
      '2026-12-01 Neem Cafe -250.0',
      '2026-12-02 Asha Reed +120000.0',
      '2026-12-13 Gulmohar Books, Pune -1140.5',
    ]);
    expect(table.unread, 0);
    final first = table.payments.first;
    expect((first.source, first.status), (EntrySource.statement, EntryStatus.settled));
    expect((first.shaky, first.timeKnown, first.batch), (false, false, 'b1'));
    expect(sameReference(first.reference, '000000000073'), isTrue);
  });

  test('one amount column with a type, a time and a status', () async {
    final table = await read('''
Date,Time,Transaction Details,Type,Amount (INR),Status,UTR
2026-12-20,08:15 PM,Paid to Neem Cafe,DEBIT,"₹1,250",SUCCESS,000000000073
2026-12-21,09:05 AM,Received from Asha Reed,CREDIT,Rs. 40.50,SUCCESS,000000000074
2026-12-22,10:00 AM,Paid to Mira Fern,DEBIT,INR 99.00,FAILED,000000000075
''');
    expect(table.payments.map(brief), [
      '2026-12-20 Neem Cafe -1250.0',
      '2026-12-21 Asha Reed +40.5',
      '2026-12-22 Mira Fern -99.0',
    ]);
    expect(table.payments.first.at, DateTime.parse('2026-12-20T20:15:00+05:30'));
    expect(table.payments.first.timeKnown, isTrue);
    expect(table.payments.last.status, EntryStatus.failed);
  });

  test('a minus sign, or Dr and Cr after the amount, says which way', () async {
    final signed = await read('Date;Payee;Amount\n20/12/2026;Neem;-250,00\n');
    expect(signed.payments, isEmpty, reason: 'a decimal comma isn’t guessed at');
    expect(signed.unread, 1);
    final minus = await read('Date;Payee;Amount\n20/12/2026;Neem;-250.00\n21/12/2026;Asha;40\n');
    expect(minus.payments.map(brief), ['2026-12-20 Neem -250.0', '2026-12-21 Asha +40.0']);
    final marked = await read(
      'Txn Date\tParticulars\tAmount(Dr/Cr)\n20-Dec-26\tNeem\t250.00 Dr\n21-Dec-26\tAsha\t40.00 Cr.\n',
    );
    expect(marked.payments.map(brief), ['2026-12-20 Neem -250.0', '2026-12-21 Asha +40.0']);
  });

  test('an amount that says nothing about which way isn’t guessed', () async {
    final table = await read('Date,Merchant,Amount\n20/12/2026,Neem,250\n');
    expect(table.payments.map(brief), ['2026-12-20 Neem ?250.0']);
  });

  test('days are read the Indian way unless the file can only be the other', () async {
    final indian = await read('Date,Payee,Debit\n05/12/2026,Neem,1\n');
    expect(IstDay.of(indian.payments.single.at).toString(), '2026-12-05');
    final american = await read('Date,Payee,Debit\n12/05/2026,Neem,1\n12/25/2026,Asha,2\n');
    expect(american.payments.map((c) => '${IstDay.of(c.at)}'), ['2026-12-05', '2026-12-25']);
  });

  test('a line that can’t be read is counted, never dropped quietly or guessed', () async {
    final table = await read('''
Date,Description,Debit,Credit
20/12/2026,Neem,250,
20/12/2026,Asha,12.345,
31/12/2026,Later,10,
soon,Mira,10,
21/12/2026,Both,10,10
22/12/2026,Neither,,
,Total,280,0
''');
    expect(table.payments.map((c) => c.payee), ['Neem']);
    expect(table.unread, 5, reason: 'too exact, in the future, no day, both ways, no amount');
  });

  test('blank amounts count only on transaction lines', () async {
    final table = await read(
      'Date,Description,Amount\n01/12/26,Store,120\n02/12/26,Books,\n'
      '03/12/26,Total,\n04/12/26,,\n05/12/26,Free,0.00\n',
    );
    expect(table.payments.single.payee, 'Store');
    expect(table.unread, 1);
  });

  test('quotes, line breaks inside them, and other encodings', () async {
    const text = 'Date,Description,Debit\r\n20/12/2026,"Neem ""Corner""\r\nCafé, Pune",250\r\n';
    const name = 'Neem "Corner" Café, Pune';
    expect((await read(text)).payments.single.payee, name);
    for (final bytes in [
      [0xef, 0xbb, 0xbf, ...utf8.encode(text)],
      latin1.encode(text),
      [
        0xff,
        0xfe,
        for (final unit in text.codeUnits) ...[unit & 0xff, unit >> 8],
      ],
    ]) {
      expect(((await readBytes(bytes)) as TableRead).payments.single.payee, name);
    }
  });

  test('only the newest payments are kept from a very long file', () async {
    final lines = [for (var i = 0; i < 700; i++) '${IstDay.of(now).addDays(-i)},Neem $i,${i + 1}'];
    final table = await read('Date,Payee,Debit\n${lines.reversed.join('\n')}\n');
    expect(table.payments, hasLength(mostRows));
    expect(table.older, 700 - mostRows);
    expect(table.payments.last.payee, 'Neem 0');
    expect(table.payments.first.payee, 'Neem ${mostRows - 1}');
  });

  test('a file without a table of payments says so', () async {
    for (final text in ['', 'hello', 'a,b,c\n1,2,3\n', 'Date,Narration\n20/12/2026,Neem\n']) {
      expect(await readBytes(utf8.encode(text)), isA<NoTable>(), reason: text);
    }
    expect(await readBytes([0, 1, 2, 3, 255, 254, 9]), isA<NoTable>());
    expect(await readBytes(latin1.encode('GIF89a')), isA<NoTable>());
  });

  group('the number that names a payment', () {
    const head = 'Date,Narration,Chq./Ref.No.,Withdrawal Amt.,Deposit Amt.,Closing Balance\n';
    Future<List<String?>> references(String lines, {String head = head}) async => [
      for (final c in (await read('$head$lines')).payments) c.reference,
    ];

    test('isn’t taken from the address of who was paid', () async {
      expect(
        await references(
          '05/12/26,UPI-FERN STORES-FERN.171234567890@BANKA-BANK0000001-634512345678-UPI,'
          '0000634512345678,250.00,,1000.00\n'
          '06/12/26,UPI-MIRA FERN-919876543210@BANKB-BANK0000001-634612345678-UPI,,60.00,,940.00\n'
          '07/12/26,UPI-ASHA REED-171234567890-1@BANKC-634712345678-UPI,,60.00,,880.00\n'
          '08/12/26,UPI/ASHA REED/919876543210/UPI,,60.00,,820.00\n',
        ),
        ['634512345678', '634612345678', '634712345678', null],
      );
    });

    test('isn’t guessed if there are two', () async {
      expect(
        await references(
          '05/12/26,UPI/NEEM CAFE/634512345678/UPI,734512345679,250.00,,1000.00\n'
          '06/12/26,634512345678 NEEM CAFE 734512345679,,250.00,,1000.00\n',
        ),
        [null, null],
      );
    });

    test('isn’t a row of zeros, an account or a loan', () async {
      expect(
        await references(
          '05/12/26,POS GULMOHAR BOOKS,0000000000000000,1140.00,,1000.00\n'
          '06/12/26,TO TRANSFER-INB Rent,TRANSFER TO 35123456789,400.00,,600.00\n'
          '07/12/26,EMI 004512345678 DEC,,100.00,,500.00\n'
          '08/12/26,TRANSFER TO A/C 351234567890,,100.00,,400.00\n',
        ),
        [null, null, null, null],
      );
    });
  });

  group('which way the money went', () {
    test('an autopay debit does not make salary look like spending', () async {
      final table = await read(
        'Date,Description,Amount\n01/12/2026,UPI AUTOPAY,-120\n02/12/2026,SALARY,50000',
      );
      expect(table.payments.map((c) => c.direction), [
        PaymentDirection.outgoing,
        PaymentDirection.incoming,
      ]);
    });

    test('a card counts purchases up and payments down', () async {
      final table = await read(
        'Date,Description,Amount\n05/12/2026,NEEM CAFE,"1,250.00"\n06/12/2026,FERN BOOKS,300.00\n'
        '10/12/2026,PAYMENT RECEIVED THANK YOU,"-5,000.00"\n',
      );
      expect(table.payments.map((c) => c.direction), [
        PaymentDirection.outgoing,
        PaymentDirection.outgoing,
        PaymentDirection.incoming,
      ]);
    });

    test('mostly plain amounts and a few with a minus aren’t guessed at', () async {
      final table = await read(
        'Date,Description,Amount\n05/12/2026,NEEM CAFE,250\n06/12/2026,ASHA REED,300\n'
        '10/12/2026,MIRA FERN,-500\n',
      );
      expect(table.payments.map((c) => c.direction).toSet(), {PaymentDirection.unknown});
    });

    test('if only money in is marked, the rest went out', () async {
      final marked = await read(
        'Date,Description,Amount\n05/12/2026,NEEM CAFE,250.00\n10/12/2026,PAYMENT,500.00 Cr\n',
      );
      final column = await read(
        'Date,Details,Amount(in Rs),BillingAmountSign\n05/12/2026,NEEM CAFE,250.00,\n'
        '10/12/2026,PAYMENT,500.00,CR\n',
      );
      for (final table in [marked, column]) {
        expect(table.payments.map((c) => c.direction), [
          PaymentDirection.outgoing,
          PaymentDirection.incoming,
        ]);
      }
    });

    test('paying with a credit card isn’t money in', () async {
      final table = await read(
        'Date,Merchant,Payment Type,Amount\n05/12/2026,Neem Cafe,Credit Card,250\n',
      );
      expect(table.payments.single.direction, PaymentDirection.unknown);
      final typed = await read(
        'Date,Merchant,Payment Type,Transaction Type,Amount\n05/12/2026,Neem,Card,DEBIT,250\n',
      );
      expect(typed.payments.single.direction, PaymentDirection.outgoing);
    });
  });

  test('rupees are read, not a foreign amount next to them', () async {
    final table = await read(
      'Date,Transaction Details,Intl.Amount,Amount(in Rs)\n05/12/2026,NEEM CAFE,0,1250.00 Dr\n'
      '06/12/2026,FERN CLOUD,25.00,2150.00 Dr\n',
    );
    expect(table.payments.map(brief), [
      '2026-12-05 Neem Cafe -1250.0',
      '2026-12-06 Fern Cloud -2150.0',
    ]);
  });

  test('a payment without a day is counted as not read', () async {
    final table = await read(
      'Date,Description,Debit,Credit,Balance\n05/12/2026,NEEM CAFE,250,,1000\n,LUNCH,400,,600\n'
      ',Total,650,,\n',
    );
    expect(table.payments, hasLength(1));
    expect(table.unread, 1);
    final none = await read(
      'Date,Description,Debit\n5th of the 12th,NEEM,250\n6th of the 12th,ASHA,1\n',
    );
    expect(none.payments, isEmpty);
    expect(none.unread, 2);
  });

  test('days in more shapes', () async {
    for (final day in [
      '20261205',
      'Sat, 05 Dec 2026',
      'Saturday 05/12/2026',
      '05 Dec 26',
      '5 dec 26 10:15',
    ]) {
      final table = await read('Date,Description,Debit\n"$day",NEEM CAFE,250\n');
      expect('${IstDay.of(table.payments.single.at)}', '2026-12-05', reason: day);
    }
    final before = await read('Date,Description,Debit\n05 Dec 25,NEEM CAFE,250\n');
    expect('${IstDay.of(before.payments.single.at)}', '2025-12-05');
  });

  test('balances and totals aren’t payments, but shops with such names are', () async {
    final table = await read(
      'Date,Description,Amount,Dr/Cr\n01/12/2026,OPENING BALANCE,45000.00,CR\n'
      '02/12/2026,B/F,45000.00,CR\n05/12/2026,TOTAL GAS FUEL,250,DR\n'
      '06/12/2026,BALANCE ENQUIRY CHARGES,25,DR\n26/12/2026,CLOSING BALANCE,44750.00,DR\n'
      '26/12/2026,GRAND TOTAL,250.00,DR\n',
    );
    expect(table.payments.map((c) => c.amountPaise), [25000, 2500]);
    expect(table.unread, 0);
  });

  test('Dr and Cr can stand right behind the amount', () async {
    final table = await read(
      'Date,Description,Amount\n05/12/2026,NEEM CAFE,"1,250.00Dr"\n'
      '06/12/2026,ASHA REED,500.00CR\n07/12/2026,FERN TEA,20.00 Dr.\n',
    );
    expect(table.payments.map(brief), [
      '2026-12-05 Neem Cafe -1250.0',
      '2026-12-06 Asha Reed +500.0',
      '2026-12-07 Fern Tea -20.0',
    ]);
    expect(table.unread, 0);
  });

  test('a transfer in a bank’s own words is named after what it was for', () async {
    final table = await read(
      'Date,Description,Debit,Credit\n05/12/2026,TO TRANSFER-INB Rent--,12000,\n'
      '06/12/2026,BY TRANSFER-INB MIRA FERN--,,500\n'
      '07/12/2026,TO TRANSFER-UPI/DR/634512345678/ASHA REED/SBIN/asha@bank/UPI--,250,\n',
    );
    expect(table.payments.map((c) => c.payee), ['Rent', 'Mira Fern', 'Asha Reed']);
  });

  test(
    'cells can be wrapped in tildes, and sums can be named after the bank’s own lines',
    () async {
      final card = await read(
        'Transaction type~|~Customer Name~|~DATE~|~Description~|~AMT~|~Debit /Credit ~|~Coins*\n'
        'Domestic~|~MIRA FERN~|~05/12/2026 10:15:00~|~NEEM CAFE~|~1,250.00~|~~|~5\n'
        'Domestic~|~MIRA FERN~|~06/12/2026 00:00:00~|~PAYMENT RECEIVED~|~5,000.00~|~Cr~|~\n',
      );
      expect(card.payments.map(brief), [
        '2026-12-05 Neem Cafe -1250.0',
        '2026-12-06 Payment Received +5000.0',
      ]);
      final bank = await read(
        'Tran Date,PARTICULARS,DR,CR,BAL\n05-12-2026,NEEM CAFE,250.00, ,1000.00\n'
        ',TRANSACTION TOTAL,250.00,0.00,\n,CLOSING BALANCE,,,1000.00\n',
      );
      expect((bank.payments.length, bank.unread), (1, 0));
    },
  );

  test('a summary above the table isn’t taken for it', () async {
    final table = await read('''
Statement Date,Payment Due Date,Total Amount Due,Minimum Amount Due,Credit Limit
15/12/2026,02/01/2027,"15,320.00",770.00,"1,00,000.00"

Date,Transaction Details,Amount (INR),Debit/Credit
05/12/2026,NEEM CAFE,1250.00,Debit
''');
    expect(table.payments.map(brief), ['2026-12-05 Neem Cafe -1250.0']);
  });

  test('one very long line with many quotes doesn’t take long', () async {
    final text = '{${List.filled(30000, '"k":"abcdefg"  ').join()}}';
    final watch = Stopwatch()..start();
    expect(await readBytes(utf8.encode(text)), isA<NoTable>());
    expect(watch.elapsed, lessThan(const Duration(seconds: 4)));
  });

  group('Excel', () {
    // The same made-up statement, with its text in the cells and in Excel's shared list.
    Uint8List fixture(String name) => File('test/fixtures/$name.xlsx').readAsBytesSync();
    final file = fixture('statement');

    for (final name in ['statement', 'statement_shared']) {
      test('$name is read on the phone', () async {
        final table = await readBytes(fixture(name)) as TableRead;
        expect(table.payments.map(brief), [
          '2026-12-20 Neem Cafe -250.5',
          '2026-12-21 Asha Reed +1200.0',
          '2026-12-22 Mira & Sons <Books> -1140.0',
        ]);
        expect(table.payments.map((c) => c.timeKnown), [false, true, false]);
        expect(table.payments[1].at, DateTime.parse('2026-12-21T09:05:00+05:30'));
        expect(table.payments.first.reference, '000000000073');
        expect(table.payments.last.reference, '000000000075');
      });
    }

    test('is read piece by piece, and only as much as a statement can need', () {
      const line = '<row><c t="str"><v>NEEM CAFE</v></c><c><v>250</v></c></row>';
      final long = '<sheetData>${line * 21000}';
      // The end is damaged, but it is never reached.
      final [rows] = sheetsIn(workbook('$long<c r='));
      expect(rows, hasLength(20000));
      expect(rows.last, ['NEEM CAFE', '250']);
      expect(sheetsIn(workbook('<sheetData>$line<c r=')), isEmpty);
      expect(sheetsIn(workbook('<sheetData>${' ' * 17000000}$line</sheetData>')), isEmpty);
    });

    test('in the old format, or locked, is told apart from a broken one', () async {
      expect(
        await readBytes([0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1, ...List.filled(600, 0)]),
        isA<OldExcel>(),
      );
      for (var cut = 10; cut < file.length; cut += 97) {
        expect(await readBytes(file.sublist(0, cut)), isA<NoTable>(), reason: 'cut at $cut');
      }
    });
  });
}
