/// Reads the CSV and Excel files that banks and payment apps export. It all happens on this
/// device: nothing here can send anything.
library;

import 'dart:convert';
import 'dart:typed_data';

import '../domain/calendar.dart';
import '../domain/candidate.dart';
import '../domain/entry.dart';
import '../domain/money.dart';
import 'day_reader.dart';
import 'excel.dart';
import 'extract_reader.dart';

/// How many payments are shown from one file. More than this is hard to look through.
const mostRows = 300;

sealed class TableOutcome {
  const TableOutcome();
}

class TableRead extends TableOutcome {
  const TableRead(this.payments, {required this.unread, required this.older});

  /// In the order of the file. Can be empty.
  final List<Candidate> payments;

  /// Lines that look like a payment but couldn't be read for certain.
  final int unread;

  /// Payments left out because there were more than [mostRows].
  final int older;
}

/// Not a table, or not one with a day and an amount.
class NoTable extends TableOutcome {
  const NoTable();
}

/// An Excel file that can't be opened here: the format from before 2007, or one with a password.
class OldExcel extends TableOutcome {
  const OldExcel();
}

const _compound = [0xd0, 0xcf, 0x11, 0xe0];

/// Whether this is an Excel file that Excel locked with a password. The format from before 2007
/// starts the same way, but has no part with this name.
bool isLockedExcel(Uint8List bytes) {
  const name = 'EncryptedPackage';
  if (bytes.length < 512 || _compound.indexed.any((m) => bytes[m.$1] != m.$2)) return false;
  // The list of parts starts at a multiple of 128 bytes, with two bytes for each letter.
  for (var at = 512; at + 2 * name.length <= bytes.length; at += 128) {
    if (name.codeUnits.indexed.every(
      (c) => bytes[at + 2 * c.$1] == c.$2 && bytes[at + 2 * c.$1 + 1] == 0,
    )) {
      return true;
    }
  }
  return false;
}

/// Never throws. [now] rules out payments that haven't happened yet.
Future<TableOutcome> readTable(
  Uint8List bytes, {
  required DateTime now,
  required String batch,
}) async {
  bool starts(List<int> marks) =>
      bytes.length > marks.length && marks.indexed.every((m) => bytes[m.$1] == m.$2);
  if (starts(_compound)) return const OldExcel();
  if (starts(const [0x50, 0x4b, 0x03, 0x04])) {
    if (!readsExcel) return const OldExcel();
    for (final rows in sheetsIn(bytes)) {
      if (_Table.find(rows) case final table?) return table.read(now: now, batch: batch);
    }
    return const NoTable();
  }
  final text = _decode(bytes);
  if (text == null) return const NoTable();
  for (final separator in [',', '\t', ';', '|']) {
    if (_Table.find(_split(text, separator)) case final table?) {
      return table.read(now: now, batch: batch);
    }
  }
  return const NoTable();
}

/// Null if this isn't text.
String? _decode(Uint8List bytes) {
  if (bytes.length > 1 && (bytes[0] ^ bytes[1]) == 1 && bytes[0] >= 0xfe) {
    final big = bytes[0] == 0xfe;
    return String.fromCharCodes([
      for (var i = 2; i + 1 < bytes.length; i += 2)
        big ? bytes[i] << 8 | bytes[i + 1] : bytes[i + 1] << 8 | bytes[i],
    ]);
  }
  if (bytes.contains(0)) return null;
  String text;
  try {
    text = utf8.decode(bytes);
  } on FormatException {
    text = latin1.decode(bytes);
  }
  return text.startsWith('\u{feff}') ? text.substring(1) : text;
}

/// Splits as RFC 4180 says, and forgives a quote in the middle of a cell.
List<List<String>> _split(String text, String separator) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  void endCell() {
    row.add('$cell');
    cell.clear();
  }

  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c != '"') {
        cell.write(c);
      } else if (i + 1 < text.length && text[i + 1] == '"') {
        cell.write('"');
        i++;
      } else {
        quoted = false;
      }
    } else if (c == '"' && cell.toString().trim().isEmpty) {
      cell.clear();
      quoted = true;
    } else if (c == separator) {
      endCell();
    } else if (c == '\n' || c == '\r') {
      if (c == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      endCell();
      rows.add(row);
      row = [];
    } else {
      cell.write(c);
    }
  }
  endCell();
  rows.add(row);
  return rows;
}

/// Which column holds what. Only a day and some amount have to be there.
class _Table {
  _Table._(this._rows, this._head, this._names);

  final List<List<String>> _rows;
  final int _head;

  /// The column names, in small letters without anything else.
  final List<String> _names;

  static final _letters = RegExp('[^a-z]');

