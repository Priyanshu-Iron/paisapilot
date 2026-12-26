import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../assistant/gateway.dart';
import '../capture/extract_reader.dart';
import '../capture/recap_reader.dart';
import '../capture/recorder.dart';
import '../capture/shared_intake.dart';
import '../capture/waiting_files.dart';
import '../data/ledger_store.dart';
import '../domain/calendar.dart';
import '../domain/candidate.dart';
import '../domain/media.dart';
import '../domain/purpose_hints.dart';
import '../domain/setup.dart';
import '../domain/strategy.dart';
import '../ui/assistant_settings.dart';
import '../ui/capture_screen.dart';
import '../ui/coverage_card.dart';
import '../ui/entry_screen.dart';
import '../ui/found_payments.dart';
import '../ui/recap_screen.dart';
import '../ui/review_screen.dart';
import '../ui/strings.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'clip_player.dart';
import 'live_sample.dart';
import 'samples.dart';

/// What the page needs to reach Sarvam: a gateway, a microphone and a way to choose images.
///
/// The recap's player isn't the one for the samples, because it is stopped while its screen
/// closes, and the page underneath can't be told at that moment.
typedef LiveTools = ({
  AssistantConnection assistant,
  RecapTools recap,
  Future<List<RawFile>> Function() choose,
});

/// One visit to the "Missed payments" web page, with its own made-up ledger. Nothing is stored.
class MissedPayments {
  MissedPayments({
    required this.samples,
    required PurposeHints hints,
    required StrategyCatalog strategies,
    required DateTime Function() now,
    required this.player,
    this.live,
  }) {
    DateTime clock() => eveningOf(now());
    var ids = 0;
    String newId() => 'web-${++ids}';
    waiting = WaitingFiles(null, clock: clock, newId: newId);
    intake = SharedIntake(waiting, clock: clock, picker: live?.choose);
    controller = LedgerController(
      store: MemoryLedgerStore(
        LedgerData(entries: samples.ledger(clock()), setup: SetupStage.done),
      ),
      hints: hints,
      strategies: strategies,
      clock: clock,
      newId: newId,
      assistant: live?.assistant,
      waiting: waiting,
    );
    loaded = controller.load();
  }

  final Samples samples;

  /// Plays the sample recordings.
  final ClipPlayer player;

  /// Null where there are only saved examples.
  final LiveTools? live;
  late final WaitingFiles waiting;
  late final SharedIntake intake;
  late final LedgerController controller;
  late final Future<void> loaded;

  Future<void> Function(List<RawFile> files)? _onDrop;

  /// For images dropped anywhere on the page.
  Future<void> drop(List<RawFile> files) async => _onDrop?.call(files);

  void dispose() {
    player.stop();
    intake.dispose();
    waiting.dispose();
    controller.dispose();
  }
}

/// The page on its own, as judges open it.
class MissedApp extends StatelessWidget {
  const MissedApp(this.visit, {super.key});
  final MissedPayments visit;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'PaisaPilot live',
    debugShowCheckedModeBanner: false,
    theme: quietTheme(),
    home: MissedPage(visit),
  );
}

enum _Server { waking, awake, silent }

/// Samples to try on one side, and the ledger they end up in on the other.
class MissedPage extends StatefulWidget {
  const MissedPage(this.visit, {super.key});
  final MissedPayments visit;

  @override
  State<MissedPage> createState() => _MissedPageState();
}

class _MissedPageState extends State<MissedPage> {
  MissedPayments get _visit => widget.visit;
  LedgerController get _controller => _visit.controller;
  RecapTools? get _recap => _visit.live?.recap;

  /// Whether there is no page to go back to.
  late final _alone = !Navigator.of(context).canPop();

  var _server = _Server.waking;
  var _checking = false;

  bool get _on => _controller.assistantConsent != null;

  /// Whether the samples, and only those, can be tried live by anyone.
  bool get _samplesOpen => _visit.live?.assistant.samplesOpen ?? false;

  @override
  void initState() {
    super.initState();
    _visit._onDrop = _drop;
    if (_visit.live != null) unawaited(_wake());
  }

