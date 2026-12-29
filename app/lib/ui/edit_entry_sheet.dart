import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../discovery/upi_discovery.dart';
import '../domain/calendar.dart';
import '../domain/entry.dart';
import '../domain/money.dart';
import 'paid_via_field.dart';
import 'reading_editor.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// Changes the name and Paid via of a transaction, and the amount and day if no payment app gave
/// them. Nothing changes until the person saves.
Future<void> showEditEntry(
  BuildContext context,
  LedgerController controller,
  String id, {
  UpiDiscovery? discovery,
}) async {
  final session = controller.generation;
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    enableDrag: false,
    backgroundColor: Quiet.canvas,
    builder: (_) => _EditEntry(controller, controller.ledger[id]!.entry, discovery),
  );
  if (saved == true && context.mounted && session == controller.generation) {
    showUndo(context, Strings.of(controller.data.language).typeSaved, controller);
  }
}

class _EditEntry extends StatefulWidget {
  const _EditEntry(this.controller, this.entry, this.discovery);
  final LedgerController controller;
  final Entry entry;
  final UpiDiscovery? discovery;

  @override
  State<_EditEntry> createState() => _EditEntryState();
}

class _EditEntryState extends State<_EditEntry> with SavesChanges<_EditEntry> {
  Entry get _entry => widget.entry;
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(
    text: _entry.merchant == unknownPayee ? '' : _entry.merchant,
  );
  late final _amount = TextEditingController(text: formatPaise(_entry.amountPaise).substring(1));
  late final PaidVia _before = (platform: _entry.paymentPlatform, app: _entry.paymentApp);
  late PaidVia _paidVia = _before;
  late IstDay _day = IstDay.of(_entry.at);
  late final _canChangeAmount = widget.controller.canChangeAmount(_entry.id);
  late final _others = widget.controller.alsoWithoutPaidVia(_entry.id);
  var _wholeBatch = false;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final day = await pickDay(context, _day, now: widget.controller.clock());
    if (day != null && mounted) setState(() => _day = day);
  }

  Future<void> _save() async {
    if (saving || !_form.currentState!.validate()) return;
    final paise = _canChangeAmount ? parseRupees(_amount.text)! : _entry.amountPaise;
    final was = IstDay.of(_entry.at);
    final saved = await store(
      () => widget.controller.editEntry(
        _entry.id,
        merchant: _name.text,
        paidVia: _paidVia == _before ? null : _paidVia,
        amountPaise: paise == _entry.amountPaise ? null : paise,
        // The clock time stays when only the day was wrong.
        at: _day == was ? null : _day.start.add(_entry.at.difference(was.start)),
        wholeBatch: _wholeBatch,
      ),
    );
    if (saved && mounted) Navigator.of(context).pop(true);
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
                  Text(s.editTitle, style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 40,
                    decoration: InputDecoration(labelText: s.name),
                    validator: (text) => cleanAppName(text) == null ? s.nameError : null,
                  ),
                  const SizedBox(height: 6),
                  for (final bank in reportingBanks(widget.controller, _entry.id))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(s.reportedBy(bank), style: const TextStyle(color: Quiet.muted)),
                    ),
                  PaidViaField(
                    controller: widget.controller,
                    discovery: widget.discovery,
                    value: _paidVia,
                    past: true,
                    label: s.paidViaLabel,
                    onChanged: (via) => setState(() => _paidVia = via),
                  ),
                  if (_others > 0 && _paidVia != _before && _paidVia != unknownPaidVia)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _wholeBatch,
                      onChanged: (on) => setState(() => _wholeBatch = on ?? false),
                      title: Text(s.alsoForOthers(_others)),
                      subtitle: Text(s.alsoForOthersNote),
                    ),
                  const SizedBox(height: 14),
                  if (_canChangeAmount) ...[
                    TextFormField(
                      controller: _amount,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: s.amountInRupees, prefixText: '₹ '),
                      validator: (text) => parseRupees(text ?? '') == null ? s.amountError : null,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _pickDay,
                      icon: const Icon(Icons.event_outlined),
                      label: Text('${s.dayLabel(_day)} ${_day.year}'),
                    ),
                  ] else
                    Text(
                      _entry.source == EntrySource.alert ? s.fixedByAlert : s.fixedByRecords,
                      style: const TextStyle(color: Quiet.muted),
                    ),
                  const SizedBox(height: 18),
                  if (saveFailed) SaveFailed(s.saveFailed),
                  FilledButton(onPressed: saving ? null : _save, child: Text(s.saveChanges)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
