import 'package:material_ui/material_ui.dart';

import '../domain/calendar.dart';
import '../domain/candidate.dart';
import '../domain/entry.dart';
import '../domain/money.dart';
import 'theme.dart';

/// Puts right a payment that was read or heard. Null if the person closes it.
///
/// With [mustConfirm], nothing proves that the person paid it, so they have to say so first.
Future<ReadingFix?> editReading(
  BuildContext context, {
  required int? amountPaise,
  required String payee,
  required DateTime at,
  required bool timeKnown,
  required DateTime now,
  bool mustConfirm = false,
}) => showModalBottomSheet<ReadingFix>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Quiet.canvas,
  builder: (_) => _Editor(amountPaise, payee, at, timeKnown, now, mustConfirm),
);

class _Editor extends StatefulWidget {
  const _Editor(this.amountPaise, this.payee, this.at, this.timeKnown, this.now, this.mustConfirm);
  final int? amountPaise;
  final String payee;
  final DateTime at;
  final bool timeKnown;
  final DateTime now;
  final bool mustConfirm;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: widget.amountPaise == null ? '' : formatPaise(widget.amountPaise!).substring(1),
  );
  late final _payee = TextEditingController(text: widget.payee == unknownPayee ? '' : widget.payee);
  late IstDay _day = IstDay.of(widget.at);
  late var _confirmed = !widget.mustConfirm;

  @override
  void dispose() {
    _amount.dispose();
    _payee.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final day = await pickDay(context, _day, now: widget.now);
    if (day != null && mounted) setState(() => _day = day);
  }

  void _done() {
    if (!_form.currentState!.validate()) return;
    final name = cleanAppName(_payee.text) ?? unknownPayee;
    // The clock time stays with the payment when only its day was wrong.
    final time = widget.at.difference(IstDay.of(widget.at).start);
    Navigator.of(context).pop((
      amountPaise: parseRupees(_amount.text)!,
      payee: name,
      at: _day.start.add(time),
      timeKnown: widget.timeKnown,
    ));
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 24, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.mustConfirm ? 'Did you pay this?' : 'Check this payment',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            if (widget.mustConfirm) ...[
              const SizedBox(height: 6),
              const Text('This is what the message says. Change it if you paid something else.'),
            ],
            const SizedBox(height: 14),
            TextFormField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Amount in rupees', prefixText: '₹ '),
              validator: (text) =>
                  parseRupees(text ?? '') == null ? 'Enter an amount like 140 or 72.50' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _payee,
              maxLength: 40,
              decoration: const InputDecoration(labelText: 'Paid to', counterText: ''),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _pickDay,
              icon: const Icon(Icons.event_outlined),
              label: Text('${_day.label} ${_day.year}'),
            ),
            if (widget.mustConfirm) ...[
              const SizedBox(height: 8),
              CheckboxListTile(
                value: _confirmed,
                onChanged: (on) => setState(() => _confirmed = on ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: const Text('I paid this amount myself, on this day'),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(onPressed: _confirmed ? _done : null, child: const Text('Use this')),
          ],
        ),
      ),
    ),
  );
}

/// A day in India up to today.
Future<IstDay?> pickDay(BuildContext context, IstDay day, {required DateTime now}) async {
  final today = IstDay.of(now);
  DateTime date(IstDay d) => DateTime(d.year, d.month, d.day);
  final initial = date(day.compareTo(today) > 0 ? today : day);
  final earliest = DateTime(2016, 4);
  // Typing is offered only where Flutter reads 20/12/2026 the way it's written in India. In a
  // few languages it wants the month first, or that script's own digits.
  final asTyped = MaterialLocalizations.of(context).formatCompactDate(DateTime(2026, 12, 20));
  final picked = await showDatePicker(
    context: context,
    initialEntryMode: asTyped == '20/12/2026'
        ? DatePickerEntryMode.calendar
        : DatePickerEntryMode.calendarOnly,
    initialDate: initial,
    // A bank statement can predate UPI. Keep its original day selectable.
    firstDate: initial.isBefore(earliest) ? initial : earliest,
    lastDate: date(today),
  );
  return picked == null ? null : IstDay.tryDate(picked.year, picked.month, picked.day);
}
