import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../demo/voice_demo.dart';
import '../domain/calendar.dart';
import '../domain/money.dart';
import '../domain/savings.dart';
import 'goal.dart';
import 'strategy_screen.dart';
import 'theme.dart';
import 'voice_screens.dart';
import 'widgets.dart';

const _step = 1000;
const _mostVisits = 60;

class SaveScreen extends StatefulWidget {
  const SaveScreen({required this.controller, this.voice, super.key});
  final LedgerController controller;

  /// Set only in the browser demo.
  final VoiceDemo? voice;

  @override
  State<SaveScreen> createState() => _SaveScreenState();
}

class _SaveScreenState extends State<SaveScreen> {
  /// Unsaved changes. Until there are some, the screen follows the plan or best suggestion.
  SavingsPlan? _draft;

  void _edit(SavingsPlan next) => setState(() => _draft = next);

  Future<void> _end(String message) async {
    await widget.controller.endPlan();
    if (!mounted) return;
    setState(() => _draft = null);
    showMessage(context, message);
  }

  Future<void> _tryOwnNumbers() async {
    final month = Period.month(widget.controller.clock()).next;
    final plan = await showModalBottomSheet<SavingsPlan>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Quiet.canvas,
      builder: (_) => _WhatIfSheet(month: month),
    );
    if (plan != null && mounted) _edit(plan);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final now = controller.clock();
    final text = Theme.of(context).textTheme;
    final stored = controller.data.plan;
    final ended = stored != null && stored.hasEnded(now) ? stored : null;
    final saved = ended == null ? stored : null;
    final outlook = savingsOutlook(controller.ledger, now: now);
    final plan = _draft ?? saved ?? outlook.ideas.firstOrNull;
    final others = outlook.ideas.where((i) => i.merchant != plan?.merchant).take(3);

    return ScreenBody(
      children: [
        Text('Save', style: text.headlineMedium),
        const SizedBox(height: 14),
        GoalPanel(controller: controller),
        if (ended != null)
          Panel(
            color: Quiet.sage,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your ${ended.month.label} plan for ${ended.merchant} has ended. We don’t '
                  'measure what it saved.',
                ),
                if (checkPlan(ended, controller.ledger, now: now) case final check?) ...[
                  const SizedBox(height: 8),
                  _Check(ended, check, isOver: true),
                ],
                TextButton(onPressed: () => _end('Cleared.'), child: const Text('Clear it')),
              ],
            ),
          ),
        if (saved != null)
          if (checkPlan(saved, controller.ledger, now: now) case final check?)
            Panel(color: Quiet.mint, child: _Check(saved, check, isOver: false)),
        if (plan == null)
          _NotEnough(outlook)
        else
          ..._planned(plan, isSaved: saved != null && _draft == null, replaces: saved != null),
        const SizedBox(height: 10),
        OutlinedButton(onPressed: _tryOwnNumbers, child: const Text('Try your own numbers')),
        const SizedBox(height: 14),
        LinkPanel(
          icon: Icons.lightbulb_outline,
          title: 'Ways to spend less',
          detail: 'Pick a general situation and get two or three steps to try.',
          color: Quiet.sage,
          ink: Quiet.ink,
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => StrategyScreen(controller: controller))),
        ),
        if (widget.voice case final voice?)
          LinkPanel(
            icon: Icons.volume_up_outlined,
            title: 'Hear how an estimate works',
            detail: 'A made-up example, read aloud in English or Hindi.',
            color: Quiet.sage,
            ink: Quiet.ink,
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => EstimateAloudScreen(voice: voice))),
          ),
        if (others.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Other changes to try', style: text.titleMedium),
          const SizedBox(height: 8),
          for (final idea in others)
            LinkPanel(
              icon: Icons.savings_outlined,
              title: idea.merchant,
              detail:
                  '${formatPaise(idea.projectedPaise)} if you spend '
                  '${formatPaise(idea.lessPerVisitPaise)} less on ${idea.visits} visits, as many '
                  'as in the last $evidenceDays days',
              color: Quiet.mint,
              ink: Quiet.forest,
              onTap: () => _edit(idea),
            ),
        ],
        if (plan != null && outlook.building.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Not enough history for a cap', style: text.titleMedium),
          const SizedBox(height: 4),
          _Building(outlook),
        ],
      ],
    );
  }

  List<Widget> _planned(SavingsPlan plan, {required bool isSaved, required bool replaces}) {
    final text = Theme.of(context).textTheme;
    final goal = widget.controller.data.goal;
    final guessed = plan.basis == PlanBasis.unconfirmed;
    final months = goal == null || guessed
        ? null
        : goal.isReached
        ? null
        : monthsToGoal(targetPaise: goal.leftPaise, monthlyPaise: plan.projectedPaise);

    return [
      if (guessed)
        Panel(
          color: Quiet.amber,
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Quiet.amberInk),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Check this plan', style: text.titleMedium!.copyWith(color: Quiet.amberInk)),
                const Text(
                  'An older version guessed how often you’d go, so we don’t show an estimate. Set '
                  'the visits yourself to see one.',
                ),
              ],
            ),
          ),
        )
      else
        _Estimate(plan),
      Text(
        plan.basis == PlanBasis.recorded || plan.observedVisits > 0
            ? 'Your visits to ${plan.merchant}'
            : plan.merchant,
        style: text.titleMedium,
      ),
      const SizedBox(height: 8),
      Panel(
        child: Column(
          children: [
            _Stepper(
              label: 'Current cost',
              value: formatPaise(plan.costPaise),
              onLess: plan.costPaise > _step
                  ? () => _edit(plan.copyWith(costPaise: plan.costPaise - _step))
                  : null,
              onMore: () => _edit(plan.copyWith(costPaise: plan.costPaise + _step)),
            ),
            const Divider(color: Quiet.border),
            _Stepper(
              label: 'Spending cap',
              value: formatPaise(plan.capPaise),
              onLess: plan.capPaise >= _step
                  ? () => _edit(plan.copyWith(capPaise: plan.capPaise - _step))
                  : null,
              onMore: () => _edit(plan.copyWith(capPaise: plan.capPaise + _step)),
            ),
            const Divider(color: Quiet.border),
            _Stepper(
              label: 'Planned visits',
              value: guessed ? '?' : '${plan.visits}',
              onLess: !guessed && plan.visits > 0
                  ? () => _edit(plan.copyWith(visits: plan.visits - 1))
                  : null,
              onMore: guessed
                  ? () => _edit(plan.copyWith(visits: 1))
                  : plan.visits < _mostVisits
                  ? () => _edit(plan.copyWith(visits: plan.visits + 1))
                  : null,
            ),
          ],
        ),
      ),
      if (!guessed) ...[
        Text(switch (plan.basis) {
          PlanBasis.recorded =>
            '${formatPaise(plan.costPaise)} is the average for ${plan.merchant} on '
                '${plan.observedVisits} separate days in the $evidenceDays days '
                '${isSaved ? 'before you set this' : 'up to today'}, after refunds. The estimate '
                'assumes you go ${plan.visits} times again.',
          _ => 'This uses numbers you entered, not your history.',
        }),
        if (months != null) ...[
          const SizedBox(height: 6),
          Text(
            '${formatPaise(plan.projectedPaise)} a month would '
            '${goal!.asidePaise == 0 ? 'reach' : 'cover the remaining'} '
            '${formatPaise(goal.leftPaise)} in '
            '${months > 120
                ? 'more than 10 years'
                : months == 1
                ? '1 month'
                : '$months months'}, but only if you put it aside.',
          ),
        ],
        const SizedBox(height: 6),
        const Text('This is an estimate. Nothing has been saved yet.'),
      ],
      const SizedBox(height: 16),
      if (isSaved || guessed)
        OutlinedButton(onPressed: () => _end('Plan ended.'), child: const Text('End this plan'))
      else
        FilledButton(
          onPressed: plan.projectedPaise == 0
              ? null
              : () async {
                  await widget.controller.setPlan(plan);
                  if (!mounted) return;
                  setState(() => _draft = null);
                  showMessage(context, 'Plan set for ${plan.month.label}.');
                },
          child: Text(replaces ? 'Update plan' : 'Set this plan'),
        ),
    ];
  }
}

