import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../assistant/capture_client.dart';
import '../assistant/gateway.dart';
import '../capture/extract_reader.dart';
import '../capture/recap_reader.dart';
import '../domain/candidate.dart';
import '../domain/media.dart';
import '../ui/found_payments.dart';
import '../ui/send_sheet.dart';
import '../ui/strings.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'clip_player.dart';
import 'samples.dart';

String _body(Sample sample) => jsonEncode({'sample': sample.code});

/// Shows what would be sent, and what the gateway passes on for it. Returns true only for an
/// explicit "Send once".
Future<bool> confirmSample(BuildContext context, Sample sample) => confirmSend(
  context,
  title: switch (sample) {
    SampleImage() => 'Have Sarvam read this sample?',
    SampleRecording() => 'Have Sarvam write this down?',
  },
  body: _body(sample),
  passedOn: switch (sample) {
    SampleImage(:final files) => (
      label: 'It names a sample. Our server has its own copy, and passes this on:',
      content: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [for (final file in files) FileTile(file)],
      ),
    ),
    SampleRecording(:final title, :final seconds) => (
      label: 'It names a sample. Our server has its own copy, and passes this on:',
      content: Text('“$title”, $seconds seconds in a computer voice'),
    ),
  },
  purpose: switch (sample) {
    SampleImage() =>
      'It goes ${Journey.openSample.via} to Sarvam Vision, which reads the payments and sends '
          'them back. Sarvam keeps files it reads for 45 days by default.',
    SampleRecording() =>
      'It goes ${Journey.openSample.via} to Sarvam Dictate, which writes down what was said and '
          'makes a list. The list then goes the same way to Sarvam Bulbul, which reads it back.',
  },
  journey: Journey.openSample,
);

/// What Sarvam makes of one sample just now, for a visitor without a code. Open it only after
/// [confirmSample], because it asks at once.
class LiveSample extends StatefulWidget {
  const LiveSample({
    required this.controller,
    required this.gateway,
    required this.player,
    required this.sample,
    required this.onSaved,
    super.key,
  });

  final LedgerController controller;
  final AssistantConnection gateway;

  /// Not the page's own, which can't be told to stop while this closes.
  final ClipPlayer player;
  final Sample sample;

  /// Opens the prepared answer instead.
  final VoidCallback onSaved;

  @override
  State<LiveSample> createState() => _LiveSampleState();
}

class _LiveSampleState extends State<LiveSample> {
  LedgerController get _controller => widget.controller;

  /// Null while waiting, and if there is a [_problem].
  List<Candidate>? _found;
  AiProblem? _problem;

  var _heard = '';
  var _hindi = false;

  /// The read-back that arrived, and the words in it.
  ({String text, Uint8List mp3})? _said;

  @override
  void initState() {
    super.initState();
    unawaited(_ask());
  }

  @override
  void dispose() {
    widget.player.stop();
    super.dispose();
  }

  Future<void> _ask() async {
    final sample = widget.sample;
    final outcome = switch (sample) {
      SampleImage() => await _read(sample),
      SampleRecording() => await _writeDown(sample),
    };
    if (!mounted) return;
    setState(() {
      switch (outcome) {
        case CaptureAnswer(:final value):
          _found = value;
        case CaptureFailed(:final problem):
          _problem = problem;
        case CaptureStale():
          _problem = AiProblem.notConnected;
      }
    });
    if (sample is SampleRecording && (_found?.isNotEmpty ?? false)) await _sayBack(sample);
  }

  Future<CaptureOutcome<List<Candidate>>> _read(SampleImage sample) =>
      widget.gateway.askSample<CaptureOutcome<List<Candidate>>>(
        'extract',
        _body(sample),
        timeout: const Duration(minutes: 4),
        read: (answer) => switch (CaptureClient.readExtracted(sample.kind, answer)) {
          CaptureAnswer(:final value) => CaptureAnswer(
            Reading(
              value,
              takenAt: [for (final _ in sample.files) _controller.clock()],
              batch: _controller.newId(),
            ).candidates,
          ),
          _ => null,
        },
        failed: CaptureFailed.new,
      );

