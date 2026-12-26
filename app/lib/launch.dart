import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'assistant/gateway.dart';
import 'domain/purpose_hints.dart';
import 'domain/strategy.dart';

/// The assistant is part of the build only when a gateway address is given to it. An address that
/// isn't allowed leaves it out too. The access code is never part of the build.
AssistantConnection? assistantFor(
  CodeStore store, {
  String address = const String.fromEnvironment('PAISAPILOT_GATEWAY'),
}) {
  if (address.isEmpty) return null;
  try {
    return AssistantConnection(
      address: Uri.parse(address),
      newClient: http.Client.new,
      store: store,
    );
  } on Object {
    debugPrint('PAISAPILOT_GATEWAY isn’t allowed in this build, so the assistant is left out.');
    return null;
  }
}

Future<Map<String, dynamic>> bundledJson(String name) async =>
    jsonDecode(await rootBundle.loadString('assets/shared/$name')) as Map<String, dynamic>;

Future<PurposeHints> bundledHints() async =>
    PurposeHints.fromJson(await bundledJson('purpose_hints.json'));

Future<StrategyCatalog> bundledStrategies() async =>
    StrategyCatalog.fromJson(await bundledJson('strategies.json'));