class _Estimate extends StatelessWidget {
  const _Estimate(this.plan);
  final SavingsPlan plan;

  @override
  Widget build(BuildContext context) => Panel(
    color: Quiet.forest,
    child: DefaultTextStyle.merge(
      style: const TextStyle(color: Quiet.onForest),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            plan.basis == PlanBasis.recorded
                ? 'Potential savings in ${plan.month.label}'
                : 'What if, in ${plan.month.label}',
            style: const TextStyle(fontSize: 16),
          ),
          Semantics(
            liveRegion: true,
            child: Text(
              formatPaise(plan.projectedPaise),
              style: amountStyle.copyWith(fontSize: 46, height: 1.25, color: Quiet.lime),
            ),
          ),
          Text(
            plan.lessPerVisitPaise == 0
                ? 'Your cap isn’t below the current cost, so there’s nothing to save yet.'
                : '${formatPaise(plan.lessPerVisitPaise)} less per visit × '
                      '${plan.visits} planned ${plan.visits == 1 ? 'visit' : 'visits'}',
          ),
        ],
      ),
    ),
  );
}

/// Sets a plan's own month beside what it started from, so that less than before still shows as
/// less when it is over the cap.
class _Check extends StatelessWidget {
  const _Check(this.plan, this.check, {required this.isOver});
  final SavingsPlan plan;
  final PlanCheck check;
  final bool isOver;

