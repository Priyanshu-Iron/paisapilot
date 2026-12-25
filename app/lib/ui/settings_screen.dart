import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/device_capture.dart';
import 'capture_settings.dart';
import 'theme.dart';
import 'widgets.dart';

Future<bool> confirmErase(BuildContext context, {required bool android}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Erase everything?'),
        content: Text(
          'This deletes your ledger, plan, remembered shops and settings from this phone. It '
          'can’t be undone, and it can’t recall anything you already sent to Sarvam.'
          '${android ? ' Local capture will be disabled. Remove notification access separately in Android Settings.' : ''}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep my data'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Quiet.red),
            child: const Text('Erase everything'),
          ),
        ],
      ),
    ) ??
    false;

Future<bool> eraseWithCapture(
  BuildContext context,
  LedgerController controller,
  DeviceCapture? capture,
) async {
  if (!await confirmErase(context, android: capture != null)) return false;
  try {
    if (capture == null) {
      await controller.eraseAll();
    } else {
      await capture.forget(eraseLedger: true);
    }
    return true;
  } on CaptureEraseFailed {
    if (context.mounted) {
      showMessage(
        context,
        'Couldn’t confirm capture was cleared. Your ledger was kept. Retry erase.',
      );
    }
  } on Object {
    await capture?.refresh();
    if (context.mounted) {
      showMessage(
        context,
        capture == null
            ? 'Ledger erase failed. Retry erase.'
            : 'Capture is off. Ledger erase failed. Retry erase.',
      );
    }
  }
  return false;
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({required this.controller, this.capture, super.key});
  final LedgerController controller;

  /// Null where the app can't read payment alerts: on iPhone and in the browser.
  final DeviceCapture? capture;

  Future<void> _erase(BuildContext context) async {
    if (!await eraseWithCapture(context, controller, capture)) return;
    if (context.mounted) {
      showMessage(
        context,
        capture == null
            ? 'Everything was erased.'
            : 'Erased. Capture is off. Remove access separately in Android Settings.',
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Settings')),
    body: ListenableBuilder(
      listenable: controller,
      builder: (context, _) => ScreenBody(
        children: [
          if (capture case final capture?)
            CaptureSettings(capture: capture, controller: controller),
          Panel(
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Sarvam assistant'),
              subtitle: Text(
                !controller.hasAssistant
                    ? 'Not connected in this version. Everything else works without it.'
                    : 'Pick purpose words from a list and approve each message. '
                          'Shop names stay on this phone.',
              ),
              value: controller.data.aiEnabled && controller.hasAssistant,
              onChanged: !controller.hasAssistant ? null : controller.setAiEnabled,
            ),
          ),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Your data', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                const Text(
                  'Your ledger stays on this device. There’s no account, sync or tracking.',
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => _erase(context),
                  style: TextButton.styleFrom(foregroundColor: Quiet.red, padding: EdgeInsets.zero),
                  child: const Text('Erase everything'),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
