import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../assistant/capture_client.dart';
import '../assistant/connection.dart' show AiProblem;
import '../capture/extract_reader.dart';
import '../capture/shared_intake.dart';
import '../capture/waiting_files.dart';
import '../discovery/upi_discovery.dart';
import '../domain/ai_route.dart';
import '../domain/calendar.dart';
import '../domain/media.dart';
import 'add_expense_sheet.dart';
import 'found_payments.dart';
import 'reading_editor.dart';
import 'send_sheet.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// From screenshots and statements to entries: check, approve, look over what was found, add.
class CaptureScreen extends StatefulWidget {
  const CaptureScreen({
    required this.controller,
    required this.intake,
    this.discovery,
    this.savedExample,
    super.key,
  });
  final LedgerController controller;
  final SharedIntake intake;
  final UpiDiscovery? discovery;

  /// Opens a prepared answer instead. Only the web page for judges has any.
  final VoidCallback? savedExample;

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> {
  LedgerController get _controller => widget.controller;

  /// What a single image is, if the person said.
  ExtractKind? _kind;
  var _waking = false;
  var _sending = false;

  AiProblem? _problem;

  Reading? _reading;

  /// The files [_reading] came from. They are gone from the queue by now.
  List<WaitingFile> _read = const [];

  @override
  void initState() {
    super.initState();
    if (_controller.activeRoute == AiRoute.gateway) unawaited(_wake());
  }

  Future<void> _wake() async {
    _waking = true;
    await _controller.assistant!.wake();
    if (mounted) setState(() => _waking = false);
  }

  /// Sarvam reads up to ten at a time. The rest wait for the next go.
  List<WaitingFile> get _files => widget.intake.waiting.files.take(CaptureClient.maxPages).toList();

  ExtractKind _kindOf(List<WaitingFile> files) => files.any((f) => f.file.kind == MediaKind.pdf)
      ? ExtractKind.statement
      : files.length > 1
      ? ExtractKind.history
      : _kind ?? ExtractKind.receipt;

  Future<void> _send() async {
    final files = _files;
    final media = [for (final file in files) file.file];
    final kind = _kindOf(files);
    final refused = CaptureClient.problemWith(media);
    final preview = _controller.previewCapture(kind, files);
    if (refused != null || preview == null) {
      setState(() => _problem = refused ?? AiProblem.notConnected);
      return;
    }
    final approved = await confirmSendFiles(
      context,
      files: media,
      journey: Journey.now(_controller, '/v1/extract', kind.name),
    );
    if (!approved || !mounted) return;
    setState(() {
      _sending = true;
      _problem = null;
    });
    CaptureOutcome<Reading> outcome;
    try {
      outcome = await _controller.sendCapture(preview);
    } on StateError {
      outcome = const CaptureStale();
    }
    if (!mounted) return;
    setState(() {
      _sending = false;
      switch (outcome) {
        case CaptureAnswer(:final value):
          _reading = value;
          _read = files;
        case CaptureFailed(:final problem):
          _problem = problem;
        case CaptureStale():
          _problem = AiProblem.notConnected;
      }
    });
  }

  static String _dayLabel(Reading reading, int page, DateTime at) {
    final day = IstDay.of(at).shortDate;
    final number = reading.takenAt.length > 1 ? ' ${page + 1}' : '';
    return reading.guessed.contains(page)
        ? 'No date on ${number.isEmpty ? 'this screenshot' : 'screenshot$number'}, so we used '
              '$day. Change it'
        : 'Screenshot$number from $day';
  }

  Future<void> _changeDay(int page) async {
    final day = await pickDay(
      context,
      IstDay.of(_reading!.takenAt[page]),
      now: _controller.clock(),
    );
    if (day == null || !mounted) return;
    setState(() => _reading = _reading!.takenOn(page, day));
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !_sending,
    onPopInvokedWithResult: (didPop, _) {
      // What came while an answer was on show hasn't been seen yet.
      if (didPop && _reading == null) widget.intake.forgetFiles();
    },
    child: Scaffold(
      appBar: AppBar(
        title: ListenableBuilder(
          listenable: widget.intake,
          builder: (context, _) => Text(
            _reading == null && (widget.intake.statement == null || widget.intake.locked > 0)
                ? 'Add from files'
                : 'Found payments',
          ),
        ),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([_controller, widget.intake, widget.intake.waiting]),
          builder: (context, _) => switch ((_reading, widget.intake.statement)) {
            _ when _sending => const SarvamWorking(
              'Sarvam is reading. This usually takes a few seconds, and longer for many pages.',
            ),
            (final reading?, _) => _foundPage(context, reading),
            _ when widget.intake.locked > 0 => _LockedStatements(widget.intake),
            (_, final statement?) => _statementPage(context, statement),
            _ => _waitingPage(context),
          },
        ),
      ),
    ),
  );

