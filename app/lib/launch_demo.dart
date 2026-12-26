import 'package:material_ui/material_ui.dart';

import 'demo/demo.dart';
import 'launch.dart';
import 'ui/app.dart';

/// Browsers only ever get the sample week. Nothing typed here is stored.
Future<void> launch() async {
  final hints = await bundledHints();
  final strategies = await bundledStrategies();
  final demo = Demo.fromJson(await bundledJson('canonical_week.json'));
  final controller = demo.controller(
    hints: hints,
    strategies: strategies,
    ai: connectedAssistant(hints),
    strategist: connectedStrategist(strategies),
  );
  await controller.load();
  runApp(PaisaPilotApp(controller: controller, demo: demo));
}
