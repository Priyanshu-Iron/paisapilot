import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../assistant/capture_client.dart';
import '../assistant/connection.dart' show AiProblem;
import '../capture/recap_reader.dart';
import '../capture/recorder.dart';
import '../domain/ai_route.dart';
import '../domain/candidate.dart';
import '../domain/media.dart';
import '../domain/setup.dart';
import 'found_payments.dart';
import 'send_sheet.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

enum _Stage { ready, recording, recorded, sending, typing, found }

/// From a few spoken words to entries: record, approve, look over the list, confirm. Typing does
/// the same without Sarvam.
class RecapScreen extends StatefulWidget {
  const RecapScreen({required this.controller, required this.tools, super.key}) : balance = false;

  /// Listens for one amount, the bank balance, and closes with it in paise. Saves nothing.
  const RecapScreen.balance({required this.controller, required this.tools, super.key})
    : balance = true;
  final LedgerController controller;
  final RecapTools tools;
  final bool balance;

  @override
  State<RecapScreen> createState() => _RecapScreenState();
}

class _RecapScreenState extends State<RecapScreen> {
  /// The encoder can add a little at the end, and Dictate refuses more than 30 seconds.
  static const _longest = Duration(milliseconds: 29500);
  static const _tick = Duration(milliseconds: 500);

  LedgerController get _controller => widget.controller;
  bool get _on => _controller.assistantConsent != null && !_controller.trialOver;

  late var _stage = _on ? _Stage.ready : _Stage.typing;
  late final AppLifecycleListener _lifecycle;
  var _waking = false;

  var _starting = false;
  Timer? _ticker;
  var _length = Duration.zero;
  MediaFile? _clip;

  final _words = TextEditingController();

  /// Above the words: where they came from, or what is missing.
  String? _note;
  var _fromSarvam = false;
  AiProblem? _problem;

  Recap _recap = (candidates: const [], unclear: const [], failed: false);
  var _hindi = false;

