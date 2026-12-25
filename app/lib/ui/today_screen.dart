import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/device_capture.dart';
import '../domain/calendar.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import '../domain/savings.dart';
import 'add_expense_sheet.dart';
import 'capture_settings.dart';
import 'entry_screen.dart';
import 'review_screen.dart';
import 'settings_screen.dart';
import 'theme.dart';
import 'widgets.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({required this.controller, required this.openTab, this.capture, super.key});
  final LedgerController controller;
  final DeviceCapture? capture;
  final void Function(int tab) openTab;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  var _month = false;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final ledger = controller.ledger;
    final now = controller.clock();
    final period = _month ? Period.month(now) : Period.week(now);
    final review = ledger.needsReview;
    final recent = ledger.all
        .where((r) => r.contributionPaise != 0 && r.review == null)
        .toList()
        .reversed
        .take(3);
    final idea = suggestWhatIfs(ledger, now: now).firstOrNull;

    return ScreenBody(
      children: [
        Row(
          children: [
            Expanded(child: Text('Today', style: Theme.of(context).textTheme.headlineMedium)),
            IconButton(
              tooltip: 'Settings',
              icon: const Icon(Icons.tune),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SettingsScreen(controller: controller, capture: widget.capture),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _SpendCard(
          summary: ledger.summary(period),
          period: period,
          month: _month,
          onPeriod: (month) => setState(() => _month = month),
        ),
        if (widget.capture case final capture?)
          ListenableBuilder(
            listenable: capture,
            builder: (context, _) {
              final status = capture.status;
              final lines = [
                ?status?.saveWarning,
                if (status != null &&
                    status.chosen.isNotEmpty &&
                    (status.paused || !status.access || !status.connected))
                  'Payment alerts are off. Add missed payments by hand.',
                ...CaptureSettings.coverage(controller, status),
              ];
              if (lines.isEmpty) return const SizedBox.shrink();
              return Panel(child: Text(lines.join('\n')));
            },
          ),
        if (review.isNotEmpty)
          LinkPanel(
            icon: Icons.error_outline,
            title: 'Check ${review.length} ${review.length == 1 ? 'entry' : 'entries'}',
            detail:
                '${review.first.entry.merchant}, ${formatPaise(review.first.entry.amountPaise)}: '
                '${reviewDetail(review.first)}',
            color: Quiet.amber,
            ink: Quiet.amberInk,
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => ReviewScreen(controller: controller))),
          ),
        if (idea != null)
          LinkPanel(
            icon: Icons.savings_outlined,
            title: '${formatPaise(idea.projectedPaise)} potential savings',
            detail:
                '${formatPaise(idea.lessPerVisitPaise)} less on ${idea.visits} visits to '
                '${idea.merchant} next month',
            color: Quiet.mint,
            ink: Quiet.forest,
            onTap: () => widget.openTab(2),
          ),
        FilledButton.icon(
          onPressed: () => showAddExpense(context, controller),
          icon: const Icon(Icons.add),
          label: const Text('Add expense'),
        ),
        const SizedBox(height: 20),
        if (ledger.all.isEmpty)
          const Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('No expenses recorded yet', style: TextStyle(fontWeight: FontWeight.w600)),
                SizedBox(height: 4),
                Text('Add one to see your week. It stays on this phone.'),
              ],
            ),
          )
        else ...[
          Ends(
            children: [
              Text('Recent transactions', style: Theme.of(context).textTheme.titleMedium),
              TextButton(onPressed: () => widget.openTab(1), child: const Text('View all')),
            ],
          ),
          for (final r in recent)
            EntryRow(
              item: r,
              showDate: true,
              onTap: () => openEntry(context, controller, r.entry.id),
            ),
        ],
      ],
    );
  }
}

class _SpendCard extends StatelessWidget {
  const _SpendCard({
    required this.summary,
    required this.period,
    required this.month,
    required this.onPeriod,
  });

  final Summary summary;
  final Period period;
  final bool month;
  final void Function(bool month) onPeriod;

  @override
  Widget build(BuildContext context) {
    final categories = summary.byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    // Proportions only make sense when every part is spending.
    final showBar = categories.isNotEmpty && categories.every((c) => c.value > 0);
    Color colour(int i) => Quiet.bars[i % Quiet.bars.length];

    return Panel(
      color: Quiet.forest,
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Quiet.onForest),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Ends(
              children: [
                const Text('Recorded spend', style: TextStyle(fontSize: 16)),
                Wrap(
                  children: [
                    _PeriodButton('Week', selected: !month, onTap: () => onPeriod(false)),
                    _PeriodButton('Month', selected: month, onTap: () => onPeriod(true)),
                  ],
                ),
              ],
            ),
            Text(
              formatPaise(summary.netPaise),
              style: amountStyle.copyWith(fontSize: 46, height: 1.25, color: Colors.white),
            ),
            Text(
              [
                period.label,
                if (summary.refundPaise > 0) 'After ${formatPaise(summary.refundPaise)} refund',
              ].join(' · '),
            ),
            if (showBar) ...[
              const SizedBox(height: 16),
              ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Row(
                    children: [
                      for (final (i, c) in categories.indexed)
                        Expanded(
                          flex: c.value,
                          child: Container(
                            height: 10,
                            margin: EdgeInsets.only(left: i == 0 ? 0 : 3),
                            color: colour(i),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
            if (categories.isNotEmpty) const SizedBox(height: 12),
            Wrap(
              spacing: 22,
              runSpacing: 10,
              children: [
                for (final (i, c) in categories.indexed)
                  MergeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                color: colour(i),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            Flexible(child: Text(c.key.label)),
                          ],
                        ),
                        Text(
                          formatPaise(c.value),
                          style: amountStyle.copyWith(fontSize: 17, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PeriodButton extends StatelessWidget {
  const _PeriodButton(this.label, {required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        backgroundColor: selected ? Colors.white : Colors.transparent,
        foregroundColor: selected ? Quiet.ink : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Text(label),
    ),
  );
}
