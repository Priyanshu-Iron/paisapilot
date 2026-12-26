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
import '../domain/candidate.dart';
import '../domain/entry.dart';
import '../domain/matching.dart';
import '../domain/media.dart';
import '../domain/money.dart';
import 'add_expense_sheet.dart';
import 'reading_editor.dart';
import 'send_sheet.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// From shared screenshots to entries: check, approve, look over what was found, add.
class CaptureScreen extends StatefulWidget {
  const CaptureScreen({required this.controller, required this.intake, this.discovery, super.key});
  final LedgerController controller;
  final SharedIntake intake;
  final UpiDiscovery? discovery;

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> with SavesChanges<CaptureScreen> {
  LedgerController get _controller => widget.controller;

  /// What a single image is, if the person said.
  ExtractKind? _kind;
  var _waking = false;
  var _sending = false;
  AiProblem? _problem;

  Reading? _reading;

  /// The files [_reading] came from. They are gone from the queue by now.
  List<WaitingFile> _read = const [];
  final _fixes = <int, ReadingFix>{};
  final _ticks = <int, bool>{};

  /// Rows that Sarvam was asked about, and whether it was sure they repeat a payment.
  final _asked = <int, bool>{};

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

  /// What was found, compared with the ledger as it is now.
  List<(Candidate, Match)> get _found {
    final found = [
      for (final (i, found) in _reading!.candidates.indexed)
        if (_fixes[i] case final fix?) found.fixed(fix) else found,
    ];
    return [
      for (final (i, (c, match)) in matchCandidates(found, _controller.data.entries).indexed)
        (
          c,
          switch (match) {
            MaybeSame(:final known) when _asked[i] ?? false => SamePayment(known),
            Repeat(:final of) when _asked[i] ?? false => Repeat(of, sure: true),
            _ => match,
          },
        ),
    ];
  }

  /// Everything readable starts ticked, except what is already there or didn't go through.
  bool _ticked(int i, Candidate found, Match match) =>
      found.amountPaise != null &&
      (_ticks[i] ??
          switch (match) {
            NewPayment() || MaybeSame() || Repeat(sure: false) => true,
            SamePayment() || Repeat() || Excluded() => false,
          });

  Future<void> _ask(PairsPreview preview) async {
    final many = preview.count == 1 ? 'this pair' : 'each of these ${preview.count} pairs';
    final approved = await confirmSend(
      context,
      title: 'Ask about ${preview.count} unclear ${preview.count == 1 ? 'pair' : 'pairs'}?',
      body: preview.body,
      purpose:
          'It goes ${Journey.now(_controller, '/v1/decide', preview.body).via} to Sarvam Prism, '
          'which says how likely it is that $many is one payment.',
      journey: Journey.now(_controller, '/v1/decide', preview.body),
    );
    if (!approved || !mounted) return;
    setState(() {
      _sending = true;
      _problem = null;
    });
    CaptureOutcome<Set<int>> outcome;
    try {
      outcome = await _controller.askSame(preview);
    } on StateError {
      outcome = const CaptureStale();
    }
    if (!mounted) return;
    setState(() {
      _sending = false;
      switch (outcome) {
        case CaptureAnswer(value: final same):
          for (final row in preview.rows) {
            _asked[row] = same.contains(row);
          }
        case CaptureFailed(:final problem):
          _problem = problem;
        case CaptureStale():
          _problem = AiProblem.notConnected;
      }
    });
  }

  Future<void> _edit(int i, Candidate found) async {
    final fix = await editReading(
      context,
      amountPaise: found.amountPaise,
      payee: found.payee,
      at: found.at,
      timeKnown: found.timeKnown,
      now: _controller.clock(),
    );
    if (fix == null || !mounted) return;
    setState(() {
      _fixes[i] = fix;
      // It may be another payment now, so the rows it was compared with start over too.
      _asked.clear();
    });
  }

  Future<void> _changeDay(int page) async {
    final day = await pickDay(
      context,
      IstDay.of(_reading!.takenAt[page]),
      now: _controller.clock(),
    );
    if (day == null || !mounted) return;
    setState(() {
      _reading = _reading!.takenOn(page, day);
      _asked.clear();
    });
  }

  Future<void> _add(List<FoundRow> rows) async {
    if (!await store(() => _controller.addFound(rows)) || !mounted) return;
    final count = rows.where((r) => r.add).length;
    showUndo(
      context,
      count == 0 ? 'Nothing new to add.' : 'Added $count ${count == 1 ? 'payment' : 'payments'}.',
      _controller,
    );
    Navigator.of(context).pop();
  }

  Future<void> _leave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave without adding?'),
        content: const Text('What was read is lost, and reading it again uses another request.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Stay')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Leave')),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !_sending && !saving && (_reading?.candidates.isEmpty ?? true),
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && !_sending && !saving) unawaited(_leave());
    },
    child: Scaffold(
      appBar: AppBar(title: Text(_reading == null ? 'Add from screenshots' : 'Found payments')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([_controller, widget.intake, widget.intake.waiting]),
          builder: (context, _) => switch (_reading) {
            _ when _sending => const _Reading(),
            null => _waitingPage(context),
            _ => _foundPage(context),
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
                ? 'Nothing has been sent. Take out anything you don’t want Sarvam to read.'
                : 'Sarvam is off, so nothing is sent. These wait on this phone for up to 7 days. '
                      'You can turn on Sarvam in Settings, or type the payment in.',
          )
        else if (problem == null)
          const Text('Share a payment screenshot with PaisaPilot, or add one from Today.'),
        if (problem != null)
          SaveFailed(Strings.of(_controller.data.language).assistantProblem(problem)),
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
        if (widget.intake.canPick) ...[
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: widget.intake.pick,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(files.isEmpty ? 'Choose screenshots' : 'Add another'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _foundPage(BuildContext context) {
    final found = _found;
    if (found.isEmpty) {
      return ActionPage(
        action: [
          FilledButton(
            onPressed: () => showAddExpense(context, _controller, discovery: widget.discovery),
            child: const Text('Type it in'),
          ),
        ],
        children: [
          Text('No payments found', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 6),
          const Text('Sarvam didn’t see a payment there. A clearer or closer screenshot may help.'),
        ],
      );
    }
    final reading = _reading!;
    final rows = <FoundRow>[
      for (final (i, (c, match)) in found.indexed)
        (found: c, match: match, add: _ticked(i, c, match)),
    ];
    final chosen = rows.where((r) => r.add).length;
    final unclear = rows
        .where(
          (r) =>
              r.add &&
              (r.found.shaky ||
                  switch (r.match) {
                    MaybeSame() || Repeat(sure: false) => true,
                    _ => false,
                  }),
        )
        .length;
    final onlyKnown = chosen == 0 && rows.any((r) => r.match is SamePayment);
    final pairs = _asked.isEmpty ? _controller.previewPairs(found) : null;
    return guardSave(
      ActionPage(
        action: [
          if (saveFailed) SaveFailed(Strings.of(_controller.data.language).saveFailed),
          if (unclear > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('$unclear will wait in Review until you check it.'),
            ),
          FilledButton(
            onPressed: chosen == 0 && !onlyKnown ? null : () => _add(rows),
            child: Text(onlyKnown ? 'Done' : 'Add $chosen'),
          ),
        ],
        children: [
          Text(
            '${found.length} ${found.length == 1 ? 'payment' : 'payments'} found',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 6),
          const Text('Nothing is added until you say so. Tap a payment to change it.'),
          const SizedBox(height: 12),
          for (final (page, at) in reading.takenAt.indexed)
            if (reading.countsFrom(page))
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _changeDay(page),
                  icon: const Icon(Icons.event_outlined),
                  label: Text('Screenshot from ${IstDay.of(at).shortDate}'),
                ),
              ),
          if (_problem case final problem?)
            SaveFailed(Strings.of(_controller.data.language).assistantProblem(problem)),
          if (pairs != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _ask(pairs),
                icon: const Icon(Icons.compare_arrows),
                label: Text(
                  'Ask Sarvam about ${pairs.count} unclear ${pairs.count == 1 ? 'pair' : 'pairs'}',
                ),
              ),
            ),
          for (final (i, (c, match)) in found.indexed)
            _FoundRow(
              c,
              about: _about(match, asked: _asked.containsKey(i)),
              file: c.page < _read.length ? _read[c.page].file : null,
              ticked: _ticked(i, c, match),
              onTick: c.amountPaise == null ? null : (on) => setState(() => _ticks[i] = on),
              onEdit: () => _edit(i, c),
            ),
        ],
      ),
    );
  }
}

