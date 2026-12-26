import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import 'assistant/gateway.dart';
import 'capture/browser_files.dart';
import 'capture/browser_recorder.dart';
import 'capture/recorder.dart';
import 'demo/clip_player_web.dart';
import 'demo/missed_page.dart';
import 'demo/samples.dart';
import 'launch.dart';

/// The "Missed payments" page with a real gateway behind it, for browsers only:
///
///     flutter build web -t lib/launch_live.dart \
///       --dart-define=PAISAPILOT_GATEWAY=https://... --dart-define=PAISAPILOT_TRIAL=true
///
/// It never has a Sarvam key. A code or a trial is kept in memory until the page closes. Without
/// a gateway it only has saved examples, like the page in the demo.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Screen readers get real elements from the start, without having to find a hidden button.
  SemanticsBinding.instance.ensureSemantics();
  showFontLicense();
  await loadHindiFont();
  final assistant = assistantFor(MemoryCodeStore(), offersTrial: buildOffersTrial);
  final visit = MissedPayments(
    samples: await Samples.load(rootBundle),
    hints: await bundledHints(),
    strategies: await bundledStrategies(),
    now: DateTime.now,
    player: browserPlayer(),
    live: assistant == null
        ? null
        : (
            assistant: assistant,
            recap: RecapTools(recorder: BrowserRecorder(), player: browserPlayer()),
            choose: chooseInBrowser,
          ),
  );
  await visit.loaded;
  listenForDrops(visit.drop);
  runApp(MissedApp(visit));
}
