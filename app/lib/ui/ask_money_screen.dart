import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../assistant/capture_client.dart';
import '../demo/pretending.dart';
import '../demo/words.dart';
import '../discovery/upi_discovery.dart';
import '../domain/coach.dart';
import '../domain/entry.dart';
import '../domain/insights.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import '../domain/opportunities.dart';
import '../domain/savings.dart';
import '../domain/strategy.dart';
import 'ask_sarvam.dart';
import 'goal.dart';
import 'payments_screen.dart';
import 'save_screen.dart' show habitName, lessText;
import 'send_sheet.dart';
import 'strings.dart';
import 'theme.dart';
import 'total_screen.dart';
import 'widgets.dart';

/// Fixed questions about one week or month.
///
/// This device always answers first, with exact amounts. Sarvam can be asked the same question
/// with rounded facts, once the person has seen and approved them. Its answer is codes that were
/// checked against those facts, and every amount beside it comes from this device.
class AskMoneyScreen extends StatefulWidget {
  const AskMoneyScreen({
    required this.controller,
    required this.span,
    required this.back,
    this.discovery,
    this.onOpenSave,
    super.key,
  });

  final LedgerController controller;
  final Span span;

  /// How many weeks or months ago.
  final int back;
  final UpiDiscovery? discovery;
  final VoidCallback? onOpenSave;

  @override
  State<AskMoneyScreen> createState() => _AskMoneyScreenState();
}

class _AskMoneyScreenState extends State<AskMoneyScreen> {
  var _question = MoneyQuestion.start;

  /// Changes with every question and every request, so a late answer can't land on another one.
  var _asked = Object();
  var _waiting = false;
  CaptureOutcome<CoachAnswer>? _outcome;

  /// The message [_outcome] answers. If the ledger no longer says the same, the answer goes.
  String? _about;

  void _pick(MoneyQuestion question) => setState(() {
    _question = question;
    _asked = Object();
    _waiting = false;
    _outcome = null;
  });

  Future<void> _ask(CoachRequest request) async {
    final controller = widget.controller;
    final preview = controller.previewCoach(request);
    if (preview == null) return;
    final journey = Journey.now(controller, '/v1/coach', preview.body);
    final approved = await confirmSend(
      context,
      title: 'Send these rounded facts?',
      body: preview.body,
      journey: journey,
      purpose:
          'It goes ${journey.via} to Sarvam 105B, which picks one category and two steps, or says '
          'this isn’t enough. Shares are in percent, rounded to the nearest 5. “fixed” is '
          'everything that isn’t up for change, without saying what. Your amounts, shops, payment '
          'apps, dates and goal’s name stay on this device.',
    );
    if (!approved || !mounted) return;
    final asked = Object();
    setState(() {
      _asked = asked;
      _waiting = true;
      _outcome = null;
      _about = preview.body;
    });
    CaptureOutcome<CoachAnswer> outcome;
    try {
      outcome = await controller.sendCoach(preview);
    } on StateError {
      outcome = const CaptureStale();
    }
    if (!mounted || !identical(asked, _asked)) return;
    setState(() {
      _waiting = false;
      _outcome = outcome;
    });
  }