  @override
  void dispose() {
    _visit._onDrop = null;
    super.dispose();
  }

  Future<void> _wake() async {
    setState(() => _server = _Server.waking);
    final awake = await _visit.live!.assistant.wake();
    if (mounted) setState(() => _server = awake ? _Server.awake : _Server.silent);
  }

  /// A code on this page is only there to be used, so it doesn't need switching on as well.
  Future<void> _connect() async {
    await connectWithCode(context, _controller);
    if (_controller.hasAssistant) await _controller.setAiEnabled(true);
  }

  Future<void> _check() async {
    setState(() => _checking = true);
    await _visit.live!.assistant.check();
    if (mounted) setState(() => _checking = false);
  }

  Future<void> _open(Widget page) {
    _visit.player.stop();
    return openClear(context, page);
  }

  /// Starts over with [files], whatever was left from before.
  Future<void> _read(List<RawFile> files, {SampleImage? sample}) async {
    if (files.isEmpty) return;
    await _visit.waiting.clear();
    await _visit.intake.add(files);
    if (!mounted) return;
    await _open(
      CaptureScreen(
        controller: _controller,
        intake: _visit.intake,
        savedExample: sample == null
            ? null
            : () => Navigator.of(context)
                  .pushReplacement(MaterialPageRoute<void>(builder: (_) => _savedImage(sample))),
      ),
    );
  }