  /// Banks print the account holder and the period first, so the names can be some way down.
  static _Table? find(List<List<String>> rows) {
    for (final (i, row) in rows.take(60).indexed) {
      final names = [for (final cell in row) cell.toLowerCase().replaceAll(_letters, '')];
      final table = _Table._(rows, i, names);
      final date = table._date;
      // With the wrong separator a whole line is one column.
      if (date != null &&
          [table._debit, table._credit, table._amount].any((c) => c != null && c != date)) {
        return table;
      }
    }
    return null;
  }

  /// The first column that [fits], trying each test in turn.
  int? _column(List<bool Function(String name)> fits) {
    for (final test in fits) {
      final at = _names.indexWhere((name) => name.isNotEmpty && name.length < 40 && test(name));
      if (at >= 0) return at;
    }
    return null;
  }

  static bool _isBalance(String n) => n.contains('balance') || n.endsWith('bal');
  static bool _isOut(String n) =>
      n == 'dr' ||
      RegExp(r'debit|withdraw|paidout|moneyout|dramount|amountdr$|drcr|crdr').hasMatch(n);
  static bool _isIn(String n) =>
      n == 'cr' ||
      RegExp(r'credit|deposit|paidin|moneyin|cramount|amountcr$|drcr|crdr').hasMatch(n);

  late final int? _date = _column([
    (n) => n.contains('date') && !n.contains('value') && !n.contains('from') && n.length < 25,
    (n) => n == 'dt' || n == 'txndt' || n == 'trandt',
    (n) => n.contains('date') || n == 'valuedt',
  ]);
  late final int? _time = _column([
    (n) => n == 'time' || n.endsWith('time') && !n.contains('date'),
  ]);
  late final int? _debit = _column([(n) => !_isBalance(n) && _isOut(n) && !_isIn(n)]);
  late final int? _credit = _column([(n) => !_isBalance(n) && _isIn(n) && !_isOut(n)]);
  late final int? _amount = _column([
    (n) =>
        !_isBalance(n) &&
        (n.contains('amount') || n == 'amt' || n == 'inr' || n == 'rs') &&
        (_isOut(n) == _isIn(n)),
  ]);
  late final int? _type = _column([
    (n) => n == 'drcr' || n == 'crdr' || n == 'debitcredit' || n == 'creditdebit' || n == 'dc',
    (n) => n.endsWith('type'),
  ]);
  late final int? _name = _column([
    (n) => RegExp('payee|paidto|merchant|beneficiary|counterparty|sourcedestination').hasMatch(n),
    (n) => RegExp('narration|description|particular|remark|detail|activity').hasMatch(n),
    (n) => n == 'name' || n == 'to',
  ]);
  late final int? _reference = _column([
    (n) => n.startsWith('utr') || n.startsWith('rrn') || n.contains('upiref'),
    (n) => n.contains('ref'),
    (n) => n == 'transactionid' || n == 'txnid' || n == 'orderid',
  ]);
  late final int? _status = _column([(n) => n.endsWith('status')]);

  String _cell(List<String> row, int? column) =>
      column == null || column >= row.length ? '' : row[column].trim();

  /// Every number is a day and a month unless one of them could only be the other way round.
  bool get _monthFirst {
    var american = false;
    for (final row in _rows.skip(_head + 1)) {
      final match = _numbers.firstMatch(_cell(row, _date));
      if (match == null) continue;
      if (int.parse(match[1]!) > 12) return false;
      american = american || int.parse(match[3]!) > 12;
    }
    return american;
  }

  static final _numbers = RegExp(r'^(\d{1,2})([/.-])(\d{1,2})(?=\2\d)');
  static final _serial = RegExp(r'^[2-6]\d{4}(?:\.\d+)?$');
  static final _dayLike = RegExp(r'^\d{1,4}[ /.-][A-Za-z\d]{1,9}[ /.,-]+\d{2,4}');
  static final _clock = RegExp(
    r'\d{1,2}:\d{2}(?::\d{2})?(?:\s*[ap]\.?m\b\.?)?',
    caseSensitive: false,
  );

  /// Excel counts days from 30 December 1899, and a time is part of a day.
  static DateTime _fromSerial(String text) {
    final serial = double.parse(text);
    final day = IstDay.tryDate(1899, 12, 30)!.addDays(serial.floor());
    return day.start.add(Duration(seconds: ((serial - serial.floor()) * 86400).round()));
  }

