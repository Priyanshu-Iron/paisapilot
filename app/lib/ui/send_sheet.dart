import 'package:material_ui/material_ui.dart';

import '../domain/purpose_hints.dart';
import 'theme.dart';

/// Start empty on every attempt. Only the catalog enters this sheet.
Future<List<String>?> choosePurpose(BuildContext context, PurposeHints hints) {
  final selected = <String>{};
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Quiet.canvas,
    builder: (context) => FractionallySizedBox(
      heightFactor: 0.85,
      child: StatefulBuilder(
        builder: (context, setState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    children: [
                      Text(
                        'Choose purpose words',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 6),
                      Text('Pick up to ${hints.maxHints} words about the purchase. Avoid names.'),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final word in hints.catalog)
                            FilterChip(
                              label: Text(word),
                              selected: selected.contains(word),
                              onSelected:
                                  selected.length == hints.maxHints && !selected.contains(word)
                                  ? null
                                  : (on) => setState(() {
                                      if (on) {
                                        selected.add(word);
                                      } else {
                                        selected.remove(word);
                                      }
                                    }),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: selected.isEmpty
                      ? null
                      : () => Navigator.pop(context, selected.toList()),
                  child: Text('Preview message (${selected.length})'),
                ),
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Shows exactly what would leave the phone. Returns true only for an explicit "Send once".
///
/// [body] is the complete request, and [purpose] says who gets it and what for. If [body] is a
/// code for something the gateway holds, [passedOn] shows that too, with a label.
Future<bool> confirmSend(
  BuildContext context, {
  required String title,
  required String body,
  required String purpose,
  ({String label, Widget content})? passedOn,
}) async =>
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
              Text(title, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 6),
              const Text('This is the whole message:'),
              const SizedBox(height: 10),
              _Sent(
                child: Text(
                  body,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                ),
              ),
              if (passedOn != null) ...[
                const SizedBox(height: 14),
                Text(passedOn.label),
                const SizedBox(height: 10),
                _Sent(child: passedOn.content),
              ],
              const SizedBox(height: 14),
              Text(purpose),
              const SizedBox(height: 8),
              const Text(
                'Your access code goes with it, to the gateway only. '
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

class _Sent extends StatelessWidget {
  const _Sent({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Quiet.muted),
    ),
    child: Padding(padding: const EdgeInsets.all(14), child: child),
  );
}