/// How a found payment relates to one that is already there, or null if it doesn't.
String? _about(Match match, {required bool asked}) {
  final unsure = asked ? ' Sarvam couldn’t tell.' : '';
  return switch (match) {
    SamePayment(:final known) =>
      'Already added, ${switch (known.source) {
        EntrySource.alert => 'from a payment alert',
        EntrySource.screenshot => 'from a screenshot',
        EntrySource.statement => 'from a statement',
        EntrySource.voice => 'from a voice recap',
        EntrySource.manual || EntrySource.import => 'by you',
      }}',
    MaybeSame(:final known) =>
      'May be the same as ${known.merchant}, ${IstDay.of(known.at).shortDate}'
          '${known.timeKnown ? ' ${istTime(known.at)}' : ''}${asked ? '.' : ''}$unsure',
    Repeat(sure: true) => 'On another screenshot too',
    Repeat() => 'May be on another screenshot too${asked ? '.' : ''}$unsure',
    NewPayment() || Excluded() => null,
  };
}

class _Reading extends StatelessWidget {
  const _Reading();

  @override
  Widget build(BuildContext context) => ScreenBody(
    children: [
      const SizedBox(height: 60),
      const Center(child: CircularProgressIndicator()),
      const SizedBox(height: 24),
      Semantics(
        liveRegion: true,
        child: const Text(
          'Sarvam is reading. This usually takes a few seconds, and longer for many pages.',
          textAlign: TextAlign.center,
        ),
      ),
    ],
  );
}

