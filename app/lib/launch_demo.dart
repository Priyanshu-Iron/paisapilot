import 'package:material_ui/material_ui.dart';

import 'demo/demo.dart';
import 'launch.dart';
import 'ui/app.dart';

/// Browsers only ever get the sample week. Nothing typed here is stored.
Future<void> launch() async {
  final demo = Demo.fromJson(await bundledJson('canonical_week.json'));
  final controller = demo.controller(hints: await bundledHints(), ai: connectedAssistant());
  await controller.load();
  runApp(PaisaPilotApp(controller: controller, demo: demo));
}
