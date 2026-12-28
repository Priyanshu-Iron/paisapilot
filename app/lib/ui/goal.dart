import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../domain/calendar.dart';
import '../domain/goal.dart';
import '../domain/money.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// Asks for a name and a target. Used in setup and when changing the goal later.
class GoalForm extends StatefulWidget {
  const GoalForm({required this.strings, required this.onSave, this.goal, super.key});
  final Strings strings;
  final SavingsGoal? goal;
  final ValueChanged<SavingsGoal> onSave;

  @override
  State<GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends State<GoalForm> with AutomaticKeepAliveClientMixin<GoalForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _amount;

  /// Scrolling past the form in a long list must not lose what was typed.
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final goal = widget.goal;
    _name = TextEditingController(text: goal?.name);
    _amount = TextEditingController(
      text: goal == null ? null : formatPaise(goal.targetPaise).replaceFirst('₹', ''),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    widget.onSave(
      SavingsGoal(
        name: _name.text.trim().replaceAll(RegExp(r'\s+'), ' '),
        targetPaise: parseRupees(_amount.text)!,
        aside: widget.goal?.aside ?? const [],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = widget.strings;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            maxLength: SavingsGoal.maxNameLength,
            decoration: InputDecoration(labelText: s.goalName, errorMaxLines: 3),
            validator: (text) => (text ?? '').trim().isEmpty ? s.goalNameError : null,
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: s.goalAmount,
              prefixText: '₹ ',
              errorMaxLines: 3,
            ),
            validator: (text) => parseRupees(text ?? '') == null ? s.goalAmountError : null,
          ),
          const SizedBox(height: 18),
          // Beside an amount to add, changing the goal is the smaller of the two.
          if (widget.goal == null)
            FilledButton(onPressed: _save, child: Text(s.saveGoal))
          else
            OutlinedButton(onPressed: _save, child: Text(s.saveGoal)),
        ],
      ),
    );
  }
}

/// Shows the goal, or offers to set one. It never suggests that money has been saved.
class GoalPanel extends StatelessWidget {
  const GoalPanel({required this.controller, super.key});
  final LedgerController controller;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(controller.data.language);
    final goal = controller.data.goal;
    return LinkPanel(
      icon: Icons.flag_outlined,
      title: goal?.name ?? s.setGoal,
      detail: controller.data.invalidGoal != null
          ? s.invalidGoal
          : goal == null
          ? s.goalOffer
          : goalStanding(goal, s),
      color: Quiet.sage,
      ink: Quiet.ink,
      onTap: () => editGoal(context, controller),
    );
  }
}

/// What has been put aside, in words. Never only a bar or a colour.
String goalStanding(SavingsGoal goal, Strings s) {
  final target = formatPaise(goal.targetPaise);
  final aside = formatPaise(goal.asidePaise);
  return goal.asidePaise == 0
      ? s.goalTarget(target)
      : goal.isReached
      ? s.goalReached(aside, target)
      : s.goalProgress(aside, target);
}

/// Opens the goal, to change it or to say what was put aside or taken out.
Future<void> editGoal(BuildContext context, LedgerController controller) async {
  final s = Strings.of(controller.data.language);
  final session = controller.generation;
  // Removing the goal can remove the panel that opened this, so the message can't rely on it.
  final page = Navigator.of(context).context;
  final done = await showModalBottomSheet<({String message, bool undo})>(
    context: context,
    isScrollControlled: true,
    enableDrag: false,
    backgroundColor: Quiet.canvas,
    builder: (_) => Speech(
      s,
      child: _GoalSheet(controller: controller, strings: s),
    ),
  );
  if (done == null || !page.mounted || controller.generation != session) return;
  if (done.undo) {
    showUndo(page, done.message, controller);
  } else {
    showMessage(page, done.message);
  }
}

class _GoalSheet extends StatefulWidget {
  const _GoalSheet({required this.controller, required this.strings});
  final LedgerController controller;
  final Strings strings;

