import 'dart:convert';

import 'package:http/http.dart' as http;

typedef Part = ({String? filename, String? type, List<int> bytes});

/// The parts of a form as they would go over the network, by name.
Map<String, List<Part>> partsOf(http.Request request) {
  final boundary = RegExp('boundary=(.+)').firstMatch(request.headers['content-type']!)![1]!;
  final parts = <String, List<Part>>{};
  final whole = latin1.decode(request.bodyBytes);
  for (final piece in whole.split('--$boundary').skip(1)) {
    if (piece.startsWith('--')) break;
    final split = piece.indexOf('\r\n\r\n');
    final head = piece.substring(0, split);
    final body = piece.substring(split + 4, piece.length - 2);
    String? inHead(String pattern) =>
        RegExp(pattern, caseSensitive: false).firstMatch(head)?.group(1);
    parts.putIfAbsent(inHead('[; ]name="([^"]*)"')!, () => []).add((
      filename: inHead('filename="([^"]*)"'),
      type: inHead('content-type: ([^\r\n]+)'),
      bytes: latin1.encode(body),
    ));
  }
  return parts;
}

String textOf(Part part) => utf8.decode(part.bytes);