  Widget _waitingPage(BuildContext context) {
    final files = _files;
    final on = _controller.assistantConsent != null && !_controller.trialOver;
    final problem = _problem ?? widget.intake.problem;
    final later = widget.intake.waiting.files.length - files.length;
    return ActionPage(
      action: [
        if (files.isNotEmpty && on)
          FilledButton.icon(
            onPressed: _send,
            icon: const Icon(Icons.document_scanner_outlined),
            label: const Text('Read with Sarvam'),
          ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => showAddExpense(context, _controller, discovery: widget.discovery),
          child: const Text('Type it in'),
        ),
      ],
      children: [
        Text(
          files.isEmpty ? 'Nothing to read' : 'Check before sending',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 6),
        if (files.isNotEmpty)
          Text(
            on
                ? 'Nothing is sent until you approve it. Take out anything you don’t want Sarvam to '
                      'read.'
                : 'Sarvam is off, so nothing is sent. These wait on this phone for up to 7 days. '
                      'You can turn on Sarvam in Settings, or type the payment in.',
          )
        else if (problem == null)
          const Text(
            'Choose a payment screenshot or a statement, or share one with PaisaPilot. CSV and '
            'Excel statements are read on this device.',
          ),
        if (problem != null)
          SaveFailed(Strings.of(_controller.data.language).assistantProblem(problem)),
        if (problem != null && widget.savedExample != null)
          TextButton(
            onPressed: widget.savedExample,
            child: const Text('See the saved example instead'),
          ),
        if (files.isNotEmpty && on && _waking)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Semantics(
              liveRegion: true,
              child: const Text(
                'Waking up the server. This can take up to a minute.',
                style: TextStyle(color: Quiet.muted),
              ),
            ),
          ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final file in files)
              Stack(
                children: [
                  FileTile(file.file),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: IconButton.filled(
                      tooltip: 'Remove',
                      onPressed: () => widget.intake.waiting.remove([file]),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ),
                ],
              ),
          ],
        ),
        if (later > 0) ...[
          const SizedBox(height: 12),
          Text('$later more can be read after these.'),
        ],
        if (files.length == 1 && files.single.file.kind != MediaKind.pdf && on) ...[
          const SizedBox(height: 18),
          const Text('What does it show?'),
          const SizedBox(height: 8),
          SegmentedButton<ExtractKind>(
            segments: const [
              ButtonSegment(value: ExtractKind.receipt, label: Text('One receipt')),
              ButtonSegment(value: ExtractKind.history, label: Text('Payment list')),
            ],
            selected: {_kindOf(files)},
            onSelectionChanged: (kind) => setState(() => _kind = kind.single),
          ),
        ],
        const SizedBox(height: 18),
        Wrap(
          spacing: 8,
          children: [
            if (widget.intake.canPick)
              TextButton.icon(
                onPressed: widget.intake.pick,
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: Text(files.isEmpty ? 'Choose screenshots' : 'Add another'),
              ),
            if (widget.intake.canChoose)
              TextButton.icon(
                onPressed: widget.intake.choose,
                icon: const Icon(Icons.upload_file_outlined),
                label: const Text('Choose a file'),
              ),
          ],
        ),
      ],
    );
  }

  Widget _nothingFound(BuildContext context, String why) => ActionPage(
    action: [
      FilledButton(
        onPressed: () => showAddExpense(context, _controller, discovery: widget.discovery),
        child: const Text('Type it in'),
      ),
    ],
    children: [
      Text('No payments found', style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 6),
      Text(why),
    ],
  );

  /// From CSV and Excel files, which were read here.
  Widget _statementPage(BuildContext context, Statement statement) {
    final (:payments, files: _, :unread, :older) = statement;
    final leftOut = unread == 0
        ? null
        : '$unread ${unread == 1 ? 'line' : 'lines'} couldn’t be read for certain, so '
              '${unread == 1 ? 'it was' : 'they were'} left out.';
    if (payments.isEmpty) {
      return _nothingFound(context, leftOut ?? 'There is no payment in that file.');
    }
    return FoundPayments(
      controller: _controller,
      candidates: payments,
      statement: true,
      asksPaidVia: true,
      discovery: widget.discovery,
      ifLeft: 'You can choose the same file again later.',
      above: (_) => [
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text('Read on this device. The file isn’t sent anywhere.'),
        ),
        if (leftOut != null)
          Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(leftOut)),
        if (older > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '$older older ${older == 1 ? 'payment isn’t' : 'payments aren’t'} shown. Download a '
              'shorter period to add them.',
            ),
          ),
      ],
    );
  }

  Widget _foundPage(BuildContext context, Reading reading) {
    if (reading.candidates.isEmpty) {
      return _nothingFound(
        context,
        'Sarvam didn’t see a payment there. A clearer or closer screenshot may help.',
      );
    }
    return FoundPayments(
      controller: _controller,
      candidates: reading.candidates,
      files: [for (final file in _read) file.file],
      asksPaidVia: true,
      otherApp: reading.otherApp,
      discovery: widget.discovery,
      above: (_) => [
        for (final (page, at) in reading.takenAt.indexed)
          if (reading.countsFrom(page))
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _changeDay(page),
                icon: const Icon(Icons.event_outlined),
                label: Text(_dayLabel(reading, page, at)),
              ),
            ),
      ],
    );
  }
}

