import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../assistant/capture_client.dart';
import '../assistant/connection.dart' show AiProblem;
import '../discovery/upi_discovery.dart';
import '../domain/calendar.dart';
import '../domain/candidate.dart';
import '../domain/entry.dart';
import '../domain/ledger.dart';
import '../domain/matching.dart';
import '../domain/statement_recovery.dart';
import '../domain/media.dart';
import '../domain/money.dart';
import 'paid_via_field.dart';
import 'reading_editor.dart';
import 'send_sheet.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// Payments that were read or heard, next to what the ledger already has. The person changes,
/// ticks and adds them. Closes the screen it is on when they are added.
class FoundPayments extends StatefulWidget {
  const FoundPayments({
    required this.controller,
    required this.candidates,
    this.files = const [],
    this.above,
    this.verb = 'Add',
    this.statement = false,
    this.asksPaidVia = false,
    this.otherApp,
    this.discovery,
    this.mustConfirm = false,
    this.mayAskSarvam = true,
    this.ifLeft = 'What was found is lost, and sending it again uses another request.',
    super.key,
  });

  final LedgerController controller;

  /// What leaving without adding means.
  final String ifLeft;

  /// Not empty. A new list means the pairs have to be compared again.
  final List<Candidate> candidates;

  /// Where each [Candidate.page] was read from.
  final List<MediaFile> files;

  /// Goes above the list. Gets the payments as they are now, with the person's changes.
  final List<Widget> Function(List<Candidate> now)? above;

  /// What the button says before the number of payments.
  final String verb;

  /// Whether to ask how all of them were paid. [otherApp] and what the source says fill it in.
  final bool asksPaidVia;
  final bool statement;
  final String? otherApp;
  final UpiDiscovery? discovery;

  /// Whether nothing that was read proves that the person paid. They then have to say so, and check
  /// the amount and the day, before it can be added.
  final bool mustConfirm;

  /// False for a message, which is only ever read here.
  final bool mayAskSarvam;

  @override
  State<FoundPayments> createState() => _FoundPaymentsState();
}

class _FoundPaymentsState extends State<FoundPayments> with SavesChanges<FoundPayments> {
  LedgerController get _controller => widget.controller;
  var _asking = false;
  int? _days;
  bool _stale = false;
  void _changeWindow(int? days) => setState(() {
    _days = days;
    _stale = false;
    _ticks.clear();
    _asked.clear();
    _problem = null;
  });
  AiProblem? _problem;
  final _fixes = <int, ReadingFix>{};

  /// Corrected rows whose day the person chose. The others still follow their screenshot's day.
  final _ownDay = <int>{};
  final _ticks = <int, bool>{};

  /// Rows the person said they paid. Only for [FoundPayments.mustConfirm].
  final _confirmed = <int>{};

  /// Null until the person picks something.
  PaidVia? _chosenVia;

  PaidVia get _recordedVia {
    final said = {
      for (final c in widget.candidates)
        if (c.direction != PaymentDirection.incoming) c.platform,
    };
    return (platform: said.length == 1 ? said.single : PaymentPlatform.unknown, app: null);
  }

  PaidVia get _paidVia =>
      _chosenVia ??
      switch (widget.otherApp) {
        final app? when _recordedVia == unknownPaidVia => (
          platform: PaymentPlatform.otherUpi,
          app: app,
        ),
        _ => _recordedVia,
      };

  /// [found] with how it was paid, unless its source already says the same.
  Candidate _withPaidVia(Candidate found) {
    final via = _paidVia;
    final said = (platform: found.platform, app: null);
    return !widget.asksPaidVia ||
            found.direction == PaymentDirection.incoming ||
            (_chosenVia == null && via == unknownPaidVia) ||
            via == said
        ? found
        : found.paying(via);
  }

  /// Rows that Sarvam was asked about, and whether it was sure they repeat a payment.
  final _asked = <int, bool>{};

  @override
  void didUpdateWidget(FoundPayments old) {
    super.didUpdateWidget(old);
    if (!identical(old.candidates, widget.candidates)) _asked.clear();
  }