  TableRead read({required DateTime now, required String batch}) {
    final today = IstDay.of(now);
    final monthFirst = _monthFirst;
    final minus = _rows
        .skip(_head + 1)
        .any((row) => _Money.of(_cell(row, _amount))?.sign == PaymentDirection.outgoing);
    final found = <Candidate>[];
    var unread = 0;
    // Lines without a day are only payments if the table goes on after them.
    var undated = 0;
    for (final row in _rows.skip(_head + 1)) {
      final written = _cell(row, _date);
      IstDay? day;
      Duration? time;
      if (_serial.hasMatch(written)) {
        final at = _fromSerial(written);
        day = IstDay.of(at).compareTo(today) > 0 ? null : IstDay.of(at);
        time = day == null ? null : at.difference(day.start);
      } else {
        day = dayOf(
          monthFirst
              ? written.replaceFirstMapped(_numbers, (m) => '${m[3]}${m[2]}${m[1]}')
              : written,
          today,
        );
        time = timeOf(_clock.stringMatch('$written ${_cell(row, _time)}'));
      }
      // Midnight to the second is how a file writes that it doesn't know.
      if (time == Duration.zero) time = null;

      final (out, into) = (_Money.of(_cell(row, _debit)), _Money.of(_cell(row, _credit)));
      final money = out ?? into ?? _Money.of(_cell(row, _amount));
      if (money == null) continue;
      if (day == null) {
        if (_dayLike.hasMatch(written)) {
          unread++;
        } else if (written.isNotEmpty && money.paise != null) {
          undated++;
        }
        continue;
      }
      unread += undated;
      undated = 0;
      if (money.paise == null || (out != null && into != null)) {
        unread++;
        continue;
      }
      final text = _cell(row, _name);
      final status = statusOf(_cell(row, _status), ifMissing: EntryStatus.settled);
      found.add(
        Candidate(
          amountPaise: money.paise,
          direction: out != null
              ? PaymentDirection.outgoing
              : into != null
              ? PaymentDirection.incoming
              : _wayOf(_cell(row, _type)) ??
                    money.sign ??
                    (minus ? PaymentDirection.incoming : PaymentDirection.unknown),
          at: time == null ? day.noon : day.start.add(time),
          timeKnown: time != null,
          payee: payeeOf(text.replaceFirst(_lead, '')),
          // The number UPI gave it is also in the payment alert. The bank's own isn't.
          reference: _upiReference.stringMatch(text) ?? referenceOf(_cell(row, _reference)),
          source: EntrySource.statement,
          status: status,
          shaky: status == EntryStatus.unknown,
          batch: batch,
        ),
      );
    }
    if (found.length <= mostRows) return TableRead(found, unread: unread, older: 0);
    final order = [for (var i = 0; i < found.length; i++) i]
      ..sort((a, b) {
        final newest = found[b].at.compareTo(found[a].at);
        return newest != 0 ? newest : a.compareTo(b);
      });
    final kept = order.take(mostRows).toSet();
    return TableRead(
      [
        for (final (i, payment) in found.indexed)
          if (kept.contains(i)) payment,
      ],
      unread: unread,
      older: found.length - mostRows,
    );
  }

  /// What comes before the name.
  static final _lead = RegExp(
    r'^(?:(?:paid|sent|payment|transfer(?:red)?) to|(?:received|payment|money received) from'
    r'|(?:POS|ECOM|PCD)(?: \d*[xX*]{2,}\d*)?)[ /-]+',
    caseSensitive: false,
  );
  static final _upiReference = RegExp(r'(?<![A-Za-z\d])\d{12}(?![A-Za-z\d])');

  static PaymentDirection? _wayOf(String type) {
    final word = type.toLowerCase().replaceAll(_letters, '');
    if (word == 'd' || word == 'dr' || word.contains('debit') || word == 'paid' || word == 'sent') {
      return PaymentDirection.outgoing;
    }
    if (word == 'c' || word == 'cr' || word.contains('credit') || word == 'received') {
      return PaymentDirection.incoming;
    }
    return null;
  }
}

/// What an amount cell says. [paise] is null if there is something there that isn't an exact amount.
class _Money {
  const _Money(this.paise, this.sign);
  final int? paise;
  final PaymentDirection? sign;

  static final _currency = RegExp(r'₹|\bINR\b|\bRs\b\.?', caseSensitive: false);
  static final _way = RegExp(r'\(?\b(dr|cr|d|c)\b\.?\)?$', caseSensitive: false);
  static final _nothing = RegExp(r'^[-–—.0]*$');
  static final _long = RegExp(r'^\d+\.\d{3,}$');

  /// Null if the cell is empty or zero.
  static _Money? of(String cell) {
    var text = cell.replaceAll(_currency, '').trim();
    if (_nothing.hasMatch(text)) return null;
    PaymentDirection? sign;
    if (_way.firstMatch(text) case final way?) {
      sign = way[1]!.toLowerCase().startsWith('d')
          ? PaymentDirection.outgoing
          : PaymentDirection.incoming;
      text = text.substring(0, way.start).trim();
    }
    if (text.startsWith(RegExp('[-−(]'))) {
      sign ??= PaymentDirection.outgoing;
      text = text.replaceAll(RegExp(r'^[-−(]\s*|\)$'), '');
    } else if (text.startsWith('+')) {
      sign ??= PaymentDirection.incoming;
      text = text.substring(1).trim();
    }
    // Excel can hold 250.1 as 250.10000000000002.
    if (_long.hasMatch(text) && text.length > 12) {
      text = double.parse(text).toStringAsFixed(2);
    }
    return _Money(parseRupees(text), sign);
  }
}
