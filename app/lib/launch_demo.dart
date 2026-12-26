import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'assistant/gateway.dart';
import 'assistant/voice_client.dart';
import 'demo/clip_player_none.dart' if (dart.library.js_interop) 'demo/clip_player_web.dart';
import 'demo/demo.dart';
import 'demo/voice_demo.dart';
import 'domain/voice.dart';
import 'launch.dart';
import 'ui/app.dart';
import 'ui/voice_screens.dart' show hindiFont;

/// Browsers only ever get the sample week. Nothing typed here is stored.
Future<void> launch() async {
  final hints = await bundledHints();
  final strategies = await bundledStrategies();
  final assistant = assistantFor(MemoryCodeStore());
  final demo = Demo.fromJson(await bundledJson('canonical_week.json'));
  final controller = demo.controller(hints: hints, strategies: strategies, assistant: assistant);
  await controller.load();
  final catalog = VoiceCatalog.fromJson(
    jsonDecode(await rootBundle.loadString('assets/voice/voice.json')) as Map<String, dynamic>,
  );
  // Only the voice demo shows Hindi in the browser, and the page may not fetch a font.
  final hindi = FontLoader(hindiFont)
    ..addFont(rootBundle.load('assets/demo/NotoSansDevanagari-Regular.ttf'));
  await hindi.load();
  runApp(
    PaisaPilotApp(
      controller: controller,
      demo: demo,
      voice: VoiceDemo(
        controller: controller,
        catalog: catalog,
        player: browserPlayer(),
        recording: (clip) async =>
            Uint8List.sublistView(await rootBundle.load('assets/voice/${clip.recording}')),
        client: assistant == null ? null : VoiceClient(assistant, catalog: catalog),
      ),
    ),
  );
}