  /// What was found, compared with the ledger as it is now.
  List<(Candidate, Match)> get _found {
    final found = [
      for (final (i, found) in widget.candidates.indexed)
        if (_fixes[i] case final fix?)
          found.fixed(
            _ownDay.contains(i)
                ? fix
                : (
                    amountPaise: fix.amountPaise,
                    payee: fix.payee,
                    at: found.at,
                    timeKnown: found.timeKnown,
                  ),
          )
        else
          found,
    ];
    return [
      for (final (i, (c, match)) in matchCandidates(found, _controller.ledger).indexed)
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

  /// Everything readable starts ticked, except what is already there or didn't go through. Review
  /// asks whether spending was counted twice, but not money in, so that starts unticked.
  bool _ticked(int i, Candidate found, Match match) =>
      found.amountPaise != null &&
      (!widget.mustConfirm || _confirmed.contains(i)) &&
      (_ticks[i] ??
          switch (match) {
            NewPayment() => true,
            MaybeSame() || Repeat(sure: false) => found.direction != PaymentDirection.incoming,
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
          'which says how likely it is that $many is one payment. The name, amount, direction, '
          'date, time and source of each are sent, including any that came from a payment alert. '
          'The text of an alert isn’t.',
      journey: Journey.now(_controller, '/v1/decide', preview.body),
    );
    if (!approved || !mounted) return;
    setState(() {
      _asking = true;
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
      _asking = false;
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
      mustConfirm: widget.mustConfirm,
    );
    if (fix == null || !mounted) return;
    setState(() {
      _fixes[i] = fix;
      if (widget.mustConfirm) {
        _confirmed.add(i);
        _ticks[i] = true;
      }
      if (IstDay.of(fix.at) != IstDay.of(found.at)) _ownDay.add(i);
      // It may be another payment now, so the rows it was compared with start over too.
      _asked.clear();
    });
  }

  bool _disputed(FoundRow row) => switch (row.match) {
    final SamePayment match => match.amountConflict(row.found),
    _ => false,
  };

  Future<void> _add(List<FoundRow> rows, Ledger comparedWith) async {
    _stale = false;
    if (!await store(() => _controller.addFound(rows, comparedWith: comparedWith))) {
      if (mounted && !identical(comparedWith, _controller.ledger)) {
        setState(() {
          _ticks.clear();
          _asked.clear();
          _stale = true;
        });
      }
      return;
    }
    if (!mounted) return;
    final count = rows.where((r) => r.add).length;
    showUndo(
      context,
      rows.any(_disputed)
          ? 'Check the amounts that disagree in Review.'
          : count == 0
          ? 'Nothing new to add.'
          : 'Added $count ${count == 1 ? 'payment' : 'payments'}.',
      _controller,
    );
    Navigator.of(context).pop();
  }

  Future<void> _leave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave without adding?'),
        content: Text(widget.ifLeft),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Stay')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Leave')),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final strings = Strings.of(_controller.data.language);
    final comparedWith = _controller.ledger;
    final found = _found;
    final recovery = _days == null
        ? null
        : StatementRecovery(
            found,
            today: IstDay.of(_controller.clock()),
            days: _days!,
            rules: _controller.data.rules,
          );
    bool selected(int i, Candidate c, Match match) => recovery == null
        ? _ticked(i, c, match)
        : recovery.status[i] == RecoveryStatus.missing && (_ticks[i] ?? true);
    final rows = <FoundRow>[
      for (final (i, (c, match)) in found.indexed)
        // Recovery is additions only. Even a skipped SamePayment would
        // otherwise update the existing entry or stage a disputed amount.
        if (recovery == null || selected(i, c, match))
          (found: _withPaidVia(c), match: match, add: selected(i, c, match)),
    ];
    final chosen = rows.where((r) => r.add).length;
    final unclear = rows
        .where(
          (r) =>
              _disputed(r) ||
              r.add &&
                  (r.found.shaky ||
                      r.found.kind == EntryKind.unknown ||
                      r.found.direction != PaymentDirection.incoming &&
                          switch (r.match) {
                            MaybeSame() || Repeat(sure: false) => true,
                            _ => false,
                          }),
        )
        .length;
    final onlyKnown = chosen == 0 && rows.any((r) => r.match is SamePayment);
    final pairs = recovery == null && widget.mayAskSarvam && _asked.isEmpty
        ? _controller.previewPairs(found)
        : null;
    return PopScope<Object?>(
      // With everything in the ledger already, there is nothing to lose.
      canPop:
          chosen == 0 &&
          unclear == 0 &&
          !_asking &&
          !saving &&
          recovery == null &&
          rows.every((r) => r.match is SamePayment),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_asking && !saving) unawaited(_leave());
      },
      child: _asking
          ? const SarvamWorking('Sarvam is comparing them.')
          : guardSave(
              ActionPage(
                action: [
                  if (_stale)
                    SaveFailed(strings.staleMatches)
                  else if (saveFailed)
                    SaveFailed(Strings.of(_controller.data.language).saveFailed),
                  if (unclear > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text('$unclear will wait in Review until you check it.'),
                    ),
                  FilledButton(
                    onPressed: chosen == 0 && !onlyKnown ? null : () => _add(rows, comparedWith),
                    child: Text(onlyKnown ? 'Done' : '${widget.verb} $chosen'),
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
                  if (widget.statement) ...[
                    Text(strings.findMissing),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final days in <int?>[null, 7, 30])
                          ChoiceChip(
                            label: Text(
                              days == null ? strings.fullStatement : strings.recentDays(days),
                            ),
                            selected: _days == days,
                            onSelected: (on) {
                              if (on) _changeWindow(days);
                            },
                          ),
                      ],
                    ),
                    if (recovery != null) _RecoverySummary(recovery, strings),
                    const SizedBox(height: 12),
                  ],
                  if (widget.asksPaidVia) ...[
                    PaidViaField(
                      controller: _controller,
                      discovery: widget.discovery,
                      value: _paidVia,
                      past: true,
                      label: 'Paid via, for all of these',
                      onChanged: (via) => setState(() => _chosenVia = via),
                    ),
                    const SizedBox(height: 12),
                  ],
                  ...?widget.above?.call([for (final (c, _) in found) c]),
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
                    if (recovery == null || recovery.status.containsKey(i))
                      _FoundRow(
                        c,
                        now: _controller.clock(),
                        about: recovery?.status[i] == RecoveryStatus.check
                            ? strings.checkStatementRow
                            : widget.statement && match is Repeat
                            ? strings.rowRepeated
                            : match is SamePayment && match.amountConflict(c)
                            ? 'This reference also shows ${formatPaise(match.known.recordedAmountPaise)}. '
                                  'Choose the correct amount in Review.'
                            : _about(match, asked: _asked.containsKey(i)),
                        file: c.page < widget.files.length ? widget.files[c.page] : null,
                        ticked: selected(i, c, match),
                        onTick: recovery != null && recovery.status[i] != RecoveryStatus.missing
                            ? null
                            : widget.mustConfirm && !_confirmed.contains(i)
                            ? (_) => _edit(i, c)
                            : c.amountPaise == null
                            ? null
                            : (on) => setState(() => _ticks[i] = on),
                        onEdit: () => _edit(i, c),
                      ),
                ],
              ),
            ),
    );
  }
}

