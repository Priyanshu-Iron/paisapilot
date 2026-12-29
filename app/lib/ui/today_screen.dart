import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/ask_what_for.dart';
import '../capture/device_capture.dart';
import '../capture/evening_reminder.dart';
import '../capture/home_widgets.dart';
import '../capture/recap_tile.dart';
import '../capture/recorder.dart';
import '../capture/shared_intake.dart';
import '../demo/voice_demo.dart';
import '../discovery/upi_discovery.dart';
import '../domain/calendar.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import 'add_expense_sheet.dart';
import 'app.dart' show Tabs;
import 'brand.dart';
import 'capture_settings.dart';
import 'coverage_card.dart';
import 'entry_screen.dart';
import 'goal.dart';
import 'review_screen.dart';
import 'settings_screen.dart';
import 'strings.dart';
import 'theme.dart';
import 'total_screen.dart';
import 'voice_screens.dart';
import 'widgets.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({
    required this.controller,
    required this.openTab,
    this.capture,
    this.discovery,
    this.intake,
    this.openCapture,
    this.openMessage,
    this.openRecap,
    this.reminder,
    this.tile,
    this.ask,
    this.widgets,
    this.recap,
    this.voice,
    super.key,
  });
  final LedgerController controller;
  final DeviceCapture? capture;
  final UpiDiscovery? discovery;

  /// Set together with [openCapture].
  final SharedIntake? intake;
  final VoidCallback? openCapture;

  /// Null where messages can't be read.
  final VoidCallback? openMessage;

  /// Null where nothing can be recorded.
  final VoidCallback? openRecap;
  final EveningReminder? reminder;
  final RecapTile? tile;
  final AskWhatFor? ask;
  final HomeWidgets? widgets;
  final RecapTools? recap;

  /// Set only in the browser demo.
  final VoiceDemo? voice;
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
    final s = Strings.of(controller.data.language);
    void addExpense() => showAddExpense(context, controller, discovery: widget.discovery);

    final otherWays = [
      if (widget.openRecap case final open?)
        OutlinedButton.icon(
          onPressed: open,
          icon: const Icon(Icons.mic_none),
          label: Text(s.addVoice),
        ),
      if (widget.intake?.canPick ?? false)
        OutlinedButton.icon(
          onPressed: widget.intake!.pick,
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: Text(s.addScreenshot),
        ),
      if (widget.intake?.canChoose ?? false)
        OutlinedButton.icon(
          onPressed: widget.intake!.choose,
          icon: const Icon(Icons.upload_file_outlined),
          label: Text(s.addFile),
        ),
      if (widget.openMessage case final open?)
        OutlinedButton.icon(
          onPressed: open,
          icon: const Icon(Icons.sms_outlined),
          label: Text(s.addMessage),
        ),
    ];

    return ScreenBody(
      children: [
        Row(
          children: [
            const BrandMark(size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'PaisaPilot',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.2),
                    ),
                  ),
                  Semantics(
                    header: true,
                    child: Text(
                      '${s.today}, ${s.shortDate(IstDay.of(now))}',
                      style: const TextStyle(color: Quiet.muted, fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: s.settings,
              icon: const Icon(Icons.tune),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  settings: readOnlyPage,
                  builder: (_) => SettingsScreen(
                    controller: controller,
                    capture: widget.capture,
                    discovery: widget.discovery,
                    reminder: widget.reminder,
                    tile: widget.tile,
                    ask: widget.ask,
                    widgets: widget.widgets,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _SpendCard(
          strings: s,
          summary: ledger.summary(period),
          period: period,
          month: _month,
          onPeriod: (month) => setState(() => _month = month),
          onExplain: ledger.all.any((r) => period.contains(r.entry.at))
              ? () => openClear(
                  context,
                  TotalScreen(controller: controller, period: period, discovery: widget.discovery),
                )
              : null,
        ),
        if (widget.capture case final capture?)
          ListenableBuilder(
            listenable: capture,
            builder: (context, _) {
              final status = capture.status;
              final lines = [
                if (status != null) ?CaptureSettings.saveWarning(s, status),
                if (status != null &&
                    status.chosen.isNotEmpty &&
                    (status.paused || !status.access || !status.connected))
                  s.alertsNotRunning,
                ...CaptureSettings.coverage(controller, status),
              ];
              if (lines.isEmpty) return const SizedBox.shrink();
              return Panel(child: Text(lines.join('\n')));
            },
          ),
        if (widget.intake case final intake?)
          ListenableBuilder(
            listenable: intake.waiting,
            builder: (context, _) {
              final count = intake.waiting.files.length;
              if (count == 0) return const SizedBox.shrink();
              return LinkPanel(
                icon: Icons.photo_library_outlined,
                title: s.filesWaiting(count),
                detail: s.filesWaitingNote,
                color: Quiet.sage,
                ink: Quiet.ink,
                onTap: widget.openCapture!,
              );
            },
          ),
        if (review.isNotEmpty)
          LinkPanel(
            icon: Icons.error_outline,
            title: s.checkEntries(review.length),
            detail:
                '${review.first.entry.merchant}, ${formatPaise(review.first.entry.amountPaise)}: '
                '${reviewDetail(review.first, s)}',
            color: Quiet.amber,
            ink: Quiet.amberInk,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: readOnlyPage,
                builder: (_) => ReviewScreen(controller: controller, discovery: widget.discovery),
              ),
            ),
          ),
        if (ledger.all.isEmpty) ...[
          _FirstExpense(strings: s, onAdd: addExpense),
          for (final way in otherWays) ...[way, const SizedBox(height: 10)],
          GoalPanel(controller: controller),
        ] else ...[
          if (controller.data.goal != null || controller.data.invalidGoal != null)
            GoalPanel(controller: controller),
          FilledButton.icon(
            onPressed: addExpense,
            icon: const Icon(Icons.add),
            label: Text(s.addExpense),
          ),
          for (final way in otherWays) ...[const SizedBox(height: 10), way],
          if (widget.voice case final voice?) ...[
            const SizedBox(height: 14),
            LinkPanel(
              icon: Icons.graphic_eq,
              title: 'Try a spoken expense',
              detail: 'Turn a made-up recording into an expense you can edit.',
              color: Quiet.sage,
              ink: Quiet.ink,
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => SpokenExpenseScreen(voice: voice))),
            ),
          ],
          const SizedBox(height: 20),
          Ends(
            children: [
              Text(s.recent, style: Theme.of(context).textTheme.titleMedium),
              TextButton(
                onPressed: () => widget.openTab(Tabs.transactions),
                child: Text(s.viewAll),
              ),
            ],
          ),
          for (final r in recent)
            EntryRow(
              strings: s,
              item: r,
              showDate: true,
              onTap: () => openEntry(context, controller, r.entry.id, discovery: widget.discovery),
            ),
          const SizedBox(height: 10),
          CoverageCard(controller: controller, recap: widget.recap),
        ],
      ],
    );
  }
}

