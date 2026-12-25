import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'assistant/classify_client.dart';
import 'domain/purpose_hints.dart';

const _gateway = String.fromEnvironment('PAISAPILOT_GATEWAY');

/// The assistant is part of the build only when a gateway address is given to it.
ClassifyClient? connectedAssistant() =>
    _gateway.isEmpty ? null : ClassifyClient(Uri.parse(_gateway), http.Client());

Future<Map<String, dynamic>> bundledJson(String name) async =>
    jsonDecode(await rootBundle.loadString('assets/shared/$name')) as Map<String, dynamic>;

Future<PurposeHints> bundledHints() async =>
    PurposeHints.fromJson(await bundledJson('purpose_hints.json'));