  void _openPart(String title, List<ResolvedEntry> items) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PaymentsScreen(
        controller: widget.controller,
        discovery: widget.discovery,
        title: title,
        ids: [for (final item in items) item.entry.id],
      ),
    ),
  );

  void _openSave() {
    Navigator.of(context).pop();
    widget.onOpenSave!();
  }

  Future<void> _leaveAlone(Category category, {required bool on}) async {
    try {
      await widget.controller.leaveAlone(category, on: on);
    } on Object {
      if (mounted) showMessage(context, 'That couldn’t be saved. Try again.');
    }
  }

  @override
  Widget build(BuildContext context) => Speech(
    Strings.english,
    child: Scaffold(
      appBar: AppBar(title: const Text('Ask your money')),
      body: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final controller = widget.controller;
          final catalog = controller.strategies;
          final now = controller.clock();
          final seen = Insights.of(controller.ledger, widget.span, now: now, back: widget.back);
          final picture = MoneyPicture.of(
            controller.ledger,
            seen,
            now: now,
            canChange: catalog.canChange,
            leaveAlone: controller.data.leaveAlone,
            goal: controller.data.goal,
          );
          final request = catalog.coach(_question, picture);
          final period = Strings.english.periodLabel(seen.period);
          return ScreenBody(
            children: [
              Text(
                '${seen.soFar ? Strings.english.soFar(period) : period} · '
                '${formatPaise(seen.totalPaise)}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final question in MoneyQuestion.values)
                    ChoiceChip(
                      label: Text(question.label),
                      selected: question == _question,
                      onSelected: (_) => _pick(question),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              _Answer(
                from: const _From(Icons.phone_android_outlined, 'Worked out on this device'),
                color: Colors.white,
                children: _question == MoneyQuestion.total
                    ? _total(picture)
                    : request == null
                    ? _nothing(picture)
                    : _found(catalog.localCoach(request, picture), picture),
              ),
              if (request != null) _sarvam(context, request, picture),
              if (_question.goesOut && picture.leftAlone.isNotEmpty) ...[
                Text('Left alone', style: Theme.of(context).textTheme.titleMedium),
                const Text('No ideas about these. They still count in your total.'),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final category in picture.leftAlone)
                      InputChip(
                        label: Text(category.label),
                        deleteButtonTooltipMessage: 'Include ${category.label} again',
                        onDeleted: () => _leaveAlone(category, on: false),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
              _limits(context, picture),
            ],
          );
        },
      ),
    ),
  );

  String _before(MoneyPicture picture) {
    final before = Strings.english.periodLabel(picture.seen.period.previous);
    return picture.seen.soFar ? 'the same days of $before' : before;
  }

  static String _window(MoneyPicture picture) =>
      picture.seen.soFar ? 'in the last $evidenceDays' : 'of the $evidenceDays up to its end';

  /// The exact amounts behind [finding].
  String _why(String finding, OpenCategory c, MoneyPicture picture) => switch (finding) {
    'repeats' =>
      '${formatPaise(c.repeatingPaise)} of ${formatPaise(c.paise)} went to '
          '${c.repeatPlaces.length == 1 ? '${c.repeatPlaces.single},' : '${c.repeatPlaces.first} and '
                    '${c.repeatPlaces.length - 1} more, each'} on $minVisitDays or more days '
          '${_window(picture)}.',
    'rising' =>
      '${formatPaise(c.paise)}, which is ${formatPaise(c.morePaise)} more than in '
          '${_before(picture)}.',
    'one_off' =>
      '${formatPaise(c.oneOffPaise)} of ${formatPaise(c.paise)} was a one-off. Without it, there '
          'may be nothing to change.',
    // Shares are rounded, so two can be equal in them and not here.
    _ when identical(c, picture.open.first) =>
      '${formatPaise(c.paise)}, the most of anything you’re open to changing.',
    _ => '${formatPaise(c.paise)}, about as much as your largest.',
  };

  List<Widget> _found(CoachAnswer answer, MoneyPicture picture) {
    final c = picture.open.firstWhere((c) => c.category == answer.focus);
    return [
      _Lead(switch (_question) {
        MoneyQuestion.changed => '${c.category.label} went up',
        MoneyQuestion.repeats => '${c.category.label} keeps coming back',
        MoneyQuestion.goal => '${c.category.label} could free some up',
        _ => 'Start with ${c.category.label}',
      }),
      Text(_why(answer.finding, c, picture)),
      ..._estimate(c, picture),
      const SizedBox(height: 8),
      _Evidence(
        label: '${c.category.label}, ${formatPaise(c.paise)}',
        payments: c.items.length,
        onTap: () => _openPart(c.category.label, c.items),
      ),
      ..._steps(answer.steps),
      const SizedBox(height: 6),
      _Link('Leave ${c.category.label} alone', () => _leaveAlone(c.category, on: true)),
    ];
  }

  /// What Save would suggest here, worked out by the same rules. Never as money saved.
  List<Widget> _estimate(OpenCategory c, MoneyPicture picture) {
    // An idea is for the week ahead, so it only follows from now.
    if (!picture.seen.soFar) return const [];
    final found = widget.controller.opportunities;
    final habit = [
      for (final (:habit, :checkFirst) in found.ideas)
        if (checkFirst == null && habit.category == c.category) habit,
    ].firstOrNull;
    if (habit == null) {
      return [
        if (found.usableWeeks < fewestWeeks && flexibleCategories.contains(c.category))
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'No estimate yet. That needs payments in $fewestWeeks of the last $weeksCompared '
              'weeks.',
              style: TextStyle(color: Quiet.muted),
            ),
          ),
      ];
    }
    final goal = picture.goal;
    return [
      const SizedBox(height: 10),
      Text(
        'An estimate, not a promise: ${habitName(habit)} is usually ${habit.usual} times a week. '
        'One fewer would be ${lessText(habit.range(habit.usual - 1))} a week.',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      if (_question == MoneyQuestion.goal && goal != null)
        Text('It only helps ${goal.name} once you put it aside yourself.'),
      if (widget.onOpenSave != null)
        _Link(
          widget.controller.data.weekPlan == null ? 'Try it for a week on Save' : 'Open Save',
          _openSave,
        ),
    ];
  }

  List<Widget> _steps(List<StrategyStep> steps) => [
    for (final (i, step) in steps.indexed) ...[
      const SizedBox(height: 12),
      Text(
        '${i + 1}. ${step.title}',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
      Text(step.detail),
      Text('The catch: ${step.tradeoff}', style: const TextStyle(color: Quiet.muted)),
    ],
  ];

  /// Why there is nothing to point at, without making something up.
  List<Widget> _nothing(MoneyPicture picture) {
    final goal = picture.goal;
    if (_question == MoneyQuestion.repeats) {
      // Too small a part to call the category a repeat, but it does come back.
      final part = picture.open.where((c) => c.repeatingPaise > 0).toList()
        ..sort((a, b) => b.repeatingPaise.compareTo(a.repeatingPaise));
      if (part.firstOrNull case final c?) {
        return [
          _Lead('Only a small part of ${c.category.label}'),
          Text(_why('repeats', c, picture)),
          ..._estimate(c, picture),
          const SizedBox(height: 8),
          _Evidence(
            label: '${c.category.label}, ${formatPaise(c.paise)}',
            payments: c.items.length,
            onTap: () => _openPart(c.category.label, c.items),
          ),
        ];
      }
    }
    final (title, detail) = switch (_question) {
      MoneyQuestion.goal when goal == null => (
        'You haven’t set a goal',
        'Set one on Save, and this shows what could help it along.',
      ),
      MoneyQuestion.goal when goal!.isReached => (
        'You’ve put it all aside',
        'By your own count, ${goal.name} is covered.',
      ),
      _ when picture.open.isEmpty => (
        'Nothing here to change',
        picture.leftAlone.isEmpty
            ? 'What’s recorded is bills, health, study, or has no category yet.'
            : 'You’ve left the rest alone.',
      ),
      MoneyQuestion.changed when picture.seen.beforePaise == null => (
        'Nothing to compare with yet',
        'Your payments don’t go back far enough to cover ${_before(picture)}.',
      ),
      MoneyQuestion.changed => (
        'Nothing you could change went up',
        'No category you’re open to changing took a tenth more than in ${_before(picture)}.',
      ),
      MoneyQuestion.repeats => (
        'Nothing stands out',
        'You paid no place on $minVisitDays or more days ${_window(picture)}. One-offs aren’t '
            'counted as repeats.',
      ),
      _ => ('Nothing stands out', 'No category is large enough to point at.'),
    };
    return [
      _Lead(title),
      Text(detail),
      if (_question == MoneyQuestion.goal && goal == null && widget.onOpenSave != null)
        _Link('Open Save', _openSave),
    ];
  }

  List<Widget> _total(MoneyPicture picture) => [
    _Lead('${formatPaise(picture.seen.totalPaise)} spent'),
    Text(
      '${formatPaise(picture.grossPaise)} in purchases, less ${formatPaise(picture.refunded.paise)} '
      'that came back.',
    ),
    _Link(
      'See every payment left out',
      () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TotalScreen(
            controller: widget.controller,
            period: picture.seen.period,
            discovery: widget.discovery,
          ),
        ),
      ),
    ),
  ];

  static const _names = {
    'fixed': 'Not up for change',
    'unsorted': 'No category yet',
    'waiting': 'Waiting for you in Review',
    'refunded': 'Money that came back',
  };

  /// What Sarvam said it relied on, with the amounts this device has for it.
  Widget _pointedAt(String code, MoneyPicture picture) {
    final goal = picture.goal;
    if (code == 'goal' && goal != null) {
      return Text('${goal.name}: ${goalStanding(goal, Strings.english)}');
    }
    final part = picture.partFor(code)!;
    final name = _names[code] ?? Category.values.byName(code).label;
    return _Evidence(
      label: '$name, ${formatPaise(part.paise)}',
      payments: part.items.length,
      onTap: () => _openPart(name, part.items),
    );
  }

  Widget _sarvam(BuildContext context, CoachRequest request, MoneyPicture picture) {
    final outcome = _about == request.body ? _outcome : null;
    final changed = _outcome != null && outcome == null;
    final answer = switch (outcome) {
      CaptureAnswer(:final value) => value,
      _ => null,
    };
    final example = Pretending.ofSarvam(context) ? DemoWords.of(Strings.english) : null;
    return _Answer(
      from: _From(
        Icons.assistant_outlined,
        answer == null
            ? 'Sarvam 105B, if you ask it'
            : example == null
            ? 'Picked by Sarvam 105B'
            : 'Prepared example of a Sarvam answer',
      ),
      color: answer == null ? Quiet.sage : Quiet.mint,
      children: [
        if (answer != null) ...[
          _Lead(answer.focus == null ? 'Not enough to say' : 'Look at ${answer.focus!.label}'),
          Text(answer.text),
          if (picture.open.where((c) => c.category == answer.focus).firstOrNull case final c?) ...[
            const SizedBox(height: 4),
            Text(_why(answer.finding, c, picture)),
          ],
          if (answer.evidence.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text('What it relied on:', style: TextStyle(fontWeight: FontWeight.w600)),
            for (final code in answer.evidence) _pointedAt(code, picture),
          ],
          ..._steps(answer.steps),
          const SizedBox(height: 12),
          Text(
            '${example?.answer ?? 'Sarvam saw only the rounded facts you approved.'} The amounts '
            'are from this device. This isn’t financial advice.',
            style: const TextStyle(color: Quiet.muted),
          ),
        ] else ...[
          const _Lead('Want it weighed up?'),
          const Text(
            'Sarvam can weigh what repeats, what was a one-off and what’s still unchecked, then '
            'pick where to look. It gets rounded shares, never an amount or a shop.',
          ),
          if (changed || outcome != null) ...[
            const SizedBox(height: 10),
            Text(switch (outcome) {
              CaptureFailed(:final problem) =>
                '${problem.text} The answer above doesn’t need Sarvam.',
              CaptureStale() => 'The assistant’s settings changed, so nothing was used.',
              _ => 'Your payments or choices changed, so the last answer was put away.',
            }, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ],
        const SizedBox(height: 14),
        AskSarvam(
          controller: widget.controller,
          waiting: _waiting,
          again: answer != null,
          onAsk: () => _ask(request),
          toGet: 'its view',
        ),
      ],
    );
  }

  /// What could make any answer here wrong.
  Widget _limits(BuildContext context, MoneyPicture picture) {
    final (:waiting, :unsorted, :notSpending) = (
      waiting: picture.waiting,
      unsorted: picture.unsorted,
      notSpending: picture.notSpending,
    );
    Widget part(String name, Part part) => _Evidence(
      label: '$name, ${formatPaise(part.paise)}',
      payments: part.items.length,
      onTap: () => _openPart(name, part.items),
    );
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('What could change this', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          if (waiting.items.isNotEmpty) part('Waiting in Review, not counted', waiting),
          if (unsorted.items.isNotEmpty) part('No category yet', unsorted),
          if (notSpending.items.isNotEmpty)
            part('Transfers and money received, not counted', notSpending),
          if (picture.seen.beforePaise == null)
            const Text('There’s no earlier period that’s complete enough to compare with.'),
          const Text(
            'Only recorded payments are here. If something is wrong, open it to change its '
            'category, what it was, or whether it was a one-off. The answers follow.',
          ),
        ],
      ),
    );
  }
}

