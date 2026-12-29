import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../demo/pretending.dart';
import '../domain/ai_route.dart';
import '../domain/media.dart';
import '../domain/purpose_hints.dart';
import 'privacy.dart';
import 'strings.dart';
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

/// Which way an approved message goes, and what goes with it.
final class Journey {
  const Journey._(this.via, this.note, {this.kept = _ours, this.instructions});

  /// Through the gateway, with an access code.
  static const gateway = Journey._(
    'through the PaisaPilot gateway',
    'Your access code goes with it, to the gateway only.',
  );

  /// Through the gateway without a code, for one of its own samples.
  static const openSample = Journey._(
    'through the PaisaPilot gateway',
    'No code goes with it, and nothing about you.',
  );

  /// For the route in use now. [path] and [body] say what is being asked.
  factory Journey.now(LedgerController controller, String path, String body) {
    if (controller.activeRoute == AiRoute.ownKey) {
      return Journey._(
        'straight from this phone, not through PaisaPilot,',
        'Your key goes with it, to Sarvam only. Sarvam charges your account.',
        kept:
            'How long Sarvam keeps it, and whether it trains its models on it, depends on the '
            'Sarvam product and the settings of your Sarvam account.',
        instructions: controller.ownKey!.prompts.instructions(path, body),
      );
    }
    final assistant = controller.assistant!;
    if (!assistant.isTrial) return gateway;
    final left = assistant.trialLeft;
    return Journey._(
      gateway.via,
      'Your trial pass goes with it, to the gateway only. This uses one of your free requests, '
      'even if no answer comes back.${left == null ? '' : ' You have $left left.'}',
    );
  }

  /// Sarvam's pages differ, and how our own account there is set hasn't been confirmed.
  static const _ours =
      'We can’t promise when Sarvam deletes this, or that it won’t be used to train its models. '
      'We haven’t confirmed those settings for our Sarvam account.';

  /// Fits after "It goes" and before "to Sarvam".
  final String via;
  final String note;

  /// What becomes of it at Sarvam.
  final String kept;

  /// The fixed text this phone adds for Sarvam. Null if the gateway adds it.
  final String? instructions;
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
  required Journey journey,
  ({String label, Widget content})? passedOn,
}) => _confirm(
  context,
  title: title,
  sent: [
    const Text('This is the whole message:'),
    const SizedBox(height: 10),
    _Sent(
      child: Text(body, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
    ),
    if (passedOn != null) ...[
      const SizedBox(height: 14),
      Text(passedOn.label),
      const SizedBox(height: 10),
      _Sent(child: passedOn.content),
    ],
  ],
  purpose: purpose,
  journey: journey,
);

/// Shows every file that would leave the phone, with its size. Returns true only for an explicit
/// "Send once".
Future<bool> confirmSendFiles(
  BuildContext context, {
  required List<MediaFile> files,
  required Journey journey,
}) {
  final pdfs = files.where((f) => f.kind == MediaKind.pdf).length;
  final what = switch (files.length) {
    1 => pdfs == 1 ? '1 PDF' : '1 image',
    final n =>
      '$n ${pdfs == 0
          ? 'images'
          : pdfs == n
          ? 'PDFs'
          : 'files'}',
  };
  return _confirm(
    context,
    title: 'Send $what?',
    sent: [
      Text('Will send $what to Sarvam Vision once.'),
      const SizedBox(height: 10),
      Wrap(spacing: 10, runSpacing: 10, children: [for (final file in files) FileTile(file)]),
      const SizedBox(height: 14),
      const Text(
        'Everything in them goes too, such as names, UPI IDs and balances. File names '
        'aren’t sent.',
      ),
    ],
    purpose: 'It goes ${journey.via} to Sarvam, which reads the payments and sends them back.',
    journey: journey,
  );
}

/// Shows how long a recording is. Null unless the person taps "Send once". Otherwise it says
/// whether the list may be read aloud too, which is a request of its own.
Future<bool?> confirmSendRecording(
  BuildContext context, {
  required MediaFile recording,
  required int seconds,
  required Journey journey,
  bool forBalance = false,
}) async {
  // A second request with its own data, so it is never on until the person turns it on.
  final readBack = ValueNotifier(false);
  final approved = await _confirm(
    context,
    title: 'Send this recording?',
    sent: [
      Text(
        'Will send a $seconds-second recording (${FileTile.sizeOf(recording)}) to Sarvam Dictate '
        'once.',
      ),
      const SizedBox(height: 10),
      const Text('Everything it picked up goes too, including other people’s voices.'),
      const SizedBox(height: 6),
      if (!forBalance)
        ValueListenableBuilder(
          valueListenable: readBack,
          builder: (context, on, _) => SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Read the list back to me'),
            subtitle: const Text(
              'One more request. It sends only the list, with names and amounts, to Sarvam Bulbul.',
            ),
            value: on,
            onChanged: (on) => readBack.value = on,
          ),
        ),
    ],
    purpose:
        'It goes ${journey.via} to Sarvam, which writes down '
        '${forBalance ? 'the balance you said' : 'what you spent and sends back a list'}. '
        'PaisaPilot doesn’t keep the recording.',
    journey: journey,
  );
  return approved ? readBack.value : null;
}

/// A small picture of a file with its size.
class FileTile extends StatelessWidget {
  const FileTile(this.file, {super.key});
  final MediaFile file;

  static String sizeOf(MediaFile file) {
    final kb = file.bytes.length / 1024;
    return kb < 1024 ? '${kb < 1 ? 1 : kb.round()} KB' : '${(kb / 1024).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 84,
    child: Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 84,
            height: 112,
            child: ColoredBox(
              color: Colors.white,
              child: file.kind == MediaKind.pdf
                  ? const Icon(Icons.picture_as_pdf_outlined, size: 36, semanticLabel: 'PDF')
                  : Image.memory(
                      file.bytes,
                      cacheWidth: 252,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      semanticLabel: 'Screenshot',
                      errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
                    ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(sizeOf(file), style: const TextStyle(color: Quiet.muted)),
      ],
    ),
  );
}

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required List<Widget> sent,
  required String purpose,
  required Journey journey,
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
              // The rest of the sheet is in English only.
              EnglishNote.over(context),
              DemoNote(Strings.english, (w) => w.sending, aboutSarvam: true),
              ...sent,
              const SizedBox(height: 14),
              Text(purpose),
              const SizedBox(height: 8),
              if (journey.instructions case final text?)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Fixed instructions sent with it'),
                  subtitle: const Text('The same for everyone. Nothing about you.'),
                  children: [_Sent(child: Text(text))],
                ),
              Text(
                '${journey.note} ${journey.kept} It can’t be taken back after sending.',
                style: const TextStyle(color: Quiet.muted),
              ),
              const PrivacyLink(Strings.english),
              const SizedBox(height: 10),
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