class _FoundRow extends StatelessWidget {
  const _FoundRow(
    this.found, {
    required this.about,
    required this.file,
    required this.ticked,
    required this.onTick,
    required this.onEdit,
  });

  final Candidate found;

  /// See [_about].
  final String? about;
  final MediaFile? file;
  final bool ticked;
  final void Function(bool on)? onTick;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final missing = found.amountPaise == null;
    final warn = missing || found.shaky;
    final box = (found.marks['amount_inr'] ?? found.marks['date'])?.box;
    return Panel(
      color: warn ? Quiet.amber : Colors.white,
      onTap: onEdit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Checkbox(
                value: ticked,
                semanticLabel: 'Add ${found.payee}',
                onChanged: onTick == null ? null : (on) => onTick!(on ?? false),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(found.payee, style: Theme.of(context).textTheme.titleMedium),
                    Text(
                      [
                        IstDay.of(found.at).label,
                        if (found.timeKnown) istTime(found.at),
                        if (found.direction == PaymentDirection.incoming) 'Money in',
                        if (found.status == EntryStatus.failed) 'Failed',
                        if (found.status == EntryStatus.pending) 'Pending',
                      ].join(' · '),
                      style: TextStyle(color: warn ? Quiet.amberInk : Quiet.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(missing ? '₹ ?' : formatPaise(found.amountPaise!), style: amountStyle),
            ],
          ),
          if (about case final about?)
            Padding(padding: const EdgeInsets.only(top: 6), child: Text(about)),
          if (warn) ...[
            if (file != null && file!.kind != MediaKind.pdf && box != null)
              Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: _Spot(file!, box)),
            Text(
              missing ? 'Add an amount' : 'Not clear. Tap to check it.',
              style: const TextStyle(color: Quiet.amberInk, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }
}

/// The strip of the screenshot that a value was read from, with a frame around it.
class _Spot extends StatelessWidget {
  const _Spot(this.file, this.box);
  final MediaFile file;
  final (double, double, double, double) box;

  @override
  Widget build(BuildContext context) {
    final (_, top, _, bottom) = box;
    // Some room above and below, so the payment can be recognised.
    final from = (top - 0.04).clamp(0.0, 1.0);
    final height = (bottom + 0.04).clamp(0.0, 1.0) - from;
    return Semantics(
      label: 'Where this was on the screenshot',
      image: true,
      child: ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Align(
            alignment: Alignment(0, height >= 1 ? 0 : from / (1 - height) * 2 - 1),
            heightFactor: height,
            child: CustomPaint(
              foregroundPainter: _Frame(box),
              child: Image.memory(
                file.bytes,
                cacheWidth: 1000,
                width: double.infinity,
                fit: BoxFit.fitWidth,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Frame extends CustomPainter {
  const _Frame(this.box);
  final (double, double, double, double) box;

  @override
  void paint(Canvas canvas, Size size) {
    final (left, top, right, bottom) = box;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          left * size.width,
          top * size.height,
          right * size.width,
          bottom * size.height,
        ).inflate(4),
        const Radius.circular(6),
      ),
      Paint()
        ..color = Quiet.red
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_Frame old) => old.box != box;
}