/// Who an answer is from. Never left out, so the two can't be mixed up.
class _From {
  const _From(this.icon, this.text);
  final IconData icon;
  final String text;
}

class _Answer extends StatelessWidget {
  const _Answer({required this.from, required this.color, required this.children});
  final _From from;
  final Color color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Panel(
    color: color,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(from.icon, size: 18, color: Quiet.teal),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                from.text,
                style: const TextStyle(color: Quiet.teal, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ...children,
      ],
    ),
  );
}

/// A text button whose words line up with the text above it.
class _Link extends StatelessWidget {
  const _Link(this.text, this.onPressed);

  final String text;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: TextButton(
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        alignment: AlignmentDirectional.centerStart,
      ),
      onPressed: onPressed,
      child: Text(text),
    ),
  );
}

class _Lead extends StatelessWidget {
  const _Lead(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    liveRegion: true,
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

/// An amount and the payments behind it, one tap away.
class _Evidence extends StatelessWidget {
  const _Evidence({required this.label, required this.payments, required this.onTap});
  final String label;
  final int payments;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(fontSize: 16)),
                    Text(
                      Strings.english.payments(payments),
                      style: const TextStyle(color: Quiet.muted),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Quiet.muted),
            ],
          ),
        ),
      ),
    ),
  );
}
