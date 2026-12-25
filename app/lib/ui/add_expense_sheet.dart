import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../domain/entry.dart';
import '../domain/money.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

Future<void> showAddExpense(BuildContext context, LedgerController controller) async {
  final session = controller.generation;
  final saved = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    enableDrag: false,
    backgroundColor: Quiet.canvas,
    builder: (_) => _AddExpense(controller),
  );
  if (saved != null && context.mounted && session == controller.generation) {
    showUndo(context, 'Added ${formatPaise(saved)}.', controller);
  }
}

class _AddExpense extends StatefulWidget {
  const _AddExpense(this.controller);
  final LedgerController controller;

  @override
  State<_AddExpense> createState() => _AddExpenseState();
}

class _AddExpenseState extends State<_AddExpense> with SavesChanges<_AddExpense> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _merchant = TextEditingController();
  Category? _category;
  var _platform = PaymentPlatform.unknown;

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!mounted || saving || !_form.currentState!.validate()) return;
    final paise = parseRupees(_amount.text)!;
    final saved = await store(
      () => widget.controller.addExpense(
        merchant: _merchant.text,
        amountPaise: paise,
        at: widget.controller.clock(),
        category: _category,
        paymentPlatform: _platform,
      ),
    );
    if (saved && mounted) Navigator.of(context).pop(paise);
  }

  @override
  Widget build(BuildContext context) => guardSave(
    SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 24, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('New expense', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 14),
              TextFormField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Amount in rupees', prefixText: '₹ '),
                validator: (text) =>
                    parseRupees(text ?? '') == null ? 'Enter an amount like 250 or 99.50' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _merchant,
                textCapitalization: TextCapitalization.words,
                maxLength: 40,
                decoration: const InputDecoration(labelText: 'Where did you spend it?'),
                validator: (text) => (text ?? '').trim().isEmpty ? 'Enter a shop or a note' : null,
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<PaymentPlatform>(
                initialValue: _platform,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Paid via (optional)'),
                items: [
                  for (final platform in PaymentPlatform.values)
                    DropdownMenuItem(value: platform, child: Text(platform.label)),
                ],
                onChanged: (value) => _platform = value ?? PaymentPlatform.unknown,
              ),
              const SizedBox(height: 14),
              const Text('Category (optional)'),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final c in Category.choices)
                    ChoiceChip(
                      label: Text(c.label),
                      selected: _category == c,
                      onSelected: (on) => setState(() => _category = on ? c : null),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (saveFailed) SaveFailed(Strings.of(widget.controller.data.language).saveFailed),
              FilledButton(onPressed: saving ? null : _save, child: const Text('Save expense')),
            ],
          ),
        ),
      ),
    ),
  );
}
