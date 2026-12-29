import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../discovery/upi_discovery.dart';
import '../domain/calendar.dart';
import '../domain/entry.dart';
import '../domain/insights.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import 'ask_money_screen.dart';
import 'filter_chips.dart';
import 'payments_screen.dart';
import 'spending_ring.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// Where the money went: over time, by payment app, by category and by place. All of it is worked
/// out on this device.
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({
    required this.controller,
    this.discovery,
    this.onAddFile,
    this.onOpenSave,
    super.key,
  });
  final LedgerController controller;
  final UpiDiscovery? discovery;

  /// Offered while there is nothing to show. Null where no file can be chosen.
  final VoidCallback? onAddFile;

  /// Goes to the Save tab, where a cap can be set.
  final VoidCallback? onOpenSave;

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  var _span = Span.month;

  /// How many weeks or months ago.
  var _back = 0;

  Category? _category;
  String? _paidVia;

  void _show(int back, [Span? span]) => setState(() {
    _back = back;
    _span = span ?? _span;
  });

  Future<void> _askMoney() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => AskMoneyScreen(
        controller: widget.controller,
        span: _span,
        back: _back,
        discovery: widget.discovery,
        onOpenSave: widget.onOpenSave,
      ),
    ),
  );

  void _openSlice(String title, List<ResolvedEntry> items) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PaymentsScreen(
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
    final seen = Insights.of(
      controller.ledger,
      _span,
      now: controller.clock(),
      back: _back,
      category: _category,
      paidVia: _paidVia,
    );
    final filtered = _category != null || _paidVia != null;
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

    final counted = controller.ledger.all.where((r) => r.contributionPaise != 0);
    final categories = {for (final r in counted) r.category!, ?_category};
    final ways = {for (final r in counted) controller.ledger.paidWith(r).paidVia, ?_paidVia};
    final wayColors = paidViaColors(ways);
    RingPart part(String name, int paise, List<ResolvedEntry> items, Color color) => (
      name: name,
      paise: paise,
      payments: s.payments(items.length),
      color: color,
      onTap: () => _openSlice(name, items),
    );
    // A part that ended below zero can't be drawn, so the others can add up to more.
    Widget? cameBack(Iterable<int> parts) {
      final more = parts.fold(0, (sum, paise) => sum + paise) - seen.totalPaise;
      return more <= 0
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                s.cameBack(formatPaise(more)),
                style: const TextStyle(color: Quiet.muted, fontSize: 14),
              ),
            );
    }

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
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PickChip<Category>(
              strings: s,
              name: s.category,
              options: [
                for (final category in Category.values)
                  if (categories.contains(category)) (category, s.categoryName(category)),
              ],
              value: _category,
              onChanged: (picked) => setState(() => _category = picked),
            ),
            PickChip<String>(
              strings: s,
              name: s.paidViaLabel,
              options: paidViaOptions(s, ways),
              value: _paidVia,
              onChanged: (picked) => setState(() => _paidVia = picked),
            ),
            if (filtered)
              TextButton(
                onPressed: () => setState(() => _category = _paidVia = null),
                child: Text(s.resetFilters),
              ),
          ],
        ),
        const SizedBox(height: 4),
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
          // It answers about all of the spending.
          if (!filtered) ...[
            LinkPanel(
              icon: Icons.question_answer_outlined,
              title: s.askMoney,
              detail: s.askMoneyDetail,
              color: Quiet.mint,
              ink: Quiet.forest,
              onTap: _askMoney,
            ),
            const SizedBox(height: 10),
          ],
          if (_paidVia == null && seen.byApp.isNotEmpty)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Heading(s.byApp),
                  SpendingRing([
                    for (final (:name, :paise, :items) in seen.byApp)
                      part(paidViaIn(s, name), paise, items, wayColors[name]!),
                  ]),
                  ?cameBack(seen.byApp.map((slice) => slice.paise)),
                  if (seen.byApp.any((slice) => slice.name == PaymentPlatform.unknown.label))
                    Text(s.nameTheApp, style: const TextStyle(color: Quiet.muted, fontSize: 14)),
                ],
              ),
            ),
          if (_category == null)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Heading(s.byCategory),
                  if (seen.riser case final riser?)
                    Text(s.grewMost(s.categoryName(riser.category), formatPaise(riser.morePaise))),
                  SpendingRing([
                    for (final slice in seen.byCategory)
                      part(
                        s.categoryName(slice.category),
                        slice.paise,
                        slice.items,
                        categoryColor(slice.category),
                      ),
                  ]),
                  ?cameBack(seen.byCategory.map((slice) => slice.paise)),
                ],
              ),
            ),
          if (seen.places.isNotEmpty) ...[
            const SizedBox(height: 6),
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