  String get _comparison {
    final (average, cost, cap) = (check.averagePaise, plan.costPaise, plan.capPaise);
    final before = 'the ${formatPaise(cost)} you started from';
    final change = average < cost
        ? '${formatPaise(cost - average)} less than $before'
        : average > cost
        ? '${formatPaise(average - cost)} more than $before'
        : 'the same as $before';
    final limit = average > cap
        ? '${average < cost ? 'though' : 'and'} ${formatPaise(average - cap)} over your '
              '${formatPaise(cap)} cap'
        : 'and within your ${formatPaise(cap)} cap';
    return 'The average was ${formatPaise(average)} a visit. That’s $change, $limit.';
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '${plan.merchant} in ${plan.month.label}${isOver ? '' : ' so far'}',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 4),
      Text(
        check.visits == 0
            ? 'No visits recorded.'
            : '${check.visits} ${check.visits == 1 ? 'visit' : 'visits'} recorded, '
                  '${plan.visits} planned.',
      ),
      if (check.visits > 0) Text(_comparison),
      if (check.oneOffs > 0)
        Text(
          check.oneOffs == 1
              ? '1 one-off purchase was left out.'
              : '${check.oneOffs} one-off purchases were left out.',
        ),
      const SizedBox(height: 4),
      const Text('This only compares recorded visits. It can’t show why they changed.'),
    ],
  );
}

/// Says what is missing instead of guessing a cap.
class _NotEnough extends StatelessWidget {
  const _NotEnough(this.outlook);
  final SavingsOutlook outlook;

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Not enough history yet', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        const Text(
          'We suggest a cap only for food, shopping or entertainment you’ve paid for at the same '
          'place on $minVisitDays separate days in the last $evidenceDays days.',
        ),
        const SizedBox(height: 8),
        _Building(outlook),
      ],
    ),
  );
}

class _Building extends StatelessWidget {
  const _Building(this.outlook);
  final SavingsOutlook outlook;

  @override
  Widget build(BuildContext context) {
    final oneOffs = outlook.oneOffs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final h in outlook.building.take(3))
          Text('${h.merchant}: ${h.days} ${h.days == 1 ? 'day' : 'days'} so far'),
        if (oneOffs > 0)
          Text(
            oneOffs == 1
                ? '1 one-off purchase was left out.'
                : '$oneOffs one-off purchases were left out.',
          ),
      ],
    );
  }
}

/// Every number here is typed by the person, so nothing is filled in for them.
class _WhatIfSheet extends StatefulWidget {
  const _WhatIfSheet({required this.month});
  final Period month;

  @override
  State<_WhatIfSheet> createState() => _WhatIfSheetState();
}

class _WhatIfSheetState extends State<_WhatIfSheet> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _cost = TextEditingController();
  final _cap = TextEditingController();
  final _visits = TextEditingController();

  @override
  void dispose() {
    for (final field in [_name, _cost, _cap, _visits]) {
      field.dispose();
    }
    super.dispose();
  }

  static int? _count(String? text) {
    final count = int.tryParse((text ?? '').trim());
    return count != null && count >= 1 && count <= _mostVisits ? count : null;
  }

  void _show() {
    if (!_form.currentState!.validate()) return;
    Navigator.of(context).pop(
      SavingsPlan(
        merchant: _name.text.trim().replaceAll(RegExp(r'\s+'), ' '),
        costPaise: parseRupees(_cost.text)!,
        capPaise: parseRupees(_cap.text)!,
        visits: _count(_visits.text)!,
        month: widget.month,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String? amount(String? text) =>
        parseRupees(text ?? '') == null ? 'Enter an amount like 250 or 99.50' : null;
    TextFormField field(
      TextEditingController controller,
      String label,
      String? Function(String?) check, {
      bool rupees = false,
      TextInputType? keys,
    }) => TextFormField(
      controller: controller,
      keyboardType: rupees ? const TextInputType.numberWithOptions(decimal: true) : keys,
      decoration: InputDecoration(
        labelText: label,
        prefixText: rupees ? '₹ ' : null,
        errorMaxLines: 3,
      ),
      validator: check,
    );

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 24, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Try your own numbers', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 6),
              Text('A what-if for ${widget.month.label}. It doesn’t use or change your ledger.'),
              const SizedBox(height: 16),
              field(
                _name,
                'What is it for?',
                (text) => (text ?? '').trim().isEmpty ? 'Enter a short name' : null,
              ),
              const SizedBox(height: 12),
              field(_cost, 'Cost each time', amount, rupees: true),
              const SizedBox(height: 12),
              field(_cap, 'Your cap each time', amount, rupees: true),
              const SizedBox(height: 12),
              field(
                _visits,
                'How many times that month?',
                (text) =>
                    _count(text) == null ? 'Enter a whole number from 1 to $_mostVisits' : null,
                keys: TextInputType.number,
              ),
              const SizedBox(height: 18),
              FilledButton(onPressed: _show, child: const Text('See the estimate')),
              const SizedBox(height: 8),
              TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.onLess,
    required this.onMore,
  });

  final String label;
  final String value;
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final name = label.toLowerCase();
    final (less, more) = name.endsWith('visits') ? ('Fewer', 'More') : ('Lower', 'Raise');
    return Ends(
      children: [
        Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(tooltip: '$less $name', onPressed: onLess, icon: const Icon(Icons.remove)),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 64),
              child: Text(
                value,
                textAlign: TextAlign.center,
                style: amountStyle.copyWith(fontSize: 17),
              ),
            ),
            IconButton(tooltip: '$more $name', onPressed: onMore, icon: const Icon(Icons.add)),
          ],
        ),
      ],
    );
  }
}