  Future<CaptureOutcome<List<Candidate>>> _writeDown(SampleRecording sample) =>
      widget.gateway.askSample<CaptureOutcome<List<Candidate>>>(
        'dictate',
        _body(sample),
        timeout: const Duration(seconds: 120),
        read: (answer) {
          if (CaptureClient.readDictated(answer) case CaptureAnswer(:final value)) {
            _heard = value.text;
            _hindi = value.language == 'hi-IN';
            return CaptureAnswer(
              readRecap(
                value.degraded == null ? value.output : null,
                now: _controller.clock(),
                batch: _controller.newId(),
              ).candidates,
            );
          }
          return null;
        },
        failed: CaptureFailed.new,
      );

  /// The gateway only says a sample's own words. If Sarvam heard others, they stay on the screen.
  Future<void> _sayBack(SampleRecording sample) async {
    final (:text, :language) = readBackOf(_found!, hindi: _hindi);
    final outcome = await widget.gateway.askSample<CaptureOutcome<Uint8List>>(
      'tts',
      jsonEncode({'sample': sample.code, 'text': text, 'language_code': language}),
      timeout: const Duration(seconds: 90),
      read: CaptureClient.readSpeech,
      failed: CaptureFailed.new,
    );
    if (!mounted || outcome is! CaptureAnswer<Uint8List>) return;
    final mp3 = outcome.value;
    setState(() => _said = (text: text, mp3: mp3));
    await _play();
  }

  Future<void> _play() async {
    try {
      await widget.player.play(_said!.text, _said!.mp3);
    } on Object {
      // The same words are on the screen.
    }
  }

  @override
  Widget build(BuildContext context) {
    final found = _found;
    final spoken = widget.sample is SampleRecording;
    return PopScope<Object?>(
      canPop: found != null || _problem != null,
      child: Scaffold(
        appBar: AppBar(title: Text(spoken ? 'Check your expenses' : 'Found payments')),
        body: SafeArea(
          child: found == null && _problem == null
              ? SarvamWorking(
                  spoken
                      ? 'Sarvam is listening to the sample.'
                      : 'Sarvam is reading the sample. This usually takes a few seconds.',
                )
              : found == null || found.isEmpty
              ? _nothing(context)
              : ListenableBuilder(
                  listenable: _controller,
                  builder: (context, _) => FoundPayments(
                    controller: _controller,
                    candidates: found,
                    files: switch (widget.sample) {
                      SampleImage(:final files) => files,
                      SampleRecording() => const <MediaFile>[],
                    },
                    verb: spoken ? 'Confirm' : 'Add',
                    above: spoken ? _aboveSpoken : _aboveRead,
                  ),
                ),
        ),
      ),
    );
  }

  Widget _nothing(BuildContext context) => ActionPage(
    action: [
      FilledButton(onPressed: widget.onSaved, child: const Text('See the saved example instead')),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Back to the samples'),
      ),
    ],
    children: [
      if (_problem case final problem?)
        SaveFailed(Strings.of(_controller.data.language).assistantProblem(problem))
      else ...[
        Text(
          'Sarvam didn’t find a payment this time',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        if (_heard.trim().isNotEmpty) ...[const SizedBox(height: 6), Text('It heard “$_heard”.')],
      ],
    ],
  );

  List<Widget> _aboveRead(List<Candidate> now) => const [
    Panel(color: Quiet.sage, child: Text('Read live by Sarvam Vision just now.')),
  ];

  List<Widget> _aboveSpoken(List<Candidate> now) {
    final text = readBackOf(now, hindi: _hindi).text;
    return [
      Panel(
        color: Quiet.sage,
        child: Text('Written down live by Sarvam Dictate just now: “${_heard.trim()}”'),
      ),
      Panel(
        color: Quiet.sage,
        child: Row(
          children: [
            Expanded(child: Semantics(liveRegion: true, child: Text(text))),
            if (_said?.text == text)
              ValueListenableBuilder(
                valueListenable: widget.player.playing,
                builder: (context, playing, _) => IconButton(
                  tooltip: playing == text ? 'Stop' : 'Play',
                  onPressed: playing == text ? widget.player.stop : _play,
                  icon: Icon(playing == text ? Icons.stop : Icons.volume_up_outlined),
                ),
              ),
          ],
        ),
      ),
    ];
  }
}
