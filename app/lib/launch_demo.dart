import 'dart:convert';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'assistant/gateway.dart';
import 'assistant/own_key.dart';
import 'assistant/prompts.dart';
import 'assistant/voice_client.dart';
import 'demo/clip_player_none.dart' if (dart.library.js_interop) 'demo/clip_player_web.dart';
import 'demo/demo.dart';
import 'demo/demo_app.dart';
import 'demo/missed_page.dart';
import 'demo/pretend_phone.dart';
import 'demo/pretend_sarvam.dart';
import 'demo/samples.dart';
import 'demo/voice_demo.dart';
import 'domain/voice.dart';
import 'launch.dart';

/// Where Android would be. A browser has no payment apps or alerts to read.
final phone = PretendPhone();

void ensureBinding() {
  PretendPhoneBinding(phone);
  // Screen readers get real elements from the start, without having to find a hidden button.
  SemanticsBinding.instance.ensureSemantics();
}

Future<void> launch() async {
  // The first frame includes every language name. Prepare the fonts alongside the sample
  // data so Flutter never has to look for those scripts on an external font server.
  final (app, _) = await (demoApp(), loadOtherScripts()).wait;
  runApp(app);
}

/// The phone app from its first launch, on a pretend phone. Nothing typed here is stored.
///
/// Without a gateway in the build, which is how it is published, Sarvam is pretend too and there
/// is nothing that could make a request.
Future<DemoApp> demoApp() async {
  final month = await bundledJson('save_month.json');
  final hints = await bundledHints();
  final strategies = await bundledStrategies();
  final prompts = SarvamPrompts(
    prompts: await bundledJson('prompts.json'),
    strategies: await bundledJson('strategies.json'),
    capture: await bundledJson('capture.json'),
  );
  final sarvam = PretendSarvam(hints: hints, strategies: await bundledJson('strategies.json'));
  final hasGateway = assistantFor(MemoryCodeStore()) != null;
  final catalog = VoiceCatalog.fromJson(
    jsonDecode(await rootBundle.loadString('assets/voice/voice.json')) as Map<String, dynamic>,
  );
  await loadHindiFont();
  final samples = await Samples.load(rootBundle);
  final player = browserPlayer();
  return DemoApp(
    week: Demo.fromJson(await bundledJson('canonical_week.json')),
    month: Demo.fromJson(month),
    monthLater: Demo.fromJson(month['later'] as Map<String, dynamic>),
    phone: phone,
    hints: hints,
    strategies: strategies,
    pretendSarvam: !hasGateway,
    connect: (pass, key) => hasGateway
        ? (assistant: assistantFor(pass), ownKey: null)
        : (
            assistant: AssistantConnection(
              address: PretendSarvam.address,
              newClient: sarvam.client,
              store: pass,
              offersTrial: true,
            ),
            ownKey: OwnKeyConnection(newClient: sarvam.client, store: key, prompts: prompts),
          ),
    missed: () => MissedPayments(
      samples: samples,
      hints: hints,
      strategies: strategies,
      now: DateTime.now,
      player: player,
    ),
    voiceFor: (controller) => VoiceDemo(
      controller: controller,
      catalog: catalog,
      player: player,
      recording: (clip) async =>
          Uint8List.sublistView(await rootBundle.load('assets/voice/${clip.recording}')),
      client: hasGateway ? VoiceClient(controller.assistant!, catalog: catalog) : null,
    ),
  );
}