/// Asks for the password of a statement, and opens it on this device.
class _LockedStatements extends StatefulWidget {
  const _LockedStatements(this.intake);
  final SharedIntake intake;

  @override
  State<_LockedStatements> createState() => _LockedStatementsState();
}

class _LockedStatementsState extends State<_LockedStatements> {
  final _password = TextEditingController();
  var _hidden = true;
  var _opening = false;
  var _wrong = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_opening || _password.text.isEmpty) return;
    setState(() {
      _opening = true;
      _wrong = false;
    });
    final opened = await widget.intake.unlock(_password.text);
    // This page goes away when nothing is locked any more.
    if (!mounted) return;
    if (opened) _password.clear();
    setState(() {
      _opening = false;
      _wrong = !opened;
    });
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.intake.locked;
    return ActionPage(
      action: [
        FilledButton.icon(
          onPressed: _opening ? null : _unlock,
          icon: const Icon(Icons.lock_open_outlined),
          label: Text(_opening ? 'Opening' : 'Unlock'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _opening ? null : widget.intake.skipLocked,
          child: Text(count == 1 ? 'Skip it' : 'Skip them'),
        ),
      ],
      children: [
        Text(
          count == 1 ? 'This statement has a password' : '$count statements have a password',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 6),
        const Text(
          'The email or page you got it from says how it is made, often from your name, date of '
          'birth, PAN or customer ID.',
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _password,
          autofocus: true,
          obscureText: _hidden,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _unlock(),
          decoration: InputDecoration(
            labelText: 'Statement password',
            errorText: _wrong ? 'That password didn’t open it.' : null,
            suffixIcon: IconButton(
              tooltip: _hidden ? 'Show password' : 'Hide password',
              onPressed: () => setState(() => _hidden = !_hidden),
              icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'The password is used once on this device, and is never saved or sent. An Excel file is '
          'then read here. A PDF waits until you approve sending an unlocked copy to Sarvam.',
        ),
      ],
    );
  }
}
