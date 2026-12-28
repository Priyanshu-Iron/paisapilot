import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../demo/voice_demo.dart';
import '../discovery/upi_discovery.dart';
import '../domain/calendar.dart';
import '../domain/money.dart';
import '../domain/opportunities.dart';
import '../domain/savings.dart';
import '../domain/week_plan.dart';
import 'entry_screen.dart';
import 'goal.dart';
import 'payments_screen.dart';
import 'strategy_screen.dart';
import 'strings.dart';
import 'theme.dart';
import 'voice_screens.dart';
import 'week_page.dart';
import 'widgets.dart';

/// One change for one week: find something worth a look, try it, and see how the week compares.
///
/// Three amounts are kept apart. What a change might come to is a replay of earlier weeks, what
/// did happen is this week beside them, and what was put aside is only what the person typed.
class SaveScreen extends StatelessWidget {
  const SaveScreen({
    required this.controller,
    this.discovery,
    this.onAddFile,
    this.voice,
    super.key,
  });
  final LedgerController controller;
  final UpiDiscovery? discovery;
  final VoiceDemo? voice;

  /// Null where no statement can be added.
  final VoidCallback? onAddFile;

  @override
  Widget build(BuildContext context) {
    final data = controller.data;
    return Speech(
      Strings.english,
      child: ScreenBody(
        children: [
          Text('Save', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 14),
          GoalPanel(controller: controller),
          if (data.plan case final cap?) _OldCap(controller, cap),
          if (data.weekPlan case final plan?)
            _Week(controller, plan, discovery)
          else
            _Ideas(controller, discovery, onAddFile),
          const SizedBox(height: 10),
          LinkPanel(
            icon: Icons.lightbulb_outline,
            title: 'Ways to spend less',
            detail: 'Pick a general situation and get two or three steps to try.',
            color: Quiet.sage,
            ink: Quiet.ink,
            onTap: () => openClear(context, StrategyScreen(controller: controller)),
          ),
          if (voice case final voice?)
            LinkPanel(
              icon: Icons.volume_up_outlined,
              title: 'Hear a café example',
              detail: 'Made up, and read aloud in English or Hindi.',
              color: Quiet.sage,
              ink: Quiet.ink,
              onTap: () => openClear(context, EstimateAloudScreen(voice: voice)),
            ),
        ],
      ),
    );
  }
}

String times(int count) => count == 1 ? '1 time' : '$count times';

/// Such as 2–8 Nov.
String datesText(IstDay first, IstDay last) => first.month == last.month
    ? '${first.day}–${last.shortDate}'
    : '${first.shortDate} – ${last.shortDate}';

/// What a change might come to in a week.
String lessText(({int low, int middle}) range) => range.middle == 0
    ? 'less than ₹10'
    : range.low == 0
    ? 'up to about ${formatPaise(range.middle)} less'
    : range.low == range.middle
    ? 'about ${formatPaise(range.low)} less'
    : 'about ${formatPaise(range.low)}–${formatPaise(range.middle)} less';

/// What a habit or a plan is about.
String habitName(Habit habit) =>
    habit.place ?? '${habit.category.label} at ${habit.places.length} places';

String _planName(WeekPlan plan) => plan.place ?? '${plan.category.label} at several places';

void openPayments(
  BuildContext context,
  LedgerController controller,
  UpiDiscovery? discovery,
  String title,
  List<String> ids,
) => openClear(
  context,
  PaymentsScreen(controller: controller, discovery: discovery, title: title, ids: ids),
);

/// Saves a change and offers to take it back, or says that it couldn't be saved.
Future<void> _save(
  BuildContext context,
  LedgerController controller,
  Future<void> Function() change,
  String message,
) async {
  // What was tapped may be gone once the change is in.
  final page = Navigator.of(context).context;
  try {
    await change();
  } on Object {
    if (page.mounted) showMessage(page, Strings.of(controller.data.language).saveFailed);
    return;
  }
  if (page.mounted) showUndo(page, message, controller);
}