  /// The read-back that arrived, and the words in it.
  ({String text, Uint8List mp3})? _said;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () {
        if (_stage == _Stage.recording) unawaited(_stop(thenSend: false));
      },
    );
    if (_controller.activeRoute == AiRoute.gateway) unawaited(_wake());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _ticker?.cancel();
    if (_stage == _Stage.recording) unawaited(widget.tools.recorder.cancel());
    widget.tools.player.stop();
    _words.dispose();
    super.dispose();
  }

  Future<void> _wake() async {
    _waking = true;
    await _controller.assistant!.wake();
    if (mounted) setState(() => _waking = false);
  }

  Future<void> _start() async {
    if (_starting) return;
    _starting = true;
    bool? allowed;
    try {
      allowed = await widget.tools.recorder.start();
    } on Object {
      // Such as another app using the microphone.
    }
    _starting = false;
    if (!mounted) {
      if (allowed ?? false) unawaited(widget.tools.recorder.cancel());
      return;
    }
    setState(() {
      _problem = null;
      _clip = null;
      switch (allowed) {
        case true:
          _note = null;
          _length = Duration.zero;
          _stage = _Stage.recording;
          _ticker = Timer.periodic(_tick, (_) {
            setState(() => _length += _tick);
            if (_length >= _longest) unawaited(_stop());
          });
        case false:
          _note =
              'PaisaPilot can’t use the microphone. You can allow it in the phone’s settings, or '
              'type here instead.';
          _stage = widget.balance ? _Stage.ready : _Stage.typing;
        case null:
          _note = 'The microphone couldn’t be started. Try again, or type it.';
      }
    });
  }

  Future<void> _stop({bool thenSend = true}) async {
    _ticker?.cancel();
    // Nothing else can stop or discard it now.
    setState(() => _stage = _Stage.sending);
    MediaFile? clip;
    try {
      clip = await widget.tools.recorder.stop();
    } on Object {
      // Treated as nothing recorded.
    }
    if (!mounted) return;
    setState(() {
      _clip = clip;
      _stage = clip == null ? _Stage.ready : _Stage.recorded;
      if (clip == null) _note = 'Nothing was recorded. Try again, or type it.';
    });
    if (clip != null && thenSend) await _send();
  }

  Future<void> _discard() async {
    _ticker?.cancel();
    setState(() => _stage = _Stage.ready);
    await widget.tools.recorder.cancel();
  }

  int get _seconds => (_length.inMilliseconds / 1000).round().clamp(1, 30);

  Future<void> _send() async {
    final clip = _clip!;
    final preview = _controller.previewRecap(clip);
    if (preview == null) {
      setState(() => _problem = AiProblem.notConnected);
      return;
    }
    final readBack = await confirmSendRecording(
      context,
      recording: clip,
      seconds: _seconds,
      forBalance: widget.balance,
      journey: Journey.now(_controller, '/v1/dictate', ''),
    );
    if (readBack == null || !mounted) return;
    setState(() {
      _stage = _Stage.sending;
      _problem = null;
    });
    CaptureOutcome<HeardRecap> outcome;
    try {
      outcome = await _controller.sendRecap(preview, readBack: readBack);
    } on StateError {
      outcome = const CaptureStale();
    }
    if (!mounted) return;
    if (widget.balance && outcome is CaptureAnswer<HeardRecap>) {
      final heard = outcome.value.text;
      if (amountIn(heard) case final paise?) {
        Navigator.of(context).pop(paise);
        return;
      }
      setState(() {
        _stage = _Stage.ready;
        _note = heard.trim().isEmpty
            ? 'Sarvam didn’t hear anything. Say it again, or type it.'
            : 'Sarvam heard “${heard.trim()}”, without one clear amount. Say it again, or type it.';
      });
      return;
    }
    setState(() {
      _stage = _Stage.recorded;
      switch (outcome) {
        case CaptureAnswer(:final value):
          _clip = null;
          _show(value);
        case CaptureFailed(:final problem):
          _problem = problem;
        case CaptureStale():
          _problem = AiProblem.notConnected;
      }
    });
    if (_stage == _Stage.found) await _say(preview);
  }

  void _show(HeardRecap heard) {
    _hindi = heard.hindi;
    _recap = heard.recap;
    if (heard.recap.candidates.isNotEmpty) {
      _stage = _Stage.found;
      return;
    }
    _stage = _Stage.typing;
    _words.text = heard.text;
    _fromSarvam = heard.recap.failed && heard.text.trim().isNotEmpty;
    _note = _fromSarvam
        ? 'Sarvam wrote this down but couldn’t make a list from it. Put a price after each thing.'
        : heard.recap.unclear.isEmpty
        ? 'Sarvam didn’t hear any expenses. Record again, or type them.'
        : _noPrice(heard.recap.unclear);
  }

  Future<void> _say(RecapPreview approved) async {
    final said = readBackOf(_recap.candidates, hindi: _hindi);
    CaptureOutcome<Uint8List>? outcome;
    try {
      outcome = await _controller.sayBack(approved, said);
    } on StateError {
      // The assistant was turned off. The list is on the screen anyway.
    }
    if (!mounted || outcome is! CaptureAnswer<Uint8List>) return;
    final mp3 = outcome.value;
    setState(() => _said = (text: said.text, mp3: mp3));
    await _play();
  }

  Future<void> _play() async {
    try {
      await widget.tools.player.play(_said!.text, _said!.mp3);
    } on Object {
      // The same words are on the screen.
    }
  }

  void _find() {
    final recap = readTyped(_words.text, now: _controller.clock(), batch: _controller.newId());
    setState(() {
      if (recap.candidates.isEmpty) {
        _note = recap.unclear.isEmpty
            ? 'Type each thing and its price, such as “chai 20, auto 60”.'
            : _noPrice(recap.unclear);
        return;
      }
      _recap = recap;
      _hindi = _controller.data.language == AppLanguage.hindi;
      _stage = _Stage.found;
    });
  }

  static String _noPrice(List<String> phrases) =>
      'No price for ${phrases.map((p) => '“$p”').join(', ')}. Only things with one price can be '
      'added.';

  void _type() {
    // The sheet below has a field for the balance.
    if (widget.balance) return Navigator.of(context).pop();
    setState(() {
      _note = null;
      _fromSarvam = false;
      _stage = _Stage.typing;
    });
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: _stage != _Stage.sending,
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          widget.balance
              ? 'Say your balance'
              : _stage == _Stage.found
              ? 'Check your expenses'
              : 'Say what you spent',
        ),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => switch (_stage) {
            _Stage.ready => _ready(context),
            _Stage.recording => _recording(context),
            _Stage.recorded => _recorded(context),
            _Stage.sending => const SarvamWorking('One moment.'),
            _Stage.typing => _typing(context),
            _Stage.found => FoundPayments(
              controller: _controller,
              candidates: _recap.candidates,
              verb: 'Confirm',
              above: _readBack,
            ),
          },
        ),
      ),
    ),
  );

  Widget _title(BuildContext context, String text) =>
      Text(text, style: Theme.of(context).textTheme.headlineMedium);

  Widget _ready(BuildContext context) => ActionPage(
    action: [
      FilledButton.icon(
        onPressed: _start,
        icon: const Icon(Icons.mic),
        label: const Text('Start recording'),
      ),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: _type, child: const Text('Type it instead')),
    ],
    children: [
      _title(context, widget.balance ? 'What does your bank say now?' : 'Anything missed today?'),
      const SizedBox(height: 6),
      Text(
        '${widget.balance ? 'Say only the amount.' : 'Say each thing and its price, such as '
                  '“chai bees, auto saath”. Up to 30 seconds.'} '
        'Nothing is sent until you approve it.',
      ),
      if (_note case final note?) _Note(note),
    ],
  );

  Widget _recording(BuildContext context) => ActionPage(
    action: [
      FilledButton.icon(onPressed: _stop, icon: const Icon(Icons.stop), label: const Text('Stop')),
      const SizedBox(height: 8),
      TextButton(onPressed: _discard, child: const Text('Discard')),
    ],
    children: [
      _title(context, 'Listening'),
      const SizedBox(height: 16),
      Text(
        '0:${'${_length.inSeconds}'.padLeft(2, '0')}',
        style: amountStyle.copyWith(fontSize: 46),
      ),
      const SizedBox(height: 10),
      LinearProgressIndicator(value: _length.inMilliseconds / _longest.inMilliseconds),
      const SizedBox(height: 10),
      const Text('It stops by itself at 30 seconds.'),
    ],
  );

  Widget _recorded(BuildContext context) => ActionPage(
    action: [
      FilledButton(onPressed: _on ? _send : null, child: const Text('Check and send')),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: _start, child: const Text('Record again')),
      TextButton(onPressed: _type, child: const Text('Type it instead')),
    ],
    children: [
      _title(context, 'Recorded $_seconds ${_seconds == 1 ? 'second' : 'seconds'}'),
      const SizedBox(height: 6),
      const Text('It’s only on this device, and goes away when you leave this page.'),
      if (_problem case final problem?)
        SaveFailed(Strings.of(_controller.data.language).assistantProblem(problem)),
      if (_waking)
        Semantics(
          liveRegion: true,
          child: const _Note('Waking up the server. This can take up to a minute.'),
        ),
    ],
  );

  Widget _typing(BuildContext context) => ActionPage(
    action: [
      FilledButton(onPressed: _find, child: const Text('Find expenses')),
      if (_on) ...[
        const SizedBox(height: 8),
        OutlinedButton(onPressed: _start, child: const Text('Record instead')),
      ],
    ],
    children: [
      _title(context, _fromSarvam ? 'Check the words' : 'Type what you spent'),
      if (!_on && _note == null)
        const _Note(
          'Sarvam is off, so nothing is recorded or sent. This phone finds the amounts itself.',
        ),
      if (_note case final note?) Semantics(liveRegion: true, child: _Note(note)),
      const SizedBox(height: 14),
      TextField(
        controller: _words,
        minLines: 3,
        maxLines: 8,
        maxLength: 500,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          labelText: 'What you spent',
          hintText: 'chai 20, auto 60',
          counterText: '',
        ),
      ),
    ],
  );

  /// What was understood, in words, with a button if it can be heard.
  List<Widget> _readBack(List<Candidate> now) {
    final text = readBackOf(now, hindi: _hindi).text;
    final player = widget.tools.player;
    return [
      Panel(
        color: Quiet.sage,
        child: Row(
          children: [
            Expanded(child: Semantics(liveRegion: true, child: Text(text))),
            if (_said?.text == text)
              ValueListenableBuilder(
                valueListenable: player.playing,
                builder: (context, playing, _) => IconButton(
                  tooltip: playing == text ? 'Stop' : 'Play',
                  onPressed: playing == text ? player.stop : _play,
                  icon: Icon(playing == text ? Icons.stop : Icons.volume_up_outlined),
                ),
              ),
          ],
        ),
      ),
      if (_recap.unclear.isNotEmpty) _Note(_noPrice(_recap.unclear)),
    ];
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(top: 12, bottom: 8), child: Text(text));
}