  @override
  State<_GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends State<_GoalSheet> with SavesChanges<_GoalSheet> {
  /// The goal as it was when the sheet opened, so nothing shifts while it closes.
  late final SavingsGoal? _goal = widget.controller.data.goal;

  final _asideForm = GlobalKey<FormState>();
  final _aside = TextEditingController();

  @override
  void dispose() {
    _aside.dispose();
    super.dispose();
  }

  Future<void> _then(Future<void> Function() change, String message, {bool undo = true}) async {
    final saved = await store(change);
    if (saved && mounted) Navigator.of(context).pop((message: message, undo: undo));
  }

  Future<void> _remove() =>
      _then(() => widget.controller.setGoal(null), widget.strings.goalRemoved);

  /// An amount that was typed but not added goes in too, so it isn't lost without a word.
  Future<void> _save(SavingsGoal goal) async {
    var next = goal;
    if (_goal != null && _aside.text.trim().isNotEmpty) {
      if (!_asideForm.currentState!.validate()) return;
      next = goal.withAside([
        ...goal.aside,
        SetAside(at: widget.controller.clock(), paise: parseRupees(_aside.text)!),
      ]);
    }
    await _then(() => widget.controller.setGoal(next), widget.strings.goalSaved, undo: false);
  }

  /// What was typed is more than there is to take out.
  var _tooMuch = false;

  Future<void> _takeOut(SavingsGoal goal) async {
    final paise = parseRupees(_aside.text);
    setState(() => _tooMuch = paise != null && !goal.canTakeOut(paise));
    if (paise == null) _asideForm.currentState!.validate();
    if (paise == null || _tooMuch) return;
    await _then(
      () => widget.controller.takeOutAside(paise),
      widget.strings.asideTakenOut(formatPaise(paise)),
    );
  }

  Future<void> _add() async {
    setState(() => _tooMuch = false);
    if (!_asideForm.currentState!.validate()) return;
    final paise = parseRupees(_aside.text)!;
    await _then(
      () => widget.controller.putAside(paise),
      widget.strings.asideAdded(formatPaise(paise)),
    );
  }

  /// Only what the person says. The amount is never suggested from their spending.
  List<Widget> _progress(SavingsGoal goal, Strings s) => [
    Text(goalStanding(goal, s), style: Theme.of(context).textTheme.titleMedium),
    const SizedBox(height: 8),
    // The words above already say it.
    ExcludeSemantics(
      child: LinearProgressIndicator(
        value: goal.isReached ? 1 : goal.asidePaise / goal.targetPaise,
        minHeight: 10,
        borderRadius: BorderRadius.circular(5),
        color: Quiet.forest,
        backgroundColor: Quiet.sage,
      ),
    ),
    const SizedBox(height: 16),
    Form(
      key: _asideForm,
      child: TextFormField(
        controller: _aside,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: s.asideAmount, prefixText: '₹ ', errorMaxLines: 3),
        validator: (text) => switch (parseRupees(text ?? '')) {
          final paise? when goal.canAdd(paise) => null,
          _ => s.goalAmountError,
        },
      ),
    ),
    const SizedBox(height: 12),
    if (_tooMuch) SaveFailed(s.asideTooMuch(formatPaise(goal.asidePaise))),
    FilledButton(onPressed: _add, child: Text(s.addAside)),
    if (goal.asidePaise > 0) ...[
      const SizedBox(height: 8),
      OutlinedButton(onPressed: () => _takeOut(goal), child: Text(s.takeOutAside)),
    ],
    if (goal.aside.lastOrNull case final last? when last.paise > 0)
      TextButton(
        onPressed: () =>
            _then(widget.controller.takeBackAside, s.asideTakenBack(formatPaise(last.paise))),
        child: Text(
          s.takeBackAside(formatPaise(last.paise), s.shortDate(IstDay.of(last.at))),
          textAlign: TextAlign.center,
        ),
      ),
    const SizedBox(height: 12),
    const Divider(color: Quiet.border),
    const SizedBox(height: 12),
  ];

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return guardSave(
      SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 24, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _goal == null ? s.setGoal : s.editGoal,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              Text(s.goalBody),
              const SizedBox(height: 16),
              if (_goal case final goal?) ..._progress(goal, s),
              GoalForm(strings: s, goal: _goal, onSave: _save),
              if (saveFailed) SaveFailed(s.saveFailed),
              if (_goal != null) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _remove,
                  style: TextButton.styleFrom(foregroundColor: Quiet.red),
                  child: Text(s.removeGoal),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