class _Ideas extends StatelessWidget {
  const _Ideas(this.controller, this.discovery, this.onAddFile);
  final LedgerController controller;
  final UpiDiscovery? discovery;
  final VoidCallback? onAddFile;

  @override
  Widget build(BuildContext context) {
    final found = controller.opportunities;
    final text = Theme.of(context).textTheme;
    return ReadInOrder(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (found.usableWeeks < fewestWeeks)
            _TooFewWeeks(found.usableWeeks, onAddFile)
          else ...[
            Semantics(
              container: true,
              header: true,
              child: Text('Worth a look', style: text.titleMedium),
            ),
            Text(
              'From ${datesText(found.from, found.to)}. Worked out on this device.',
              style: const TextStyle(color: Quiet.muted),
            ),
            const SizedBox(height: 10),
            if (found.waiting.isNotEmpty)
              LinkPanel(
                icon: Icons.error_outline,
                title: found.waiting.length == 1
                    ? '1 payment isn’t counted yet'
                    : '${found.waiting.length} payments aren’t counted yet',
                detail: 'Waiting for you in Review.',
                color: Quiet.amber,
                ink: Quiet.amberInk,
                onTap: () => openPayments(context, controller, discovery, 'Review', found.waiting),
              ),
            if (found.sortFirst)
              LinkPanel(
                icon: Icons.label_outline,
                title:
                    '${formatPaise(found.unsorted.paise)} at '
                    '${found.unsortedPlaces == 1 ? '1 place' : '${found.unsortedPlaces} places'} has '
                    'no category',
                detail: found.unsortedPlaces > 3
                    ? 'Sort the top 3 to see more here.'
                    : 'Sort it to see more here.',
                color: Quiet.amber,
                ink: Quiet.amberInk,
                onTap: () =>
                    openPayments(context, controller, discovery, 'No category', found.sortNext),
              ),
            for (final (i, idea) in found.ideas.indexed)
              _IdeaCard(controller, discovery, idea, found, isFirst: i == 0),
            if (found.ideas.isEmpty)
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Nothing to suggest', style: text.titleMedium),
                    const Text(
                      'Nothing repeats enough in these weeks for one fewer to make a difference.',
                    ),
                  ],
                ),
              ),
          ],
          _NotSuggested(controller, discovery, found),
        ],
      ),
    );
  }
}

class _TooFewWeeks extends StatelessWidget {
  const _TooFewWeeks(this.usable, this.onAddFile);
  final int usable;
  final VoidCallback? onAddFile;

  @override
  Widget build(BuildContext context) => Panel(
    child: ReadInOrder(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Not enough weeks yet', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'This compares whole weeks, and needs $fewestWeeks with payments in them. You have '
            '${usable == 0 ? 'none' : usable} of the last $weeksCompared.',
          ),
          if (onAddFile != null) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onAddFile,
              icon: const Icon(Icons.upload_file_outlined),
              label: const Text('Add last month’s statement'),
            ),
          ],
        ],
      ),
    ),
  );
}

class _IdeaCard extends StatelessWidget {
  const _IdeaCard(this.controller, this.discovery, this.idea, this.found, {required this.isFirst});
  final LedgerController controller;
  final UpiDiscovery? discovery;
  final Idea idea;
  final Opportunities found;
  final bool isFirst;