class _RecoverySummary extends StatelessWidget {
  const _RecoverySummary(this.preview, this.strings);
  final StatementRecovery preview;
  final Strings strings;

  @override
  Widget build(BuildContext context) {
    final count = preview.count;
    final dates = preview.byDay.keys.toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${preview.first} – ${preview.last} IST'),
        Semantics(
          liveRegion: true,
          child: Text(
            strings.recoveryCounts(
              count(RecoveryStatus.missing),
              count(RecoveryStatus.matched),
              count(RecoveryStatus.check),
              count(RecoveryStatus.excluded),
            ),
          ),
        ),
        if (preview.sources.isNotEmpty)
          Text(
            '${strings.recordedSources} · ${preview.sources.entries.map((e) => "${strings.sourceName(e.key)} ${e.value}").join(" · ")}',
          ),
        if (dates.isNotEmpty)
          Text(
            '${strings.possibleGaps} · ${dates.map((d) => "${strings.shortDate(d)} (${preview.byDay[d]})").join(" · ")}',
          ),
        Text(strings.recoveryHelp),
      ],
    );
  }
}

/// A wait for Sarvam, with [text] saying what for.
class SarvamWorking extends StatelessWidget {
  const SarvamWorking(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => ScreenBody(
    children: [
      const SizedBox(height: 60),
      const Center(child: CircularProgressIndicator()),
      const SizedBox(height: 24),
      Semantics(liveRegion: true, child: Text(text, textAlign: TextAlign.center)),
    ],
  );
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
        EntrySource.message => 'from a message',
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

class _FoundRow extends StatelessWidget {
  const _FoundRow(
    this.found, {
    required this.now,
    required this.about,
    required this.file,
    required this.ticked,
    required this.onTick,
    required this.onEdit,
  });

  final Candidate found;
  final DateTime now;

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
                        IstDay.of(found.at).labelAt(now),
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
