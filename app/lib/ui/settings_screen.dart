import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/device_capture.dart';
import '../discovery/upi_discovery.dart';
import 'capture_settings.dart';
import 'language_picker.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

Future<void> eraseWithCapture(
  BuildContext context,
  LedgerController controller,
  DeviceCapture? capture,
  Strings s,
) async {
  final session = controller.generation;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => Speech(
      s,
      child: AlertDialog(
        scrollable: true,
        title: Text(s.eraseTitle),
        content: Text([s.eraseDetail, if (capture != null) s.eraseAndroid].join(' ')),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(s.keep)),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Quiet.red),
            child: Text(s.erase),
          ),
        ],
      ),
    ),
  );
  if (confirmed != true || !context.mounted || session != controller.generation) return;
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..removeCurrentSnackBar();
  try {
    if (capture == null) {
      await controller.eraseAll();
    } else {
      await capture.forget(eraseLedger: true);
    }
  } on Object {
    // DeviceApp owns recovery after it disposes this navigation stack.
    if (context.mounted && session == controller.generation) showMessage(context, s.eraseFailed);
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({required this.controller, this.capture, this.discovery, super.key})
    : assert(capture == null || discovery != null);
  final LedgerController controller;
  final DeviceCapture? capture;

  /// Always set when [capture] is.
  final UpiDiscovery? discovery;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final s = Strings.of(controller.data.language);
      final session = controller.generation;
      bool active() => context.mounted && !controller.erasing && session == controller.generation;
      return Speech(
        s,
        child: Scaffold(
          appBar: AppBar(title: Text(s.settings)),
          body: ScreenBody(
            children: [
              if (!kIsWeb)
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Language / भाषा', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 10),
                      LanguagePicker(controller: controller),
                    ],
                  ),
                ),
              if (capture case final capture?)
                CaptureSettings(capture: capture, controller: controller, discovery: discovery!),
              Panel(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(s.assistant),
                  subtitle: Text(controller.hasAssistant ? s.assistantConsent : s.assistantOff),
                  value: controller.data.aiEnabled && controller.hasAssistant,
                  onChanged: !controller.hasAssistant
                      ? null
                      : (value) async {
                          if (!active()) return;
                          try {
                            await controller.setAiEnabled(value);
                          } on Object {
                            if (context.mounted && active()) showMessage(context, s.saveFailed);
                          }
                        },
                ),
              ),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.yourData, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    if (kIsWeb)
                      const Text('Sample data is kept in memory for this session.')
                    else ...[
                      Text(s.localBody),
                      Text(capture == null ? s.iosBackup : s.androidBackup),
                    ],
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () {
                        if (active()) eraseWithCapture(context, controller, capture, s);
                      },
                      style: TextButton.styleFrom(foregroundColor: Quiet.red),
                      child: Text(s.erase),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