/// What an empty ledger shows instead of a list: one thing to do.
class _FirstExpense extends StatelessWidget {
  const _FirstExpense({required this.strings, required this.onAdd});
  final Strings strings;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Align(alignment: Alignment.centerLeft, child: IconTile(Icons.receipt_long_outlined)),
        const SizedBox(height: 14),
        Text(strings.emptyTitle, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(strings.emptyBody),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add),
          label: Text(strings.addExpense),
        ),
      ],
    ),
  );
}

class _SpendCard extends StatelessWidget {
  const _SpendCard({
    required this.strings,
    required this.summary,
    required this.period,
    required this.month,
    required this.onPeriod,
    required this.onExplain,
  });

  final Strings strings;
  final Summary summary;
  final Period period;
  final bool month;
  final void Function(bool month) onPeriod;

  /// Null while nothing is recorded in [period].
  final VoidCallback? onExplain;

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
                Text(strings.recordedSpend, style: const TextStyle(fontSize: 16)),
                Wrap(
                  children: [
                    _PeriodButton(strings.week, selected: !month, onTap: () => onPeriod(false)),
                    _PeriodButton(strings.month, selected: month, onTap: () => onPeriod(true)),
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
                strings.periodLabel(period),
                if (summary.refundPaise > 0) strings.afterRefund(formatPaise(summary.refundPaise)),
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
                            Flexible(child: Text(strings.categoryName(c.key))),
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
            if (onExplain != null) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: onExplain,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.zero,
                  alignment: Alignment.centerLeft,
                ),
                child: Text(
                  strings.howTotal,
                  style: const TextStyle(
                    decoration: TextDecoration.underline,
                    decorationColor: Colors.white,
                  ),
                ),
              ),
            ],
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
