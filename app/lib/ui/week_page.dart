import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../domain/calendar.dart';
import '../domain/money.dart';
import '../domain/opportunities.dart';
import '../domain/week_plan.dart';
import 'save_screen.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// Where the person says how many times, and which earlier weeks were normal ones.
class WeekPage extends StatefulWidget {
  const WeekPage({required this.controller, required this.habit, super.key});
  final LedgerController controller;
  final Habit habit;

  @override
  State<WeekPage> createState() => _WeekPageState();
}

class _WeekPageState extends State<WeekPage> with SavesChanges<WeekPage> {
  final _skipped = <int>{};

  /// Null until the person changes it.
  int? _aim;

  /// Whether midnight passed between the last look and the tap on Start.
  var _moved = false;
  late final AppLifecycleListener _resumed;

  @override
  void initState() {
    super.initState();
    _resumed = AppLifecycleListener(onResume: () => setState(() {}));
  }

  @override
  void dispose() {
    _resumed.dispose();
    super.dispose();
  }

  /// The same habit in the ledger as it is now, or null if it is no longer one.
  Habit? get _habit => [
    for (final (:habit, :checkFirst) in widget.controller.opportunities.ideas)
      if (checkFirst == null &&
          habit.place == widget.habit.place &&
          habit.category == widget.habit.category)
        habit,
  ].firstOrNull;

  Future<void> _start(WeekPlan plan) async {
    // The dates and the weeks beside them were for the day before.
    if (plan.start != IstDay.of(widget.controller.clock())) return setState(() => _moved = true);
    if (!await store(() => widget.controller.setWeekPlan(plan)) || !mounted) return;
    showUndo(
      context,
      'Started. Come back on ${plan.after.label} to see how it went.',
      widget.controller,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => Speech(
    Strings.english,
    child: guardSave(
      Scaffold(
        appBar: AppBar(title: Text(habitName(widget.habit))),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) {
              final habit = _habit;
              return habit == null
                  ? const ScreenBody(
                      children: [Text('Your payments changed, so this isn’t an idea any more.')],
                    )
                  : _page(context, habit);
            },
          ),
        ),
      ),
    ),
  );

  Widget _page(BuildContext context, Habit all) {
    final controller = widget.controller;
    final text = Theme.of(context).textTheme;
    final habit = all.without(_skipped);
    final today = IstDay.of(controller.clock());
    final most = habit.usual - 1;
    final chosen = _aim ?? most;
    final aim = chosen > most ? most : chosen;
    // Without the skipped weeks there may be no time to spare.
    final plan = aim < 1 ? null : WeekPlan.of(habit, controller.ledger, start: today, aim: aim);
    final already = plan == null
        ? 0
        : WeekCheck.of(plan, controller.ledger, now: controller.clock()).week.times;
    final counted = habit.weeks.where((w) => w.usable).length;

    return ActionPage(
      action: [
        if (_moved) const SaveFailed('It’s a new day, so the dates moved. Check them, then start.'),
        if (saveFailed) SaveFailed(Strings.of(controller.data.language).saveFailed),
        FilledButton(
          onPressed: plan == null ? null : () => _start(plan),
          child: const Text('Start this week'),
        ),
        const SizedBox(height: 8),
        const Text('This is an estimate. Nothing has been saved yet.', textAlign: TextAlign.center),
      ],
      children: [
        Text(datesText(today, today.addDays(6)), style: text.titleMedium),
        if (already > 0) Text('Today already has ${times(already)}, and it counts.'),
        const SizedBox(height: 14),
        Panel(
          child: ReadInOrder(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('How many times this week?', style: text.titleMedium),
                TimesStepper(
                  value: aim < 1 ? 1 : aim,
                  most: most,
                  onChanged: (next) => setState(() => _aim = next),
                ),
                if (plan == null)
                  Text(
                    'Without those weeks your usual is ${times(habit.usual)}, so there’s nothing '
                    'to leave out.',
                  )
                else
                  _Usual(habit.usual),
                if (plan != null) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      '${times(aim)} a week: ${lessText(habit.range(aim))}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Text('Compared with', style: text.titleMedium),
        const Text('Untick a week that wasn’t normal. At least $fewestWeeks are needed.'),
        for (final (i, week) in all.weeks.indexed)
          if (week.usable)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(datesText(week.start, week.start.addDays(6))),
              subtitle: Text('${formatPaise(week.paise)} · ${times(week.times.length)}'),
              value: !_skipped.contains(i),
              onChanged: !_skipped.contains(i) && counted <= fewestWeeks
                  ? null
                  : (on) => setState(() => on! ? _skipped.remove(i) : _skipped.add(i)),
            )
          else
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(datesText(week.start, week.start.addDays(6))),
              subtitle: const Text('Nothing recorded, so it isn’t compared'),
            ),
      ],
    );
  }
}

/// A number of times from 1 to [most].
class TimesStepper extends StatelessWidget {
  const TimesStepper({required this.value, required this.most, required this.onChanged, super.key});
  final int value;
  final int most;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        tooltip: 'Fewer times',
        onPressed: value > 1 ? () => onChanged(value - 1) : null,
        icon: const Icon(Icons.remove),
      ),
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 56),
        child: Semantics(
          liveRegion: true,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: amountStyle.copyWith(fontSize: 26),
          ),
        ),
      ),
      IconButton(
        tooltip: 'More times',
        onPressed: value < most ? () => onChanged(value + 1) : null,
        icon: const Icon(Icons.add),
      ),
    ],
  );
}

/// Lets the person choose another number for the week they are in.
Future<void> changeAim(BuildContext context, LedgerController controller, WeekPlan plan) async {
  final page = Navigator.of(context).context;
  final changed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Quiet.canvas,
    builder: (_) => Speech(Strings.english, child: _ChangeAim(controller, plan)),
  );
  if (changed == true && page.mounted) showUndo(page, 'Changed.', controller);
}

/// What the number above it is compared with, so it shouldn't look like small print.
class _Usual extends StatelessWidget {
  const _Usual(this.usual);
  final int usual;

  @override
  Widget build(BuildContext context) => Text(
    'Your usual is ${times(usual)} a week.',
    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
  );
}

class _ChangeAim extends StatefulWidget {
  const _ChangeAim(this.controller, this.plan);
  final LedgerController controller;
  final WeekPlan plan;

  @override
  State<_ChangeAim> createState() => _ChangeAimState();
}

class _ChangeAimState extends State<_ChangeAim> with SavesChanges<_ChangeAim> {
  late var _aim = widget.plan.aim;

  Future<void> _save() async {
    if (await store(() => widget.controller.setWeekPlan(widget.plan.aiming(_aim))) && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) => guardSave(
    SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('How many times this week?', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TimesStepper(
                value: _aim,
                most: widget.plan.usual - 1,
                onChanged: (next) => setState(() => _aim = next),
              ),
            ),
            _Usual(widget.plan.usual),
            const SizedBox(height: 16),
            if (saveFailed) SaveFailed(Strings.of(widget.controller.data.language).saveFailed),
            FilledButton(onPressed: _save, child: const Text('Save change')),
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          ],
        ),
      ),
    ),
  );
}