  /// The same for a visitor without a code, who only names the [sample].
  Future<void> _trySample(Sample sample) async {
    if (!await confirmSample(context, sample) || !mounted) return;
    final live = _visit.live!;
    await _open(
      LiveSample(
        controller: _controller,
        gateway: live.assistant,
        player: live.recap.player,
        sample: sample,
        onSaved: () => Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => switch (sample) {
              SampleImage() => _savedImage(sample),
              SampleRecording() => _savedRecording(sample),
            },
          ),
        ),
      ),
    );
  }

  Future<void> _choose() async => _read(await _visit.live!.choose());

  Future<void> _drop(List<RawFile> files) async {
    if (!_on) {
      if (_visit.live != null) showMessage(context, 'Connect first, then drop it again.');
      return;
    }
    if (ModalRoute.of(context)!.isCurrent) {
      unawaited(_read(files));
    } else {
      // A page that is already open for images shows them. Any other page leaves them alone.
      await _visit.intake.add(files);
    }
  }

  Widget _savedImage(SampleImage sample) => SavedExample(
    controller: _controller,
    candidates: Reading(
      sample.saved,
      takenAt: [for (final _ in sample.files) _controller.clock()],
      batch: _controller.newId(),
    ).candidates,
    files: sample.files,
  );

  Widget _savedRecording(SampleRecording sample) => SavedExample(
    controller: _controller,
    candidates: readRecap(
      sample.saved.output,
      now: _controller.clock(),
      batch: _controller.newId(),
    ).candidates,
    heard: sample.saved,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: _alone ? null : AppBar(title: const Text('Missed payments')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => LayoutBuilder(
          builder: (context, box) {
            if (box.maxWidth < 900) {
              return ScreenBody(
                children: [..._inputs(context), const SizedBox(height: 24), ..._ledger(context)],
              );
            }
            Widget side(List<Widget> children) => Expanded(
              child: ListView(
                primary: false,
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                children: children,
              ),
            );
            return Center(
              child: SizedBox(
                width: box.maxWidth.clamp(0, 1160),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [side(_inputs(context)), side(_ledger(context))],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );

  Widget _heading(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 8),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium!.copyWith(fontSize: 21)),
    ),
  );

  List<Widget> _inputs(BuildContext context) => [
    if (_alone) ...[
      Text('Missed payments', style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 6),
    ],
    const Text(
      'Some payments never raise an alert. Find them on a screenshot or in a few spoken words, '
      'and add only what the ledger doesn’t have.',
    ),
    const SizedBox(height: 14),
    if (_visit.live == null)
      const Panel(
        color: Quiet.amber,
        child: Text(
          'These are saved examples. Nothing on this page is sent to Sarvam.',
          style: TextStyle(color: Quiet.amberInk),
        ),
      )
    else
      _status(context),
    _heading(context, 'Screenshots'),
    for (final sample in _visit.samples.images)
      SampleCard(
        title: sample.title,
        detail: sample.detail,
        leading: _Thumbnails(sample.files),
        offersLive: _visit.live != null,
        onLive: _on
            ? () => _read([
                for (final file in sample.files)
                  (
                    bytes: file.bytes,
                    // Named by its day, as a phone would.
                    name: '${IstDay.of(_controller.clock())}.png',
                    modifiedAt: null,
                    tooBig: false,
                  ),
              ], sample: sample)
            : _samplesOpen
            ? () => _trySample(sample)
            : null,
        onSaved: () => _open(_savedImage(sample)),
      ),
    if (_visit.live != null) ...[
      OutlinedButton.icon(
        onPressed: _on ? _choose : null,
        icon: const Icon(Icons.add_photo_alternate_outlined),
        label: const Text('Choose images'),
      ),
      const SizedBox(height: 6),
      const Text(
        'Or drop them anywhere on this page. Please use made-up ones.',
        style: TextStyle(color: Quiet.muted),
      ),
    ],
    _heading(context, 'Spoken words'),
    if (_recap case final recap?) ...[
      FilledButton.icon(
        onPressed: _on ? () => _open(RecapScreen(controller: _controller, tools: recap)) : null,
        icon: const Icon(Icons.mic),
        label: const Text('Say what you spent'),
      ),
      const SizedBox(height: 10),
    ],
    for (final sample in _visit.samples.recordings)
      SampleCard(
        title: sample.title,
        detail: 'A computer voice, ${sample.seconds} seconds',
        leading: _PlayButton(player: _visit.player, sample: sample),
        offersLive: _samplesOpen,
        liveLabel: 'Write it down live',
        onLive: () => _trySample(sample),
        onSaved: () => _open(_savedRecording(sample)),
      ),
  ];

  Widget _status(BuildContext context) {
    final s = Strings.of(_controller.data.language);
    final assistant = _visit.live!.assistant;
    return Panel(
      color: Quiet.sage,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(switch (_server) {
              _Server.waking => 'Waking up the server (up to a minute)',
              _Server.awake => 'The server is awake.',
              _Server.silent => 'The server didn’t answer. The saved examples work without it.',
            }, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          if (_server == _Server.waking) ...[
            const SizedBox(height: 10),
            const LinearProgressIndicator(),
          ],
          if (_server == _Server.silent)
            TextButton(onPressed: _wake, child: const Text('Try again')),
          const SizedBox(height: 10),
          if (_controller.hasAssistant) ...[
            Semantics(
              liveRegion: true,
              child: Text(switch (assistant.problem) {
                _ when _checking => s.checkingGateway,
                final problem? => s.assistantTrouble(problem),
                null => 'Connected.',
              }),
            ),
            Wrap(
              children: [
                if (assistant.problem != null)
                  TextButton(onPressed: _checking ? null : _check, child: Text(s.checkConnection)),
                TextButton(onPressed: _controller.disconnectAssistant, child: Text(s.disconnect)),
              ],
            ),
          ] else ...[
            Text(
              _samplesOpen
                  ? 'The samples work live without a code, while today’s budget for them lasts. '
                        'A code is for your own made-up images, your voice, and asking Sarvam to '
                        'compare unclear payments. Nothing is sent until you approve it.'
                  : 'Connect to have Sarvam read them live. Nothing is sent until you approve it.',
            ),
            const SizedBox(height: 10),
            if (_samplesOpen)
              OutlinedButton(onPressed: _connect, child: const Text('I have a code'))
            else
              FilledButton(onPressed: _connect, child: const Text('I have a code')),
          ],
        ],
      ),
    );
  }

  List<Widget> _ledger(BuildContext context) {
    final s = Strings.of(_controller.data.language);
    final ledger = _controller.ledger;
    final review = ledger.needsReview;
    return [
      _heading(context, 'Made-up ledger'),
      const Text(
        'It’s gone when you close this page. The clock here is set to 9 pm, so that everything '
        'the samples call “Today” has happened.',
      ),
      const SizedBox(height: 12),
      if (review.isNotEmpty)
        LinkPanel(
          icon: Icons.error_outline,
          title: 'Check ${review.length} ${review.length == 1 ? 'entry' : 'entries'}',
          detail: 'Not counted until someone has looked.',
          color: Quiet.amber,
          ink: Quiet.amberInk,
          onTap: () => _open(ReviewScreen(controller: _controller)),
        ),
      for (final r in ledger.all.where((r) => r.review == null).toList().reversed)
        EntryRow(
          strings: s,
          item: r,
          showDate: true,
          onTap: () => openEntry(context, _controller, r.entry.id),
        ),
      const SizedBox(height: 10),
      CoverageCard(controller: _controller, recap: _recap),
    ];
  }
}

