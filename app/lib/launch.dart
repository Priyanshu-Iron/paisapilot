import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'assistant/classify_client.dart';
import 'assistant/strategy_client.dart';
import 'assistant/voice_client.dart';
import 'domain/purpose_hints.dart';
import 'domain/strategy.dart';
import 'domain/voice.dart';

const _gateway = String.fromEnvironment('PAISAPILOT_GATEWAY');

/// The assistant is part of the build only when a gateway address is given to it.
ClassifyClient? connectedAssistant(PurposeHints hints) =>
    _gateway.isEmpty ? null : ClassifyClient(Uri.parse(_gateway), http.Client(), catalog: hints);

StrategyClient? connectedStrategist(StrategyCatalog strategies) => _gateway.isEmpty
    ? null
    : StrategyClient(Uri.parse(_gateway), http.Client(), catalog: strategies);

/// For the browser demo only.
VoiceClient? connectedVoice(VoiceCatalog voice) =>
    _gateway.isEmpty ? null : VoiceClient(Uri.parse(_gateway), http.Client(), catalog: voice);

Future<Map<String, dynamic>> bundledJson(String name) async =>
    jsonDecode(await rootBundle.loadString('assets/shared/$name')) as Map<String, dynamic>;

Future<PurposeHints> bundledHints() async =>
    PurposeHints.fromJson(await bundledJson('purpose_hints.json'));

Future<StrategyCatalog> bundledStrategies() async =>
    StrategyCatalog.fromJson(await bundledJson('strategies.json'));
