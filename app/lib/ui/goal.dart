import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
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
          FilledButton(onPressed: _save, child: Text(s.saveGoal)),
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
          : s.goalTarget(formatPaise(goal.targetPaise)),
      color: Quiet.sage,
      ink: Quiet.ink,
      onTap: () => _editGoal(context, controller),
    );
  }
}

Future<void> _editGoal(BuildContext context, LedgerController controller) async {
  final s = Strings.of(controller.data.language);
  final session = controller.generation;
  // Removing the goal can remove the panel that opened this, so the message can't rely on it.
  final page = Navigator.of(context).context;
  final changed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    enableDrag: false,
    backgroundColor: Quiet.canvas,
    builder: (_) => Speech(
      s,
      child: _GoalSheet(controller: controller, strings: s),
    ),
  );
  if (changed != true || !page.mounted || controller.generation != session) return;
  if (controller.data.goal == null) {
    showUndo(page, s.goalRemoved, controller);
  } else {
    showMessage(page, s.goalSaved);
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

  Future<void> _set(SavingsGoal? goal) async {
    final saved = await store(() => widget.controller.setGoal(goal));
    if (saved && mounted) Navigator.of(context).pop(true);
  }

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
              GoalForm(strings: s, goal: _goal, onSave: _set),
              if (saveFailed) SaveFailed(s.saveFailed),
              if (_goal != null) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => _set(null),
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
