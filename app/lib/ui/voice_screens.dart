import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../assistant/voice_client.dart';
import '../demo/voice_demo.dart';
import '../domain/money.dart';
import '../domain/voice.dart';
import 'add_expense_sheet.dart';
import 'send_sheet.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// Loaded by the browser demo. Noto Sans has no Devanagari.
const hindiFont = 'Noto Sans Devanagari';

/// Turns a bundled recording into an expense the person can edit before saving.
///
/// Saaras is asked only after the exact message is approved. The written version always works.
class SpokenExpenseScreen extends StatefulWidget {
  const SpokenExpenseScreen({required this.voice, super.key});
  final VoiceDemo voice;

  @override
  State<SpokenExpenseScreen> createState() => _SpokenExpenseScreenState();
}

class _SpokenExpenseScreenState extends State<SpokenExpenseScreen>
    with _AsksOnce<SpokenExpenseScreen, VoiceSample, String> {
  @override
  VoiceDemo get voice => widget.voice;

  /// Showing the typed version rather than something Saaras heard.
  var _written = false;

  @override
  void forget() => _written = false;

  Future<void> _ask(VoiceSample sample) => ask(
    sample,
    title: 'Send this sample?',
    passedOn: 'The gateway then sends Sarvam its own copy of this recording, which says:',
    purpose:
        'Saaras v4 writes down what it hears, in English. The recording is a computer voice '
        'reading a made-up sentence. Your voice, ledger and shops stay on this device.',
    send: voice.transcribe,
  );

  @override
  Widget build(BuildContext context) => _VoicePage(
    voice: voice,
    title: 'Try a spoken expense',
    children: () {
      final sample = clip;
      final outcome = this.outcome;
      return [
        const Text(
          'Pick a made-up recording. A computer voice reads each one. This page can’t use your '
          'microphone or open your files.',
        ),
        const SizedBox(height: 16),
        _Choices(
          title: 'Which recording?',
          options: voice.catalog.samples,
          selected: sample,
          onPick: pick,
        ),
        if (sample != null) ...[
          _Script(
            sample,
            meaning: sample.isHindi ? 'In English: ${sample.written}' : null,
            player: _PlayButton(
              voice: voice,
              clip: sample,
              label: 'Play the recording',
              load: () => voice.recording(sample),
            ),
          ),
          if (_written)
            _found(
              sample.written,
              heading: 'Written version',
              note: 'Typed in advance. Not from Sarvam.',
            )
          else if (outcome is VoiceAnswer<String>)
            _found(
              outcome.value,
              heading: 'Saaras heard',
              note: 'Written down by Sarvam’s Saaras v4 just now.',
            )
          else if (outcome != null)
            _Problem(outcome, 'You can still use the written version.'),
          _AskButton(
            voice: voice,
            waiting: waiting,
            label: 'Ask Saaras to write it down',
            again: outcome is VoiceAnswer<String>,
            waitingLabel: 'Saaras is listening to the sample',
            onPressed: () => _ask(sample),
          ),
          if (!_written)
            TextButton(
              onPressed: () {
                pick(sample);
                setState(() => _written = true);
              },
              child: const Text('Use the written version'),
            ),
        ],
      ];
    },
  );

  Widget _found(String text, {required String heading, required String note}) {
    final draft = voice.catalog.draftFrom(text, voice.controller.hints);
    return Semantics(
      liveRegion: true,
      child: Panel(
        color: Quiet.mint,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(heading, style: Theme.of(context).textTheme.titleMedium),
            Text(note, style: const TextStyle(color: Quiet.muted)),
            const SizedBox(height: 10),
            Text('“$text”', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            if (draft == null)
              const Text(
                'There’s no clear expense here, so nothing was filled in. You can add one yourself '
                'on Today.',
              )
            else ...[
              Text(
                'Looks like ${formatPaise(draft.amountPaise)} at ${draft.merchant}'
                '${draft.category == null ? '' : ', ${draft.category!.label}'}. This device '
                'worked that out from the words.',
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => showAddExpense(context, voice.controller, draft: draft),
                child: const Text('Check and edit'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Reads a prepared explanation of a savings estimate, with a made-up example.
///
/// Bulbul is asked only after the exact message is approved. A saved recording always works.
class EstimateAloudScreen extends StatefulWidget {
  const EstimateAloudScreen({required this.voice, super.key});
  final VoiceDemo voice;

  @override
  State<EstimateAloudScreen> createState() => _EstimateAloudScreenState();
}

class _EstimateAloudScreenState extends State<EstimateAloudScreen>
    with _AsksOnce<EstimateAloudScreen, VoicePassage, Uint8List> {
  @override
  VoiceDemo get voice => widget.voice;

  Future<void> _ask(VoicePassage passage) => ask(
    passage,
    title: 'Send this passage?',
    passedOn: 'The gateway then sends Sarvam its own copy of this text:',
    purpose:
        'Bulbul v4 Flash reads it in one of Sarvam’s stock voices. The example is made up. Your '
        'ledger, amounts, shops and goal stay on this device.',
    send: voice.speak,
  );

  @override
  Widget build(BuildContext context) => _VoicePage(
    voice: voice,
    title: 'How an estimate works',
    children: () {
      final passage = clip;
      final outcome = this.outcome;
      return [
        const Text('This is a made-up example. It never uses the numbers in your ledger.'),
        const SizedBox(height: 16),
        _Choices(
          title: 'Which language?',
          options: voice.catalog.passages,
          selected: passage,
          onPick: pick,
        ),
        if (passage != null) ...[
          _Script(
            passage,
            note: 'The saved recording was made earlier with Bulbul. It isn’t a live answer.',
            player: _PlayButton(
              voice: voice,
              clip: passage,
              label: 'Play the saved recording',
              load: () => voice.recording(passage),
            ),
          ),
          if (outcome is VoiceAnswer<Uint8List>)
            Semantics(
              liveRegion: true,
              child: Panel(
                color: Quiet.mint,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('New reading from Bulbul', style: Theme.of(context).textTheme.titleMedium),
                    const Text(
                      'Made by Sarvam’s Bulbul v4 Flash just now. It isn’t saved.',
                      style: TextStyle(color: Quiet.muted),
                    ),
                    const SizedBox(height: 10),
                    _PlayButton(
                      voice: voice,
                      clip: outcome,
                      label: 'Play the new reading',
                      load: () async => outcome.value,
                    ),
                  ],
                ),
              ),
            )
          else if (outcome != null)
            _Problem(outcome, 'You can still play the saved recording.'),
          _AskButton(
            voice: voice,
            waiting: waiting,
            label: 'Ask Bulbul to read it',
            again: outcome is VoiceAnswer<Uint8List>,
            waitingLabel: 'Bulbul is reading it',
            onPressed: () => _ask(passage),
          ),
        ],
      ];
    },
  );
}

/// One choice, one approval and one answer at a time.
mixin _AsksOnce<W extends StatefulWidget, C extends VoiceClip, T> on State<W> {
  VoiceDemo get voice;

  C? clip;
  VoiceOutcome<T>? outcome;
  var waiting = false;

  /// Changes with every pick and every request, so a late answer can't land on another choice.
  var _asked = Object();

  /// Clears anything else shown for the last choice.
  void forget() {}

  void pick(C next) {
    voice.player.stop();
    setState(() {
      clip = next;
      outcome = null;
      waiting = false;
      _asked = Object();
      forget();
    });
  }

  Future<void> ask(
    C chosen, {
    required String title,
    required String passedOn,
    required String purpose,
    required Future<VoiceOutcome<T>> Function(VoicePreview<C> approved) send,
  }) async {
    final preview = voice.preview(chosen);
    if (preview == null) return;
    voice.player.stop();
    final approved = await confirmSend(
      context,
      journey: Journey.gateway,
      title: title,
      body: preview.body,
      passedOn: (label: passedOn, content: _Words(chosen)),
      purpose: purpose,
    );
    if (!approved || !mounted) return;
    final asked = Object();
    setState(() {
      _asked = asked;
      waiting = true;
      outcome = null;
      forget();
    });
    final answer = await send(preview);
    if (!mounted || !identical(asked, _asked)) return;
    setState(() {
      waiting = false;
      outcome = answer;
    });
  }

  @override
  void dispose() {
    voice.player.stop();
    super.dispose();
  }
}

class _VoicePage extends StatelessWidget {
  const _VoicePage({required this.voice, required this.title, required this.children});
  final VoiceDemo voice;
  final String title;
  final List<Widget> Function() children;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: ListenableBuilder(
      listenable: voice.controller,
      builder: (context, _) => ScreenBody(children: children()),
    ),
  );
}

class _Choices<C extends VoiceClip> extends StatelessWidget {
  const _Choices({
    required this.title,
    required this.options,
    required this.selected,
    required this.onPick,
  });
  final String title;
  final List<C> options;
  final C? selected;
  final ValueChanged<C> onPick;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final option in options)
              ChoiceChip(
                label: Text(option.label, style: const TextStyle(fontFamilyFallback: [hindiFont])),
                selected: identical(option, selected),
                onSelected: (_) => onPick(option),
              ),
          ],
        ),
      ],
    ),
  );
}

