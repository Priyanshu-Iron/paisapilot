/// Reads the CSV and Excel files that banks and payment apps export. It all happens on this
/// device: nothing here can send anything.
library;

import 'dart:convert';
import 'dart:typed_data';

import '../domain/calendar.dart';
import '../domain/candidate.dart';
import '../domain/entry.dart';
import '../domain/money.dart';
import 'card_wording.dart';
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
    return _best(sheetsIn(bytes), now, batch);
  }
  final text = _decode(bytes);
  if (text == null) return const NoTable();
  return _best(
    [
      for (final separator in const [',', '\t', ';', '|']) _split(text, separator),
    ],
    now,
    batch,
  );
}

/// The first table with payments in it. What a bank sums up above the table can look like one.
TableOutcome _best(Iterable<List<List<String>>> sheets, DateTime now, String batch) {
  TableRead? empty;
  for (final rows in sheets) {
    for (final table in _Table.allIn(rows)) {
      final read = table.read(now: now, batch: batch);
      if (read.payments.isNotEmpty) return read;
      if (empty == null || empty.unread == 0) empty = read;
    }
  }
  return empty ?? const NoTable();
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
  // Whether the cell has had nothing but spaces so far.
  var blank = true;
  void endCell() {
    row.add('$cell');
    cell.clear();
    blank = true;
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
    } else if (c == '"' && blank) {
      cell.clear();
      quoted = true;
      blank = false;
    } else if (c == separator) {
      endCell();
    } else if (c == '\n' || c == '\r') {
      if (c == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      endCell();
      rows.add(row);
      row = [];
    } else {
      cell.write(c);
      blank = blank && c.trim().isEmpty;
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
  static Iterable<_Table> allIn(List<List<String>> rows) sync* {
    for (final (i, row) in rows.take(60).indexed) {
      final names = [for (final cell in row) cell.toLowerCase().replaceAll(_letters, '')];
      final table = _Table._(rows, i, names);
      final date = table._date;
      // With the wrong separator a whole line is one column.
      if (date != null &&
          [table._debit, table._credit, table._amount].any((c) => c != null && c != date)) {
        yield table;
      }
    }
  }

  /// The first column that [fits], trying each test in turn.
  int? _column(List<bool Function(String name)> fits) {
    for (final test in fits) {
      final at = _names.indexWhere((name) => name.isNotEmpty && name.length < 40 && test(name));
      if (at >= 0) return at;
    }
    return null;
  }

  /// A column that isn't about the rupees of each payment.
  static bool _isOther(String n) =>
      n.endsWith('bal') ||
      RegExp(
        'balance|limit|card|due|outstanding|minimum|point|account(?:no|number|name)?\$'
        '|intl|international|foreign|original|fcy|usd',
      ).hasMatch(n);
  static bool _isOut(String n) =>
      n == 'dr' ||
      RegExp(r'debit|withdraw|paidout|moneyout|dramount|amountdr$|drcr|crdr').hasMatch(n);
  static bool _isIn(String n) =>
      n == 'cr' ||
      RegExp(r'credit|deposit|paidin|moneyin|cramount|amountcr$|drcr|crdr').hasMatch(n);

  static bool _isDay(String n) =>
      n.contains('date') && !RegExp('due|birth|statement|from').hasMatch(n) && n.length < 25;

  late final int? _date = _column([
    (n) => _isDay(n) && !n.contains('value'),
    (n) => n == 'dt' || n == 'txndt' || n == 'trandt',
    (n) => _isDay(n) || n == 'valuedt',
  ]);
  late final int? _time = _column([
    (n) => n == 'time' || n.endsWith('time') && !n.contains('date'),
  ]);
  static bool _isAmount(String n) =>
      !_isOther(n) &&
      (n.contains('amount') || n == 'amt' || n == 'inr' || n == 'rs') &&
      _isOut(n) == _isIn(n);

  late final int? _debit = _column([(n) => !_isOther(n) && _isOut(n) && !_isIn(n)]);
  late final int? _credit = _column([(n) => !_isOther(n) && _isIn(n) && !_isOut(n)]);
  late final int? _amount = _column([
    (n) => _isAmount(n) && RegExp(r'inr|rs$|rupee').hasMatch(n),
    (n) => _isAmount(n) && RegExp(r'^(?:transaction|txn|tran)?(?:amount|amt)').hasMatch(n),
    _isAmount,
  ]);
  late final int? _type = _column([
    (n) => n == 'drcr' || n == 'crdr' || n == 'debitcredit' || n == 'creditdebit' || n == 'dc',
    (n) => n.contains('amount') && n.endsWith('sign'),
    (n) => n == 'type' || n == 'transactiontype' || n == 'txntype' || n == 'trantype',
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
      column == null || column >= row.length ? '' : row[column].replaceAll(_wrapped, '');

  /// One large bank writes `~|~` between the columns of its cards.
  static final _wrapped = RegExp(r'^[\s~]+|[\s~]+$');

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
  static final _compact = RegExp(r'^(20\d{2})(\d{2})(\d{2})$');

  /// "05 Dec 26". On a screenshot such a number could be a time, but not in a column of days.
  static final _shortYear = RegExp(
    r'^(\d{1,2}) ([a-z]{3,9}) (\d{2})(?![\d:])(?!\s*[ap]\.?m)',
    caseSensitive: false,
  );
  static final _dayLike = RegExp(r'^\d{8}$|^\d{1,4}[ /.-][A-Za-z\d]{1,9}[ /.,-]+\d{2,4}');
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
    final (:minus, :plain) = _signs;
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
          (monthFirst
                  ? written.replaceFirstMapped(_numbers, (m) => '${m[3]}${m[2]}${m[1]}')
                  : written)
              .replaceFirstMapped(_compact, (m) => '${m[1]}-${m[2]}-${m[3]}')
              .replaceFirstMapped(_shortYear, (m) => '${m[1]}-${m[2]}-${m[3]}'),
          today,
        );
        time = timeOf(_clock.stringMatch('$written ${_cell(row, _time)}'));
      }
      // Midnight to the second is how a file writes that it doesn't know.
      if (time == Duration.zero) time = null;

      final (out, into) = (_Money.of(_cell(row, _debit)), _Money.of(_cell(row, _credit)));
      final money = out ?? into ?? _Money.of(_cell(row, _amount));
      final text = _cell(row, _name);
      if (_sum.hasMatch(text)) continue;
      if (money == null) {
        // A dated transaction with blank amount cells still needs attention. Ignore
        // separators, headings and explicit zero amounts.
        if (day != null &&
            (text.isNotEmpty || _cell(row, _reference).isNotEmpty) &&
            [_debit, _credit, _amount].every((column) => _cell(row, column).isEmpty)) {
          unread++;
        }
        continue;
      }
      if (day == null) {
        if (_dayLike.hasMatch(written) || written.isEmpty && text.isNotEmpty) {
          unread++;
        } else if (money.paise != null && written.isNotEmpty) {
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
      final status = statusOf(_cell(row, _status), ifMissing: EntryStatus.settled);
      found.add(
        Candidate(
          amountPaise: money.paise,
          // Only explicit repayments. A card purchase can be a debit too.
          kind: explicitCardBill.hasMatch(text) ? EntryKind.transfer : null,
          direction: out != null
              ? PaymentDirection.outgoing
              : into != null
              ? PaymentDirection.incoming
              : _wayOf(_cell(row, _type)) ??
                    money.way ??
                    (money.minus
                        ? minus
                        : _cell(row, _type).isEmpty || minus != PaymentDirection.unknown
                        ? plain
                        : PaymentDirection.unknown),
          at: time == null ? day.noon : day.start.add(time),
          timeKnown: time != null,
          payee: payeeOf(text.replaceFirst(_lead, '').replaceFirst(_tail, '')),
          reference: _numberOf(text, _cell(row, _reference)),
          source: EntrySource.statement,
          status: status,
          shaky: status == EntryStatus.unknown,
          batch: batch,
        ),
      );
    }
    // With no day that can be read, it's the days that are the problem.
    if (found.isEmpty) unread += undated;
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
    r'|(?:to|by) transfer(?:[ -]INB)?|(?:POS|ECOM|PCD)(?: \d*[xX*]{2,}\d*)?)[ /-]+',
    caseSensitive: false,
  );

  static final _tail = RegExp(r'[\s/-]+$');

  /// Lines that sum up others. Shops can have such names too, such as Total Gas.
  static final _sum = RegExp(
    r'^\W*(?:(?:opening|closing|available|current|ledger|total)\s+bal(?:ance)?\b'
    r'|bal(?:ance)?(?:\s+(?:b/?f|c/?f|brought|carried)\b.*)?\W*$|[bc]/?f\W*$'
    r'|(?:brought|carried)\s+forward'
    r'|(?:grand\s+|transaction\s+|sub[ -]?)?totals?(?:\s+(?:debits?|credits?|amount|withdrawals?|deposits?))?\W*$)',
    caseSensitive: false,
  );

  /// What a minus, and an amount with neither a sign nor a word, say about where the money went.
  /// A bank account counts down when something is paid, and a card counts up.
  ({PaymentDirection minus, PaymentDirection plain}) get _signs {
    var (minuses, plains) = (0, 0);
    var (paidOut, paidIn, onlyPaidBack) = (false, false, true);
    for (final row in _rows.skip(_head + 1)) {
      final money = _Money.of(_cell(row, _amount));
      if (money?.paise == null || _sum.hasMatch(_cell(row, _name))) continue;
      final way = _wayOf(_cell(row, _type)) ?? money!.way;
      if (way != null) {
        way == PaymentDirection.outgoing ? paidOut = true : paidIn = true;
      } else if (money!.minus) {
        minuses++;
        onlyPaidBack = onlyPaidBack && _paidBack.hasMatch(_cell(row, _name));
      } else {
        plains++;
      }
    }
    const out = PaymentDirection.outgoing;
    const into = PaymentDirection.incoming;
    const unknown = PaymentDirection.unknown;
    if (minuses == 0) return (minus: unknown, plain: paidIn && !paidOut ? out : unknown);
    if (onlyPaidBack) return (minus: into, plain: out);
    return minuses >= plains ? (minus: out, plain: into) : (minus: unknown, plain: unknown);
  }

  // Autopay can be a debit from a bank account. It doesn't establish card signs.
  static final _paidBack = RegExp(
    r'payment (?:received|thank)|thank you|refund|revers|cash ?back',
    caseSensitive: false,
  );

  static final _twelve = RegExp(r'(?<![A-Za-z\d])\d{12}(?![A-Za-z\d])');
  static final _address = RegExp(r'[A-Za-z\d._]+(?:-\d{1,2})?@[A-Za-z\d.]+');
  static final _mobile = RegExp(r'^91[6-9]');
  static final _account = RegExp(
    r'(?:\ba/?c|\bacct?|\baccount|\bemi|\bloan|\bcard|\bpolicy|\bcustomer|\bconsumer'
    r'|\btransfer(?:red)? (?:to|from))\b[^A-Za-z\d]*(?:no\b[^A-Za-z\d]*)?$',
    caseSensitive: false,
  );

  /// The numbers in [text] that UPI may have given a payment. Phones, accounts and payment
  /// addresses can have 12 digits too.
  static Iterable<String> _numbersIn(String text) {
    final plain = text.replaceAll(_address, ' ');
    return [
      for (final m in _twelve.allMatches(plain))
        if (referenceKey(m[0]!) != '0' &&
            !_mobile.hasMatch(m[0]!) &&
            !_account.hasMatch(plain.substring(0, m.start)))
          m[0]!,
    ];
  }

  /// The number UPI gave a payment is also in its alert, and the bank's own isn't. Null if it isn't
  /// clear which is which: a wrong one can hide a payment or count it twice.
  static String? _numberOf(String narration, String cell) {
    final inText = _numbersIn(narration);
    for (final number in inText) {
      if (cell.isNotEmpty && referenceKey(number) == referenceKey(cell)) return number;
    }
    final all = {...inText, ..._numbersIn(cell.replaceFirst(RegExp(r'^0+(?=\d{12}$)'), ''))};
    return switch (all.length) {
      0 => referenceOf(cell),
      1 => all.single,
      _ => null,
    };
  }

  static PaymentDirection? _wayOf(String type) {
    final word = type.toLowerCase().replaceAll(_letters, '');
    // How it was paid, not which way.
    if (word.contains('card')) return null;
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
  const _Money(this.paise, this.way, {required this.minus});
  final int? paise;

  /// From a word or a plus.
  final PaymentDirection? way;
  final bool minus;

  static final _currency = RegExp(r'₹|\bINR\b|\bRs\b\.?', caseSensitive: false);
  static final _way = RegExp(r'\(?(?<![a-z])(dr|cr|d|c)\b\.?\)?$', caseSensitive: false);
  static final _nothing = RegExp(r'^[-–—.0]*$');
  static final _long = RegExp(r'^\d+\.\d{3,}$');

  /// Null if the cell is empty or zero.
  static _Money? of(String cell) {
    var text = cell.replaceAll(_currency, '').trim();
    if (_nothing.hasMatch(text)) return null;
    PaymentDirection? said;
    if (_way.firstMatch(text) case final way?) {
      said = way[1]!.toLowerCase().startsWith('d')
          ? PaymentDirection.outgoing
          : PaymentDirection.incoming;
      text = text.substring(0, way.start).trim();
    }
    final minus = text.startsWith(RegExp('[-−(]'));
    if (minus) {
      text = text.replaceAll(RegExp(r'^[-−(]\s*|\)$'), '');
    } else if (text.startsWith('+')) {
      said ??= PaymentDirection.incoming;
      text = text.substring(1).trim();
    }
    // Excel can hold 250.1 as 250.10000000000002.
    if (_long.hasMatch(text) && text.length > 12) {
      text = double.parse(text).toStringAsFixed(2);
    }
    return _Money(parseRupees(text), said, minus: minus);
  }
}
