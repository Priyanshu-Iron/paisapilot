import 'dart:convert';
import 'dart:io';

import 'package:paisapilot/domain/purpose_hints.dart';

final sharedDir = Directory('../shared');

Map<String, dynamic> readShared(String path) =>
    jsonDecode(File('${sharedDir.path}/$path').readAsStringSync()) as Map<String, dynamic>;

final canonicalWeek = readShared('golden/canonical_week.json');
final classificationContract = readShared('golden/classification_contract.json');
final hints = PurposeHints.fromJson(readShared('purpose_hints.json'));

List<Map<String, dynamic>> maps(Object? list) =>
    (list! as List<dynamic>).cast<Map<String, dynamic>>();
