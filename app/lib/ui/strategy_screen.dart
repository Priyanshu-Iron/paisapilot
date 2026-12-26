import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../assistant/strategy_client.dart';
import '../demo/pretending.dart';
import '../demo/words.dart';
import '../domain/strategy.dart';
import 'ai_choice.dart';
import 'send_sheet.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// Steps for a general situation the person picks.
///
/// Nothing here is filled in from the ledger, and nothing is stored. The built-in guide always
/// answers. Sarvam is asked only after the exact message is approved.
class StrategyScreen extends StatefulWidget {
  const StrategyScreen({required this.controller, super.key});
  final LedgerController controller;

  @override
  State<StrategyScreen> createState() => _StrategyScreenState();
}

class _StrategyScreenState extends State<StrategyScreen> {
  StrategyOption? _situation;
  StrategyOption? _obstacle;
  StrategyOption? _priority;

  /// Changes with every pick and every request, so a late answer can't land on another question.
  var _asked = Object();
  var _waiting = false;
  StrategyOutcome? _outcome;

  StrategyQuestion? get _question => switch ((_situation, _obstacle, _priority)) {
    (final s?, final o?, final p?) => widget.controller.strategies.question(
      situation: s.code,
      obstacle: o.code,
      priority: p.code,
    ),
    _ => null,
  };

  void _pick(void Function() choose) => setState(() {
    choose();
    _asked = Object();
    _waiting = false;
    _outcome = null;
  });

  Future<void> _ask(StrategyQuestion question) async {
    final controller = widget.controller;
    final preview = controller.previewStrategy(question);
    if (preview == null) return;
    final journey = Journey.now(controller, '/v1/strategy', preview.body);
    final approved = await confirmSend(
      context,
      title: 'Send these choices?',
      body: preview.body,
      journey: journey,
      purpose:
          'It goes ${journey.via} to Sarvam 105B, which suggests steps. Only the '
          'three choices you made are sent. Your ledger, amounts, shops and goal stay on this '
          'device.',
    );
    if (!approved || !mounted) return;
    final asked = Object();
    setState(() {
      _asked = asked;
      _waiting = true;
      _outcome = null;
    });
    StrategyOutcome outcome;
    try {
      outcome = await controller.sendStrategy(preview);
    } on StateError {
      outcome = const StrategyStale();
    }
    if (!mounted || !identical(asked, _asked)) return;
    setState(() {
      _waiting = false;
      _outcome = outcome;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Ways to spend less')),
    body: ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final catalog = widget.controller.strategies;
        final question = _question;
        return ScreenBody(
          children: [
            const Text(
              'Pick what’s closest. We don’t fill this in from your ledger, and your choices '
              'aren’t saved.',
            ),
            const SizedBox(height: 16),
            _Choices(
              title: 'What’s the situation?',
              options: catalog.situations,
              selected: _situation,
              onPick: (o) => _pick(() => _situation = o),
            ),
            _Choices(
              title: 'What gets in the way?',
              options: catalog.obstacles,
              selected: _obstacle,
              onPick: (o) => _pick(() => _obstacle = o),
            ),
            _Choices(
              title: 'What matters most?',
              options: catalog.priorities,
              selected: _priority,
              onPick: (o) => _pick(() => _priority = o),
            ),
            if (question != null) ..._answer(question),
          ],
        );
      },
    ),
  );

  List<Widget> _answer(StrategyQuestion question) {
    final controller = widget.controller;
    final outcome = _outcome;
    final example = Pretending.ofSarvam(context) ? DemoWords.of(Strings.english) : null;
    return [
      if (outcome is StrategyAnswer)
        _Plan(
          title: example?.examplePlan ?? 'Sarvam’s plan',
          note:
              example?.answer ??
              'Suggested by Sarvam 105B from your three choices. It knows nothing else.',
          steps: outcome.steps,
          color: Quiet.mint,
        )
      else ...[
        if (outcome != null)
          Semantics(
            liveRegion: true,
            child: Panel(
              color: Quiet.sage,
              child: Text(switch (outcome) {
                StrategyFailed(:final problem) =>
                  '${problem.text} The built-in guide below still works.',
                _ => 'The assistant’s settings changed, so nothing was used.',
              }),
            ),
          ),
        _Plan(
          title: 'Built-in guide',
          note: 'Matched to your choices on this device. Not from Sarvam.',
          steps: controller.strategies.guide(question),
          color: Colors.white,
        ),
      ],
      if (controller.canAskStrategy) ...[
        OutlinedButton.icon(
          onPressed: _waiting ? null : () => _ask(question),
          icon: _waiting
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.assistant_outlined),
          label: Text(
            _waiting
                ? 'Sarvam is thinking'
                : outcome is StrategyAnswer
                ? 'Ask again'
                : 'Ask Sarvam 105B',
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'You’ll see the exact message before anything is sent.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Quiet.muted),
        ),
      ] else if (controller.trialOver)
        TrialOverPanel(controller: controller)
      else
        Text(
          controller.offersAiChoice
              ? 'You’re offline. To ask Sarvam for a plan too, choose how in Settings.'
              : controller.assistant == null
              ? 'Sarvam isn’t connected in this version.'
              : controller.hasAssistant
              ? 'Turn on the Sarvam assistant in Settings to ask it for a plan too.'
              : 'Connect the Sarvam assistant in Settings to ask it for a plan too.',
          style: const TextStyle(color: Quiet.muted),
        ),
      const SizedBox(height: 14),
      const Text(
        'These are general ideas, not financial advice. Rupee estimates are worked out only on '
        'the Save screen, on this device.',
        style: TextStyle(color: Quiet.muted),
      ),
    ];
  }
}

class _Choices extends StatelessWidget {
  const _Choices({
    required this.title,
    required this.options,
    required this.selected,
    required this.onPick,
  });

  final String title;
  final List<StrategyOption> options;
  final StrategyOption? selected;
  final ValueChanged<StrategyOption> onPick;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final option in options)
              ChoiceChip(
                label: Text(option.label),
                selected: identical(option, selected),
                onSelected: (_) => onPick(option),
              ),
          ],
        ),
      ],
    ),
  );
}

class _Plan extends StatelessWidget {
  const _Plan({required this.title, required this.note, required this.steps, required this.color});

  final String title;
  final String note;
  final List<StrategyStep> steps;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Panel(
      color: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          Text(note, style: const TextStyle(color: Quiet.muted)),
          for (final (i, step) in steps.indexed) ...[
            const SizedBox(height: 14),
            Text(
              '${i + 1}. ${step.title}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            Text(step.detail),
            Text('Why: ${step.reason}'),
            Text('The catch: ${step.tradeoff}'),
          ],
        ],
      ),
    ),
  );
}
