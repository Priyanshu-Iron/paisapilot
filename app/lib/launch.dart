import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'assistant/gateway.dart';
import 'assistant/own_key.dart';
import 'assistant/prompts.dart';
import 'domain/purpose_hints.dart';
import 'domain/strategy.dart';
import 'ui/theme.dart' show hindiFont, otherScripts;

/// The assistant is part of the build only when a gateway address is given to it. An address that
/// isn't allowed leaves it out too. The access code is never part of the build.
AssistantConnection? assistantFor(
  CodeStore store, {
  String address = const String.fromEnvironment('PAISAPILOT_GATEWAY'),
  bool offersTrial = false,
}) {
  if (address.isEmpty) return null;
  try {
    return AssistantConnection(
      address: Uri.parse(address),
      newClient: http.Client.new,
      store: store,
      offersTrial: offersTrial,
    );
  } on Object {
    debugPrint('PAISAPILOT_GATEWAY isn’t allowed in this build, so the assistant is left out.');
    return null;
  }
}

/// Whether a person may start a free trial or use their own key is decided by the build too, and
/// only phones have either.
const buildOffersTrial = bool.fromEnvironment('PAISAPILOT_TRIAL');
const buildOffersOwnKey = bool.fromEnvironment('PAISAPILOT_BYOK');

Future<OwnKeyConnection> ownKeyConnection(CodeStore store) async => OwnKeyConnection(
  newClient: http.Client.new,
  store: store,
  prompts: SarvamPrompts(
    prompts: await bundledJson('prompts.json'),
    strategies: await bundledJson('strategies.json'),
    capture: await bundledJson('capture.json'),
  ),
);

void showFontLicense() => LicenseRegistry.addLicense(() async* {
  yield LicenseEntryWithLineBreaks(const [
    'Noto Sans',
  ], await rootBundle.loadString('assets/fonts/OFL.txt'));
});

/// A web page may not fetch a font, so it brings its own.
Future<void> loadHindiFont() => (FontLoader(
  hindiFont,
)..addFont(rootBundle.load('assets/demo/NotoSansDevanagari-Regular.ttf'))).load();

/// For the web demo, which offers every language. Text that is already on the page is drawn
/// again when these arrive, so nothing has to wait for them.
Future<void> loadOtherScripts() => Future.wait([
  for (final script in otherScripts)
    (FontLoader(
      'Noto Sans $script',
    )..addFont(rootBundle.load('assets/demo/NotoSans$script-Regular.ttf'))).load(),
]);

Future<Map<String, dynamic>> bundledJson(String name) async =>
    jsonDecode(await rootBundle.loadString('assets/shared/$name')) as Map<String, dynamic>;

Future<PurposeHints> bundledHints() async =>
    PurposeHints.fromJson(await bundledJson('purpose_hints.json'));

Future<StrategyCatalog> bundledStrategies() async =>
    StrategyCatalog.fromJson(await bundledJson('strategies.json'));
