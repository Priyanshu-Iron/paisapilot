import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../domain/money.dart';
import '../domain/savings.dart';
import 'goal.dart';
import 'theme.dart';
import 'widgets.dart';

const _step = 1000;

class SaveScreen extends StatefulWidget {
  const SaveScreen({required this.controller, super.key});
  final LedgerController controller;

  @override
  State<SaveScreen> createState() => _SaveScreenState();
}

class _SaveScreenState extends State<SaveScreen> {
  /// Unsaved changes. Until there are some, the screen follows the plan or best suggestion.
  SavingsPlan? _draft;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final saved = controller.data.plan;
    final ideas = suggestWhatIfs(controller.ledger, now: controller.clock());
    final plan = _draft ?? saved ?? ideas.firstOrNull;
    final text = Theme.of(context).textTheme;
    if (plan == null) {
      return ScreenBody(
        children: [
          Text('Save', style: text.headlineMedium),
          const SizedBox(height: 14),
          GoalPanel(controller: controller),
          const Panel(
            child: Text(
              'Record a few meals, outings or shopping trips and we’ll show what a small '
              'change could save next month.',
            ),
          ),
        ],
      );
    }
    void edit(SavingsPlan next) => setState(() => _draft = next);
    final isSaved = saved != null && _draft == null;
    final others = ideas.where((i) => i.merchant != plan.merchant).take(3);

    return ScreenBody(
      children: [
        Text('Save', style: text.headlineMedium),
        const SizedBox(height: 14),
        GoalPanel(controller: controller),
        Panel(
          color: Quiet.forest,
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Quiet.onForest),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Potential savings in ${plan.month.label}',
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
        ),
        Text('Your visits to ${plan.merchant}', style: text.titleMedium),
        const SizedBox(height: 8),
        Panel(
          child: Column(
            children: [
              _Stepper(
                label: 'Current cost',
                value: formatPaise(plan.costPaise),
                onLess: plan.costPaise > _step
                    ? () => edit(plan.copyWith(costPaise: plan.costPaise - _step))
                    : null,
                onMore: () => edit(plan.copyWith(costPaise: plan.costPaise + _step)),
              ),
              const Divider(color: Quiet.border),
              _Stepper(
                label: 'Spending cap',
                value: formatPaise(plan.capPaise),
                onLess: plan.capPaise >= _step
                    ? () => edit(plan.copyWith(capPaise: plan.capPaise - _step))
                    : null,
                onMore: () => edit(plan.copyWith(capPaise: plan.capPaise + _step)),
              ),
              const Divider(color: Quiet.border),
              _Stepper(
                label: 'Planned visits',
                value: '${plan.visits}',
                onLess: plan.visits > 0 ? () => edit(plan.copyWith(visits: plan.visits - 1)) : null,
                onMore: plan.visits < 60
                    ? () => edit(plan.copyWith(visits: plan.visits + 1))
                    : null,
              ),
            ],
          ),
        ),
        Text(
          'We found ${plan.observedVisits} recorded '
          '${plan.observedVisits == 1 ? 'visit' : 'visits'} in the last 30 days. Planned visits '
          'start at $assumedVisits as a guess, so set your own.',
        ),
        const SizedBox(height: 6),
        const Text('This is an estimate. Nothing has been saved yet.'),
        const SizedBox(height: 16),
        if (isSaved)
          OutlinedButton(
            onPressed: () async {
              await controller.endPlan();
              if (context.mounted) showMessage(context, 'Plan ended.');
            },
            child: const Text('End this plan'),
          )
        else
          FilledButton(
            onPressed: plan.projectedPaise == 0
                ? null
                : () async {
                    await controller.setPlan(plan);
                    if (!context.mounted) return;
                    setState(() => _draft = null);
                    showMessage(context, 'Plan set for ${plan.month.label}.');
                  },
            child: Text(saved == null ? 'Set this plan' : 'Update plan'),
          ),
        if (others.isNotEmpty) ...[
          const SizedBox(height: 26),
          Text('Other changes to try', style: text.titleMedium),
          const SizedBox(height: 8),
          for (final idea in others)
            LinkPanel(
              icon: Icons.savings_outlined,
              title: idea.merchant,
              detail:
                  '${formatPaise(idea.projectedPaise)} if you spend '
                  '${formatPaise(idea.lessPerVisitPaise)} less on ${idea.visits} visits',
              color: Quiet.mint,
              ink: Quiet.forest,
              onTap: () => edit(idea),
            ),
        ],
      ],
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
