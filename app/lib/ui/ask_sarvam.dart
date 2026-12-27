import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import 'ai_choice.dart';
import 'theme.dart';

/// The button that asks Sarvam 105B, or why there isn't one.
class AskSarvam extends StatelessWidget {
  const AskSarvam({
    required this.controller,
    required this.waiting,
    required this.again,
    required this.onAsk,
    required this.toGet,
    super.key,
  });

  final LedgerController controller;
  final bool waiting;

  /// Whether there is an answer already.
  final bool again;
  final VoidCallback onAsk;

  /// Ends "To ask Sarvam for".
  final String toGet;

  @override
  Widget build(BuildContext context) {
    if (controller.trialOver) return TrialOverPanel(controller: controller);
    if (!controller.canAskStrategy) {
      return Text(
        controller.offersAiChoice
            ? 'You’re offline. To ask Sarvam for $toGet, choose how in Settings.'
            : controller.assistant == null
            ? 'Sarvam isn’t connected in this version.'
            : controller.hasAssistant
            ? 'Turn on the Sarvam assistant in Settings to ask it for $toGet.'
            : 'Connect the Sarvam assistant in Settings to ask it for $toGet.',
        style: const TextStyle(color: Quiet.muted),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: waiting ? null : onAsk,
          icon: waiting
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.assistant_outlined),
          label: Text(
            waiting
                ? 'Sarvam is thinking'
                : again
                ? 'Ask again'
                : 'Ask Sarvam 105B',
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'You’ll see the exact message before anything is sent.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Quiet.muted),
        ),
      ],
    );
  }
}