/// What a clip says, marked as Hindi for screen readers when it is.
class _Words extends StatelessWidget {
  const _Words(this.clip);
  final VoiceClip clip;

  @override
  Widget build(BuildContext context) => Speech(
    clip.isHindi ? Strings.hindi : Strings.english,
    child: Text(
      clip.words,
      style: TextStyle(fontSize: 16, height: 1.5, fontFamily: clip.isHindi ? hindiFont : null),
    ),
  );
}

class _Script extends StatelessWidget {
  const _Script(this.clip, {required this.player, this.meaning, this.note});
  final VoiceClip clip;
  final Widget player;
  final String? meaning;
  final String? note;

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('What it says', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        _Words(clip),
        if (meaning case final meaning?) ...[const SizedBox(height: 6), Text(meaning)],
        const SizedBox(height: 10),
        player,
        if (note case final note?) Text(note, style: const TextStyle(color: Quiet.muted)),
      ],
    ),
  );
}

/// Starts only when pressed, and turns into Stop while its clip is playing.
class _PlayButton extends StatelessWidget {
  const _PlayButton({
    required this.voice,
    required this.clip,
    required this.label,
    required this.load,
  });
  final VoiceDemo voice;
  final Object clip;
  final String label;
  final Future<Uint8List> Function() load;

