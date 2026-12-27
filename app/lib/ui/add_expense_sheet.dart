import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../discovery/upi_discovery.dart';
import '../domain/entry.dart';
import '../domain/money.dart';
import '../domain/voice.dart';
import 'paid_via_field.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// With a [discovery], Paid via also offers the UPI apps it finds on this phone. A [draft] fills
/// in the form, and nothing is recorded until the person saves it.
Future<void> showAddExpense(
  BuildContext context,
  LedgerController controller, {
  UpiDiscovery? discovery,
  ExpenseDraft? draft,
}) async {
  final session = controller.generation;
  final saved = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    enableDrag: false,
    backgroundColor: Quiet.canvas,
    builder: (_) => _AddExpense(controller, discovery, draft),
  );
  if (saved != null && context.mounted && session == controller.generation) {
    showUndo(context, Strings.of(controller.data.language).added(formatPaise(saved)), controller);
  }
}

class _AddExpense extends StatefulWidget {
  const _AddExpense(this.controller, this.discovery, this.draft);
  final LedgerController controller;
  final UpiDiscovery? discovery;
  final ExpenseDraft? draft;

  @override
  State<_AddExpense> createState() => _AddExpenseState();
}

class _AddExpenseState extends State<_AddExpense> with SavesChanges<_AddExpense> {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: switch (widget.draft) {
      final draft? => formatPaise(draft.amountPaise).substring(1),
      null => null,
    },
  );
  late final _merchant = TextEditingController(text: widget.draft?.merchant);
  late Category? _category = widget.draft?.category;
  PaidVia _paidVia = unknownPaidVia;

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
        paymentPlatform: _paidVia.platform,
        paymentApp: _paidVia.app,
      ),
    );
    if (saved && mounted) Navigator.of(context).pop(paise);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(widget.controller.data.language);
    return Speech(
      s,
      child: guardSave(
        SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 24, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.draft == null ? s.newExpense : 'Check this expense',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  if (widget.draft != null) ...[
                    const SizedBox(height: 6),
                    const Text(
                      'Filled in from the sample. Change anything that’s wrong. Nothing is added until '
                      'you save it.',
                    ),
                  ],
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: s.amountInRupees, prefixText: '₹ '),
                    validator: (text) => parseRupees(text ?? '') == null ? s.amountError : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _merchant,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 40,
                    decoration: InputDecoration(labelText: s.whereSpent),
                    validator: (text) => (text ?? '').trim().isEmpty ? s.whereError : null,
                  ),
                  const SizedBox(height: 6),
                  PaidViaField(
                    controller: widget.controller,
                    discovery: widget.discovery,
                    value: _paidVia,
                    label: s.optionalLabel(s.paidViaLabel),
                    onChanged: (via) => setState(() => _paidVia = via),
                  ),
                  const SizedBox(height: 14),
                  Text(s.optionalLabel(s.category)),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final c in Category.choices)
                        ChoiceChip(
                          label: Text(s.categoryName(c)),
                          selected: _category == c,
                          onSelected: (on) => setState(() => _category = on ? c : null),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (saveFailed) SaveFailed(s.saveFailed),
                  FilledButton(onPressed: saving ? null : _save, child: Text(s.saveExpense)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
