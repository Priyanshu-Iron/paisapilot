import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import 'theme.dart';

/// Shows exactly what would leave the phone. Returns true only for an explicit "Send once".
Future<bool> confirmSend(BuildContext context, HintPreview preview) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Quiet.canvas,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                preview.hints.length == 1 ? 'Send this word?' : 'Send these words?',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              const Text('This is the whole message:'),
              const SizedBox(height: 10),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Quiet.muted),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    preview.body,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'It goes through the PaisaPilot gateway to Sarvam 105B, which suggests a '
                'category. The shop’s full name, the amount, the date and the alert stay on '
                'this phone.',
              ),
              const SizedBox(height: 8),
              const Text(
                'Sarvam may keep what it receives. It can’t be taken back after sending.',
                style: TextStyle(color: Quiet.muted),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Send once'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Don’t send'),
              ),
            ],
          ),
        ),
      ),
    ) ??
    false;