  Future<void> _play(BuildContext context) async {
    try {
      final mp3 = await load();
      if (context.mounted) await voice.player.play(clip, mp3);
    } on Object {
      if (context.mounted) {
        showMessage(context, 'This browser couldn’t play it. The words are on this page.');
      }
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: voice.player.playing,
    builder: (context, playing, _) {
      final on = identical(playing, clip);
      return TextButton.icon(
        onPressed: on ? voice.player.stop : () => _play(context),
        icon: Icon(on ? Icons.stop : Icons.play_arrow),
        label: Text(on ? 'Stop' : label),
      );
    },
  );
}

class _Problem extends StatelessWidget {
  const _Problem(this.outcome, this.instead);
  final VoiceOutcome<Object> outcome;
  final String instead;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Panel(
      color: Quiet.sage,
      child: Text(switch (outcome) {
        VoiceFailed(:final problem) => '${problem.text} $instead',
        _ => 'The assistant’s settings changed, so nothing was used. $instead',
      }),
    ),
  );
}

class _AskButton extends StatelessWidget {
  const _AskButton({
    required this.voice,
    required this.waiting,
    required this.label,
    required this.again,
    required this.waitingLabel,
    required this.onPressed,
  });
  final VoiceDemo voice;
  final bool waiting;
  final String label;
  final bool again;
  final String waitingLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => voice.canAsk
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OutlinedButton.icon(
              onPressed: waiting ? null : onPressed,
              icon: waiting
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.assistant_outlined),
              label: Text(
                waiting
                    ? waitingLabel
                    : again
                    ? 'Ask again'
                    : label,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'You’ll see the exact message before anything is sent.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Quiet.muted),
            ),
          ],
        )
      : Text(
          !voice.inBuild
              ? 'Sarvam isn’t connected in this version.'
              : voice.isConnected
              ? 'Turn on the Sarvam assistant in Settings to ask Sarvam too.'
              : 'Connect the Sarvam assistant in Settings to ask Sarvam too.',
          style: const TextStyle(color: Quiet.muted),
        );
}
