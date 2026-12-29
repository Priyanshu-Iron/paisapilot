import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/message_reader.dart';
import '../capture/shared_intake.dart';
import '../discovery/upi_discovery.dart';
import 'add_expense_sheet.dart';
import 'found_payments.dart';
import 'theme.dart';
import 'widgets.dart';

/// One message that the person shared or pastes here. It is read on this device, and nothing is
/// added until they say so.
class MessageScreen extends StatefulWidget {
  const MessageScreen({required this.controller, required this.intake, this.discovery, super.key});
  final LedgerController controller;
  final SharedIntake intake;
  final UpiDiscovery? discovery;

  @override
  State<MessageScreen> createState() => _MessageScreenState();
}

class _MessageScreenState extends State<MessageScreen> {
  final _text = TextEditingController();

  /// The keyboard makes [ActionPage] lay itself out anew. This keeps the box, and its focus.
  final _box = GlobalKey();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// The clipboard is read only here, when the person taps Paste.
  Future<void> _paste() async {
    final copied = await Clipboard.getData(Clipboard.kTextPlain);
    if (mounted && copied?.text != null) _text.text = copied!.text!;
  }

  void _read() {
    if (_text.text.trim().isEmpty) return;
    widget.intake.readText(_text.text);
    _text.clear();
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) widget.intake.forgetMessage();
    },
    child: Scaffold(
      appBar: AppBar(title: const Text('Add from a message')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([widget.controller, widget.intake]),
          builder: (context, _) => switch (widget.intake.message) {
            null => _askPage(context),
            (found: null) => _nothingPage(context),
            (found: final found?) => _foundPage(found),
          },
        ),
      ),
    ),
  );

  Widget _askPage(BuildContext context) => ActionPage(
    action: [FilledButton(onPressed: _read, child: const Text('Read it here'))],
    children: [
      Text('Paste one payment message', style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 6),
      const Text(
        'For a recharge, bill or bank message that PaisaPilot didn’t see. It can’t open your '
        'messages, so copy one and paste it here, or share it with PaisaPilot. It’s read on this '
        'device, then dropped. It’s never saved or sent.',
      ),
      const SizedBox(height: 16),
      TextField(
        key: _box,
        controller: _text,
        minLines: 4,
        maxLines: 8,
        // A keyboard mustn't learn from a bank message.
        autocorrect: false,
        enableSuggestions: false,
        enableIMEPersonalizedLearning: false,
        decoration: const InputDecoration(labelText: 'Message', alignLabelWithHint: true),
      ),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _paste,
          icon: const Icon(Icons.content_paste),
          label: const Text('Paste'),
        ),
      ),
    ],
  );

  Widget _nothingPage(BuildContext context) => ActionPage(
    action: [
      FilledButton(
        onPressed: () => showAddExpense(context, widget.controller, discovery: widget.discovery),
        child: const Text('Type it in'),
      ),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: widget.intake.forgetMessage,
        child: const Text('Try another message'),
      ),
    ],
    children: [
      Text('No payment found', style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 6),
      const Text(
        'It may be a password, offer, request or reminder, or say that a payment failed or is '
        'pending. Longer messages and other languages can’t be read yet. The message wasn’t kept.',
      ),
    ],
  );

  Widget _foundPage(MessageRead found) => FoundPayments(
    key: ObjectKey(found.payment),
    controller: widget.controller,
    candidates: [found.payment],
    asksPaidVia: true,
    discovery: widget.discovery,
    mustConfirm: !found.proven,
    mayAskSarvam: false,
    ifLeft: 'You can share or paste the message again later.',
    above: (_) => [
      const Padding(
        padding: EdgeInsets.only(bottom: 8),
        child: Text('Read on this device. The message isn’t kept or sent anywhere.'),
      ),
      if (widget.intake.moreMessages case final more when more > 0)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            more == 1
                ? '1 more message is waiting. It opens after this one.'
                : '$more more messages are waiting. They open after this one.',
          ),
        ),
      if (!found.proven)
        const Panel(
          color: Quiet.amber,
          child: Text(
            'This message says a recharge or bill was paid. It doesn’t prove that you paid it, or '
            'that the amount is what you paid. Tick it to say that you did.',
          ),
        ),
      if (!found.dayKnown)
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text('We couldn’t tell the day, so we used today. Tap the payment to change it.'),
        ),
    ],
  );
}
