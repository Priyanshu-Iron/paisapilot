import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../assistant/capture_client.dart';
import '../demo/pretending.dart';
import '../demo/words.dart';
import '../discovery/upi_discovery.dart';
import '../domain/calendar.dart';
import '../domain/entry.dart';
import '../domain/insights.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import '../domain/strategy.dart';
import 'ask_sarvam.dart';
import 'entry_screen.dart';
import 'send_sheet.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// Where the money went: over time, by payment app, by category and by place. All of it is worked
/// out on this device. Sarvam only hears rounded shares, and only when the person approves them.
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({required this.controller, this.discovery, this.onAddFile, super.key});
  final LedgerController controller;
  final UpiDiscovery? discovery;

  /// Offered while there is nothing to show. Null where no file can be chosen.
  final VoidCallback? onAddFile;

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  var _span = Span.month;

  /// How many weeks or months ago.
  var _back = 0;

  /// Changes with every request and every other period, so a late answer can't land on it.
  var _asked = Object();
  var _waiting = false;
  CaptureOutcome<InsightPlan>? _outcome;

  void _show(int back, [Span? span]) => setState(() {
    _back = back;
    _span = span ?? _span;
    _asked = Object();
    _waiting = false;
    _outcome = null;
  });

  Future<void> _ask(InsightQuestion question) async {
    final controller = widget.controller;
    final preview = controller.previewInsight(question);
    if (preview == null) return;
    final journey = Journey.now(controller, '/v1/insights', preview.body);
    final approved = await confirmSend(
      context,
      title: 'Send these shares?',
      body: preview.body,
      journey: journey,
      purpose:
          'It goes ${journey.via} to Sarvam 105B, which suggests where to start. These are shares '
          'of your spending in percent, rounded to the nearest 5, and whether each went up or '
          'down. Your amounts, shops, payment apps and dates stay on this device.',
    );
    if (!approved || !mounted) return;
    final asked = Object();
    setState(() {
      _asked = asked;
      _waiting = true;
      _outcome = null;
    });
    CaptureOutcome<InsightPlan> outcome;
    try {
      outcome = await controller.sendInsight(preview);
    } on StateError {
      outcome = const CaptureStale();
    }
    if (!mounted || !identical(asked, _asked)) return;
    setState(() {
      _waiting = false;
      _outcome = outcome;
    });
  }

  void _openSlice(String title, List<ResolvedEntry> items) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => _PaymentsScreen(
        controller: widget.controller,
        discovery: widget.discovery,
        title: title,
        ids: [for (final item in items) item.entry.id],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final s = Strings.of(controller.data.language);
    final text = Theme.of(context).textTheme;
    final seen = Insights.of(controller.ledger, _span, now: controller.clock(), back: _back);
    final held = controller.ledger.needsReview.where((r) => r.contributionPaise == 0).length;

    if (controller.ledger.all.every((r) => r.contributionPaise == 0)) {
      return ScreenBody(
        children: [
          Text(s.insights, style: text.headlineMedium),
          const SizedBox(height: 14),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.insightsEmptyTitle, style: text.titleMedium),
                const SizedBox(height: 4),
                Text(s.insightsEmptyBody),
                if (widget.onAddFile case final add?) ...[
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: add,
                    icon: const Icon(Icons.upload_file_outlined),
                    label: Text(s.addFile),
                  ),
                ],
              ],
            ),
          ),
          if (held > 0) Text(s.waitingNotCounted(held)),
        ],
      );
    }

    // [all] has every part of the same list. Money that came back can leave another sum for apps
    // than for categories.
    Widget bar(String name, int paise, List<ResolvedEntry> items, Iterable<int> all) => _Bar(
      name: name,
      paise: paise,
      share: (paise * 100 / all.reduce((a, b) => a + b)).round(),
      payments: s.payments(items.length),
      length: paise / all.first,
      onTap: () => _openSlice(name, items),
    );
    // Apps keep their own names, and "Cash" or "Card" follow the language.
    String appName(String name) => name == PaymentPlatform.unknown.label
        ? s.notKnown
        : switch (PaymentPlatform.values.where((p) => p.label == name).firstOrNull) {
            final platform? => s.platform(platform),
            null => name,
          };
    final question = controller.strategies.insight(seen.shares);

    return ScreenBody(
      children: [
        Ends(
          children: [
            Text(s.insights, style: text.headlineMedium),
            SegmentedButton<Span>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: Span.week, label: Text(s.week)),
                ButtonSegment(value: Span.month, label: Text(s.month)),
              ],
              selected: {_span},
              onSelectionChanged: (span) => _show(0, span.single),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                seen.soFar ? s.soFar(s.periodLabel(seen.period)) : s.periodLabel(seen.period),
                style: text.titleMedium,
              ),
            ),
            IconButton(
              tooltip: s.earlierPeriod,
              onPressed: seen.hasEarlier ? () => _show(_back + 1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: s.laterPeriod,
              onPressed: _back > 0 ? () => _show(_back - 1) : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Semantics(
          liveRegion: true,
          child: FittedBox(
            alignment: Alignment.centerLeft,
            fit: BoxFit.scaleDown,
            child: Text(
              formatPaise(seen.totalPaise),
              style: const TextStyle(fontSize: 46, height: 1.25, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        if (seen.beforePaise case final before? when seen.byCategory.isNotEmpty)
          Text(
            s.comparedWith(
              formatPaise((seen.totalPaise - before).abs()),
              (seen.totalPaise - before).sign,
              s.periodLabel(seen.period.previous),
              sameDays: seen.soFar,
            ),
          ),
        const SizedBox(height: 18),
        _Trend(seen, dates: s.dates, onPick: _show),
        const SizedBox(height: 24),
        if (seen.byCategory.isEmpty)
          Text(s.nothingInPeriod)
        else ...[
          _Heading(s.byApp),
          for (final slice in seen.byApp)
            bar(
              appName(slice.name),
              slice.paise,
              slice.items,
              seen.byApp.map((slice) => slice.paise),
            ),
          if (seen.byApp.any((slice) => slice.name == PaymentPlatform.unknown.label))
            Text(s.nameTheApp, style: const TextStyle(color: Quiet.muted, fontSize: 14)),
          const SizedBox(height: 20),
          _Heading(s.byCategory),
          if (seen.riser case final riser?)
            Text(s.grewMost(s.categoryName(riser.category), formatPaise(riser.morePaise))),
          for (final slice in seen.byCategory)
            bar(
              s.categoryName(slice.category),
              slice.paise,
              slice.items,
              seen.byCategory.map((slice) => slice.paise),
            ),
          if (question != null) ...[const SizedBox(height: 14), _sarvam(context, question)],
          if (seen.places.isNotEmpty) ...[
            const SizedBox(height: 20),
            _Heading(s.topPlaces),
            if (seen.smallRepeat case final small?)
              Text(
                s.smallRepeats(
                  small.name,
                  small.items.length,
                  formatPaise(Insights.smallPaise),
                  formatPaise(small.paise),
                ),
              ),
            for (final place in seen.places.take(5))
              _Place(
                name: place.name,
                payments: s.payments(place.items.length),
                paise: place.paise,
                onTap: () => _openSlice(place.name, place.items),
              ),
          ],
        ],
        const SizedBox(height: 16),
        if (held > 0) Text(s.waitingNotCounted(held)),
        Text(s.workedOutHere, style: const TextStyle(color: Quiet.muted)),
      ],
    );
  }

  Widget _sarvam(BuildContext context, InsightQuestion question) {
    final text = Theme.of(context).textTheme;
    final outcome = _outcome;
    final example = Pretending.ofSarvam(context) ? DemoWords.of(Strings.english) : null;
    return Panel(
      color: outcome is CaptureAnswer<InsightPlan> ? Quiet.mint : Quiet.sage,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: switch (outcome) {
                CaptureAnswer(value: (:final focus, :final reason, :final steps)) => [
                  Text('Start with ${focus.label}', style: text.titleMedium),
                  if (reason != null) Text(reason),
                  for (final step in steps) ...[
                    const SizedBox(height: 12),
                    Text(
                      step.title,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    Text(step.detail),
                    Text('The catch: ${step.tradeoff}'),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    example?.answer ??
                        'Suggested by Sarvam 105B from the rounded shares. It knows nothing else, '
                            'and this isn’t financial advice.',
                    style: const TextStyle(color: Quiet.muted),
                  ),
                ],
                _ => [
                  Text('Where should you start?', style: text.titleMedium),
                  const Text(
                    'Sarvam can pick one category and two small steps. It gets only the shares '
                    'above, rounded, and never an amount or a shop.',
                  ),
                  if (outcome != null) ...[
                    const SizedBox(height: 10),
                    Text(switch (outcome) {
                      CaptureFailed(:final problem) => problem.text,
                      _ => 'The assistant’s settings changed, so nothing was used.',
                    }, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ],
              },
            ),
          ),
          const SizedBox(height: 14),
          AskSarvam(
            controller: widget.controller,
            waiting: _waiting,
            again: outcome is CaptureAnswer<InsightPlan>,
            onAsk: () => _ask(question),
            toGet: 'a place to start',
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}

/// One column for each of six periods. Tapping one opens it.
class _Trend extends StatelessWidget {
  const _Trend(this.seen, {required this.dates, required this.onPick});
  final DateNames dates;
  final Insights seen;
  final void Function(int back) onPick;

  static const _height = 132.0;

  /// The first round number that two even steps reach.
  static int _topOf(int most) {
    if (most <= 0) return 0;
    final step = most / 100 / 2;
    final unit = pow(10, (log(step) / ln10).floor()).toDouble();
    final round = [1, 2, 2.5, 5, 10].firstWhere((n) => n * unit >= step * .9999);
    return (round * unit * 2 * 100).round();
  }

  @override
  Widget build(BuildContext context) {
    final top = _topOf(seen.trend.map((t) => t.paise).reduce(max));
    const small = TextStyle(
      fontSize: 12,
      color: Quiet.muted,
      fontFeatures: [FontFeature.tabularFigures()],
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Stack(
            children: [
              for (final at in [0.0, .5, 1.0])
                Positioned(
                  left: 0,
                  right: 0,
                  top: _height * at,
                  child: const SizedBox(height: 1, child: ColoredBox(color: Quiet.border)),
                ),
              Row(
                children: [
                  for (final (:period, :back, :paise) in seen.trend)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: period.label == seen.period.label,
                        label: '${period.labelIn(dates)}, ${formatPaise(paise)}',
                        child: ExcludeSemantics(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => onPick(back),
                            child: Column(
                              children: [
                                SizedBox(
                                  height: _height,
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: Container(
                                      width: 24,
                                      height: top == 0 ? 0 : max(0, paise) / top * _height,
                                      decoration: BoxDecoration(
                                        color: period.label == seen.period.label
                                            ? Quiet.teal
                                            : Quiet.fadedTeal,
                                        borderRadius: const BorderRadius.vertical(
                                          top: Radius.circular(4),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  height: 48,
                                  child: Center(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        period.shortIn(dates),
                                        style: period.label == seen.period.label
                                            ? small.copyWith(
                                                color: Quiet.ink,
                                                fontWeight: FontWeight.w700,
                                              )
                                            : small,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        // Every value can be read from its column, so a screen reader skips these.
        ExcludeSemantics(
          child: SizedBox(
            width: 44,
            height: _height + 16,
            child: Stack(
              children: [
                if (top > 0)
                  for (final (at, paise) in [(0.0, top), (.5, top ~/ 2)])
                    Positioned(
                      top: max(0, _height * at - 9),
                      left: 0,
                      right: 0,
                      child: FittedBox(
                        alignment: Alignment.centerLeft,
                        fit: BoxFit.scaleDown,
                        child: Text(shortRupees(paise), style: small),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// One part of the spending: its name, its amount and a bar to compare it with the others.
class _Bar extends StatelessWidget {
  const _Bar({
    required this.name,
    required this.paise,
    required this.share,
    required this.payments,
    required this.length,
    required this.onTap,
  });

  final String name;
  final int paise;
  final int share;
  final String payments;

  /// From 0 to 1.
  final double length;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '$name, ${formatPaise(paise)}, $share%, $payments',
    child: ExcludeSemantics(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(child: Text(name, style: const TextStyle(fontSize: 16))),
                  const SizedBox(width: 10),
                  Text('$share%', style: const TextStyle(color: Quiet.muted)),
                  const SizedBox(width: 10),
                  Text(formatPaise(paise), style: amountStyle.copyWith(fontSize: 16)),
                ],
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  // A sliver still shows that there is something.
                  widthFactor: max(length, .01),
                  child: Container(
                    height: 10,
                    decoration: const BoxDecoration(
                      color: Quiet.teal,
                      borderRadius: BorderRadius.horizontal(right: Radius.circular(4)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Place extends StatelessWidget {
  const _Place({
    required this.name,
    required this.payments,
    required this.paise,
    required this.onTap,
  });
  final String name;
  final String payments;
  final int paise;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: const TextStyle(fontSize: 16)),
                  Text(payments, style: const TextStyle(color: Quiet.muted)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(formatPaise(paise), style: amountStyle.copyWith(fontSize: 16)),
          ],
        ),
      ),
    ),
  );
}

/// The payments behind one bar.
class _PaymentsScreen extends StatelessWidget {
  const _PaymentsScreen({
    required this.controller,
    required this.discovery,
    required this.title,
    required this.ids,
  });
  final LedgerController controller;
  final UpiDiscovery? discovery;
  final String title;
  final List<String> ids;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => ScreenBody(
          children: [
            for (final id in ids)
              if (controller.ledger[id] case final item?)
                EntryRow(
                  strings: Strings.of(controller.data.language),
                  item: item,
                  showDate: true,
                  onTap: () => openEntry(context, controller, id, discovery: discovery),
                ),
          ],
        ),
      ),
    ),
  );
}
