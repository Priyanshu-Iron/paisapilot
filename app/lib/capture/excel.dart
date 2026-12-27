import 'dart:convert';
import 'dart:typed_data';

import 'package:xml/xml.dart' show XmlException;
import 'package:xml/xml_events.dart';

import 'inflate_web.dart' if (dart.library.io) 'inflate_io.dart';

/// The most one part of a workbook may hold once it is unpacked. A 5 MB file can claim to be
/// thousands of times bigger.
const _mostUnpacked = 16 * 1024 * 1024;
const _mostRows = 20000;
const _mostColumns = 60;

/// Whether this build can read a modern Excel file at all.
const readsExcel = canInflate;

/// The cells of each of the first sheets, as text. Numbers and days stay numbers. Empty if this
/// isn't a workbook or it is damaged. Nothing in a workbook is ever run.
List<List<List<String>>> sheetsIn(Uint8List bytes) {
  final parts = _partsIn(bytes);
  // The events are made while they are read. All of them together need far more memory.
  T? read<T>(String name, T Function(Iterable<XmlEvent> events) use) {
    final packed = parts[name];
    if (packed == null) return null;
    final (:data, :deflated) = packed;
    final plain = deflated ? inflate(data, most: _mostUnpacked) : data;
    if (plain == null) return null;
    try {
      return use(parseEvents(utf8.decode(plain, allowMalformed: true)));
    } on XmlException {
      return null;
    }
  }

  final shared = read('xl/sharedStrings.xml', _strings) ?? const [];
  return [
    for (var number = 1; number <= 3; number++)
      ?read('xl/worksheets/sheet$number.xml', (events) => _rows(events, shared)),
  ];
}

/// Text in a cell may be cut into pieces that look different. [XmlTextEvent] is any of them.
List<String> _strings(Iterable<XmlEvent> events) {
  final all = <String>[];
  final text = StringBuffer();
  var inText = false;
  for (final event in events) {
    switch (event) {
      case XmlStartElementEvent(localName: 't', isSelfClosing: false):
        inText = true;
      case XmlEndElementEvent(localName: 't'):
        inText = false;
      case XmlTextEvent(:final value) when inText:
        text.write(value);
      case XmlEndElementEvent(localName: 'si') ||
          XmlStartElementEvent(localName: 'si', isSelfClosing: true):
        all.add('$text');
        text.clear();
      default:
    }
  }
  return all;
}

List<List<String>> _rows(Iterable<XmlEvent> events, List<String> shared) {
  final rows = <List<String>>[];
  var cells = <String>[];
  var column = -1;
  String? type;
  final value = StringBuffer();
  var reading = false;
  for (final event in events) {
    switch (event) {
      case XmlStartElementEvent(localName: 'row'):
        cells = [];
        column = -1;
        if (rows.length == _mostRows) return rows;
        rows.add(cells);
      case final XmlStartElementEvent cell when cell.localName == 'c':
        column = _columnOf(cell.getAttribute('r')) ?? column + 1;
        type = cell.getAttribute('t');
        value.clear();
      case XmlStartElementEvent(localName: 'v' || 't', isSelfClosing: false):
        reading = true;
      case XmlEndElementEvent(localName: 'v' || 't'):
        reading = false;
      case XmlTextEvent(value: final text) when reading:
        value.write(text);
      case XmlEndElementEvent(localName: 'c') when column < _mostColumns:
        while (cells.length < column) {
          cells.add('');
        }
        final text = '$value';
        cells.add(switch (type) {
          's' => shared.elementAtOrNull(int.tryParse(text) ?? -1) ?? '',
          null || 'n' => _number(text),
          'e' => '',
          _ => text,
        });
      default:
    }
  }
  return rows;
}

/// `B4` is in the second column.
int? _columnOf(String? place) {
  var column = 0;
  for (final unit in (place ?? '').codeUnits) {
    if (unit < 0x41 || unit > 0x5a) break;
    column = column * 26 + unit - 0x40;
    if (column > _mostColumns) return _mostColumns;
  }
  return column == 0 ? null : column - 1;
}

/// Excel may write a long reference as 7.3E+11, or half a rupee as 0.5.
String _number(String text) {
  if (!text.contains(RegExp('[eE]'))) return text;
  final value = double.tryParse(text);
  return value == null || value.abs() >= 1e15
      ? text
      : value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toString();
}

typedef _Part = ({Uint8List data, bool deflated});

/// Reads the list at the end of a ZIP file. Empty if anything about it is odd.
Map<String, _Part> _partsIn(Uint8List bytes) {
  final view = ByteData.sublistView(bytes);
  int u16(int at) => view.getUint16(at, Endian.little);
  int u32(int at) => view.getUint32(at, Endian.little);
  try {
    var end = bytes.length - 22;
    while (end >= 0 && u32(end) != 0x06054b50) {
      end--;
    }
    if (end < 0) return const {};
    final parts = <String, _Part>{};
    var at = u32(end + 16);
    for (var left = u16(end + 10); left > 0; left--) {
      if (u32(at) != 0x02014b50) return const {};
      final (method, size, nameSize) = (u16(at + 10), u32(at + 20), u16(at + 28));
      final name = latin1.decode(Uint8List.sublistView(bytes, at + 46, at + 46 + nameSize));
      final local = u32(at + 42);
      final start = local + 30 + u16(local + 26) + u16(local + 28);
      if (method == 0 || method == 8) {
        parts[name] = (
          data: Uint8List.sublistView(bytes, start, start + size),
          deflated: method == 8,
        );
      }
      at += 46 + nameSize + u16(at + 30) + u16(at + 32);
    }
    return parts;
  } on RangeError {
    return const {};
  }
}
