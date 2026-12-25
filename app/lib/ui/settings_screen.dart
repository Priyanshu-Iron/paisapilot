import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import 'theme.dart';
import 'widgets.dart';

Future<bool> confirmErase(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Erase everything?'),
        content: const Text(
          'This deletes your ledger, plan and remembered shops from this phone. It can’t be '
          'undone, and it can’t recall anything you already sent to Sarvam.',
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

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({required this.controller, super.key});
  final LedgerController controller;

  Future<void> _erase(BuildContext context) async {
    if (!await confirmErase(context)) return;
    await controller.eraseAll();
    if (context.mounted) showMessage(context, 'Everything was erased.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Settings')),
    body: ListenableBuilder(
      listenable: controller,
      builder: (context, _) => ScreenBody(
        children: [
          Panel(
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Sarvam assistant'),
              subtitle: Text(
                controller.ai == null
                    ? 'Not connected in this version. Everything else works without it.'
                    : 'Suggests a category when we don’t recognise a shop. You see the exact '
                          'words and approve each time.',
              ),
              value: controller.data.aiEnabled && controller.ai != null,
              onChanged: controller.ai == null ? null : controller.setAiEnabled,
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