  Future<void> _leave(BuildContext context) {
    final habit = idea.habit;
    return _save(
      context,
      controller,
      () => switch (habit.place) {
        final place? => controller.keepPlace(place, on: true),
        null => controller.leaveAlone(habit.category, on: true),
      },
      '${habit.place ?? habit.category.label} won’t be suggested. It still counts as spending.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final habit = idea.habit;
    final weekend = habit.weekendTimes * 3 >= habit.times * 2;
    final aim = habit.usual - 1;
    void tryIt() => openClear(context, WeekPage(controller: controller, habit: habit));
    const again = Text('Try this for a week');

    return Panel(
      child: ReadInOrder(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              container: true,
              header: true,
              child: Text(habitName(habit), style: Theme.of(context).textTheme.titleMedium),
            ),
            if (idea.checkFirst case final id?) ...[
              const SizedBox(height: 4),
              const Text('Check first', style: TextStyle(fontWeight: FontWeight.w700)),
              const Text(
                'A refund or a second record is waiting in Review. It could change what this cost, so '
                'there’s no amount yet.',
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => openEntry(context, controller, id, discovery: discovery),
                child: const Text('Check it'),
              ),
            ] else ...[
              Text(
                '${times(habit.times)} in ${found.usableWeeks} weeks · ${formatPaise(habit.paise)}'
                '${controller.hasRefund(habit) ? ' after refunds' : ''}',
              ),
              Text(
                'Usually ${habit.usual} times a week.'
                '${weekend ? ' ${habit.weekendTimes} of ${habit.times} were Friday to Sunday.' : ''}',
              ),
              const SizedBox(height: 10),
              Text(
                'One fewer a week: ${lessText(habit.range(aim))}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              Text(
                'If you’d done this in ${found.usableWeeks == weeksCompared ? 'the last' : 'those'} '
                '${found.usableWeeks} weeks',
                style: const TextStyle(color: Quiet.muted),
              ),
              const SizedBox(height: 12),
              if (isFirst)
                FilledButton(onPressed: tryIt, child: again)
              else
                OutlinedButton(onPressed: tryIt, child: again),
              const SizedBox(height: 4),
              Ends(
                children: [
                  TextButton(
                    onPressed: () =>
                        openPayments(context, controller, discovery, habitName(habit), habit.ids),
                    child: Text('See the ${habit.ids.length} payments'),
                  ),
                  TextButton(
                    onPressed: () => _leave(context),
                    child: Text(
                      habit.place == null
                          ? 'Leave ${habit.category.label} alone'
                          : 'Leave this alone',
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Where the rest of the money went, and why it isn't above.
class _NotSuggested extends StatelessWidget {
  const _NotSuggested(this.controller, this.discovery, this.found);
  final LedgerController controller;
  final UpiDiscovery? discovery;
  final Opportunities found;

  @override
  Widget build(BuildContext context) {
    final data = controller.data;
    Spending sum(Iterable<Habit> habits) =>
        (paise: habits.fold(0, (sum, h) => sum + h.paise), ids: [for (final h in habits) ...h.ids]);
    final parts = <String, (Spending, String?)>{
      'Bills and essentials': (found.essentials, null),
      'Small habits': (sum(found.small), [for (final h in found.small) habitName(h)].join(', ')),
      'Other habits': (sum(found.more), [for (final h in found.more) habitName(h)].join(', ')),
      'One-offs': (found.oneOffs, null),
      'Bought too seldom to say': (found.rare, null),
      'Left alone': (found.leftAlone, null),
      'No category': (found.unsorted, null),
    };
    return ExpansionTile(
      title: const Text('Not suggested'),
      tilePadding: EdgeInsets.zero,
      shape: const Border(),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(key: name, value: (part, about)) in parts.entries)
          if (part.ids.isNotEmpty)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('$name · ${formatPaise(part.paise)}'),
              subtitle: about == null ? null : Text(about),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openPayments(context, controller, discovery, name, part.ids),
            ),
        const Text('Transfers aren’t spending, and money back is already taken off.'),
        if (data.leaveAlone.isNotEmpty || data.keepPlaces.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text('You left these alone:', style: TextStyle(fontWeight: FontWeight.w600)),
          Wrap(
            spacing: 8,
            children: [
              for (final category in data.leaveAlone)
                InputChip(
                  label: Text(category.label),
                  deleteButtonTooltipMessage: 'Include ${category.label} again',
                  onDeleted: () => _save(
                    context,
                    controller,
                    () => controller.leaveAlone(category, on: false),
                    '${category.label} can be suggested again.',
                  ),
                ),
              for (final place in data.keepPlaces)
                InputChip(
                  label: Text(place),
                  deleteButtonTooltipMessage: 'Include $place again',
                  onDeleted: () => _save(
                    context,
                    controller,
                    () => controller.keepPlace(place, on: false),
                    '$place can be suggested again.',
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        for (final category in optional)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Look at ${category.label} too'),
            value: data.alsoIn.contains(category),
            onChanged: (on) => _save(
              context,
              controller,
              () => controller.lookIn(category, on: on),
              on ? '${category.label} is looked at too.' : '${category.label} is left out again.',
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// The week being tried, or its review once it is over.
class _Week extends StatelessWidget {
  const _Week(this.controller, this.plan, this.discovery);
  final LedgerController controller;
  final WeekPlan plan;
  final UpiDiscovery? discovery;

  Future<void> _set(BuildContext context, WeekPlan? next, String message) =>
      _save(context, controller, () => controller.setWeekPlan(next), message);

  @override
  Widget build(BuildContext context) {
    final check = WeekCheck.of(plan, controller.ledger, now: controller.clock());
    final running = check.outcome is Running;
    final name = _planName(plan);
    return Panel(
      color: Quiet.mint,
      child: ReadInOrder(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              container: true,
              header: true,
              child: Text(
                running
                    ? '$name · day ${check.day} of 7'
                    : '$name, ${datesText(plan.start, plan.last)}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 4),
            if (running)
              Text(
                '${times(check.week.times)} so far, ${formatPaise(check.week.paise)}. You chose '
                '${plan.aim} this week.',
              )
            else
              Text(
                '${times(check.week.times)}, ${formatPaise(check.week.paise)}. You chose '
                '${plan.aim}.',
              ),
            if (running)
              Wrap(
                children: [
                  if (check.week.ids.isNotEmpty) _payments(context, check),
                  TextButton(
                    onPressed: () => changeAim(context, controller, plan),
                    child: const Text('Change'),
                  ),
                  TextButton(
                    onPressed: () => _set(context, null, 'Stopped.'),
                    child: const Text('Stop'),
                  ),
                ],
              )
            else
              ..._review(context, check),
          ],
        ),
      ),
    );
  }

  Widget _payments(BuildContext context, WeekCheck check) => TextButton(
    onPressed: () => openPayments(context, controller, discovery, _planName(plan), check.week.ids),
    child: const Text('See payments'),
  );

  List<Widget> _review(BuildContext context, WeekCheck check) {
    if (check.outcome is Unanswered) {
      Widget answer(String label, WeekAnswer answer) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: OutlinedButton(
          onPressed: () => _set(context, plan.answered(answer), 'Answer saved.'),
          child: Text(label),
        ),
      );
      return [
        const SizedBox(height: 10),
        const Text(
          'Was this a normal week, with everything recorded?',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        answer('Yes', WeekAnswer.normal),
        answer('Something’s missing', WeekAnswer.missing),
        answer('Not a normal week', WeekAnswer.unusual),
      ];
    }
    final goal = controller.data.goal;
    final again = plan.again(IstDay.of(controller.clock()));
    return [
      if (check.week.ids.isNotEmpty)
        Align(alignment: AlignmentDirectional.centerStart, child: _payments(context, check)),
      const SizedBox(height: 6),
      ..._result(context, check),
      const SizedBox(height: 12),
      if (check.outcome is Less) ...[
        const Text('This money is still wherever you keep it.'),
        const SizedBox(height: 8),
        if (goal != null) ...[
          OutlinedButton(
            onPressed: () => editGoal(context, controller),
            child: Text('I moved some to ${goal.name}'),
          ),
          const SizedBox(height: 10),
        ],
      ],
      if (again != null)
        FilledButton(
          onPressed: () => _set(context, again, 'Started again from today.'),
          child: const Text('Same again'),
        ),
      Wrap(
        children: [
          TextButton(
            onPressed: () => _set(context, null, 'Done.'),
            child: const Text('Done with this'),
          ),
          TextButton(
            onPressed: () => _set(context, plan.answered(null), 'Answer cleared.'),
            child: const Text('Change my answer'),
          ),
        ],
      ),
    ];
  }

  List<Widget> _result(BuildContext context, WeekCheck check) {
    final amounts = [for (final w in check.before) w.paise]..sort();
    Widget lead(String text) => Semantics(
      container: true,
      header: true,
      liveRegion: true,
      child: Text(text, style: Theme.of(context).textTheme.headlineMedium),
    );
    Widget fix(String text, List<String> ids) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(text),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => openPayments(context, controller, discovery, 'Check these', ids),
          child: const Text('Check it'),
        ),
      ],
    );
    final compared = [
      Text(
        'The ${amounts.length} weeks compared came to '
        '${amounts.isEmpty
            ? ''
            : amounts.first == amounts.last
            ? '${formatPaise(amounts.first)} each'
            : '${formatPaise(amounts.first)} to ${formatPaise(amounts.last)}'}.',
      ),
      const Text('This can’t show why it changed.'),
    ];
    final (name, kind) = (_planName(plan), plan.category.label);
    return switch (check.outcome) {
      Less(:final paise, :final placePaise, :final categoryPaise) => [
        lead('${formatPaise(paise)} less than usual'),
        const SizedBox(height: 4),
        if (categoryPaise < placePaise)
          Text(
            '$name was ${formatPaise(placePaise)} below its lowest week. All $kind was '
            '${formatPaise(categoryPaise)} below its lowest, so this uses the smaller amount.',
          ),
        ...compared,
      ],
      OnlyMoved() => [
        lead('Less at ${plan.place ?? 'those places'}, but $kind overall wasn’t below your usual'),
        const SizedBox(height: 4),
        ...compared,
      ],
      Within() => [lead('Within your usual range'), const SizedBox(height: 4), ...compared],
      More(:final paise) => [
        lead('${formatPaise(paise)} more than your highest of those weeks'),
        const SizedBox(height: 4),
        ...compared,
      ],
      NotCompared(:final why, :final ids) => switch (why) {
        WhyNot.answer => [
          Text(
            plan.answer == WeekAnswer.missing
                ? 'You said something’s missing, so nothing is compared. Add it, then change your '
                      'answer.'
                : 'You said it wasn’t a normal week, so nothing is compared.',
          ),
        ],
        WhyNot.nothing => [
          const Text('Nothing at all was recorded that week, so nothing is compared.'),
        ],
        WhyNot.weeks => [
          const Text(
            'Fewer than $fewestWeeks of the earlier weeks have payments in them, so nothing is '
            'compared.',
          ),
        ],
        WhyNot.waiting => [
          fix(
            '${ids.length == 1 ? '1 payment still needs' : '${ids.length} payments still need'} an '
            'answer or hasn’t gone through. It could belong to one of these weeks, so nothing is '
            'compared yet.',
            ids,
          ),
        ],
        WhyNot.unsorted => [
          fix(
            'Some spending that week has no category. It’s as much as the drop, so the money may '
            'have gone there. Nothing is compared until it’s sorted.',
            ids,
          ),
        ],
      },
      Running() || Unanswered() => const [],
    };
  }
}

/// A monthly cap from before weekly plans. Shown until the person clears it.
class _OldCap extends StatelessWidget {
  const _OldCap(this.controller, this.cap);
  final LedgerController controller;
  final SavingsPlan cap;

  @override
  Widget build(BuildContext context) {
    final check = checkPlan(cap, controller.ledger, now: controller.clock());
    return Panel(
      color: Quiet.sage,
      child: ReadInOrder(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your ${cap.month.label} cap for ${cap.merchant}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            if (check != null)
              Text(
                '${check.visits == 1 ? '1 visit' : '${check.visits} visits'} recorded, '
                '${formatPaise(check.totalPaise)} in total.',
              ),
            const Text(
              'Save now tries one change for a week instead. A cap on each visit could be kept while '
              'the total went up.',
            ),
            TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () => _save(context, controller, controller.endPlan, 'Cleared.'),
              child: const Text('Clear it'),
            ),
          ],
        ),
      ),
    );
  }
}
