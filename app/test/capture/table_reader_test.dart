import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/capture/table_reader.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/candidate.dart';
import 'package:paisapilot/domain/entry.dart';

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
    expect(table.unread, 4, reason: 'too exact, in the future, no day, both ways');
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