/// One thing to try, live or from a saved answer.
class SampleCard extends StatelessWidget {
  const SampleCard({
    required this.title,
    required this.detail,
    required this.leading,
    required this.onSaved,
    this.offersLive = false,
    this.liveLabel = 'Read it live',
    this.onLive,
    super.key,
  });

  final String title;
  final String detail;
  final Widget leading;
  final VoidCallback onSaved;

  /// Whether Sarvam could be asked about it here. [onLive] is null until it can be.
  final bool offersLive;
  final String liveLabel;
  final VoidCallback? onLive;

  @override
  Widget build(BuildContext context) => Panel(
    child: Row(
      children: [
        leading,
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              Text(detail, style: const TextStyle(color: Quiet.muted)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (offersLive) FilledButton(onPressed: onLive, child: Text(liveLabel)),
                  TextButton(onPressed: onSaved, child: const Text('Saved example')),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Thumbnails extends StatelessWidget {
  const _Thumbnails(this.files);
  final List<MediaFile> files;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 84,
    height: 128,
    child: Stack(
      children: [
        for (final (i, file) in files.indexed)
          Positioned(
            left: i * 14,
            top: i * 14,
            child: DecoratedBox(
              decoration: BoxDecoration(border: Border.all(color: Quiet.border)),
              child: Image.memory(
                file.bytes,
                width: 64,
                height: 112,
                cacheWidth: 192,
                fit: BoxFit.cover,
                semanticLabel: 'Sample image, not real',
              ),
            ),
          ),
      ],
    ),
  );
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.player, required this.sample});
  final ClipPlayer player;
  final SampleRecording sample;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: player.playing,
    builder: (context, playing, _) {
      final on = identical(playing, sample);
      return IconButton.filledTonal(
        tooltip: on ? 'Stop' : 'Play',
        onPressed: on
            ? player.stop
            : () async {
                try {
                  await player.play(sample, sample.mp3);
                } on Object {
                  if (context.mounted) showMessage(context, 'This browser couldn’t play it.');
                }
              },
        icon: Icon(on ? Icons.stop : Icons.play_arrow),
      );
    },
  );
}

/// The list a live answer would lead to, from one that was prepared by hand.
class SavedExample extends StatelessWidget {
  const SavedExample({
    required this.controller,
    required this.candidates,
    this.files = const [],
    this.heard,
    super.key,
  });

  final LedgerController controller;
  final List<Candidate> candidates;
  final List<MediaFile> files;

  /// Set if it was spoken.
  final ({String text, String? output, String? degraded, String? language})? heard;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(heard == null ? 'Found payments' : 'Check your expenses')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => FoundPayments(
          controller: controller,
          candidates: candidates,
          files: files,
          verb: heard == null ? 'Add' : 'Confirm',
          above: (_) => [
            const Panel(
              color: Quiet.amber,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Saved example, not live',
                    style: TextStyle(color: Quiet.amberInk, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    'This answer was prepared in advance. Sarvam didn’t read it just now.',
                    style: TextStyle(color: Quiet.amberInk),
                  ),
                ],
              ),
            ),
            if (heard case final heard?) Panel(color: Quiet.sage, child: Text('“${heard.text}”')),
          ],
        ),
      ),
    ),
  );
}
