import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'domain/ledger.dart';
import 'domain/money.dart';
import 'domain/purpose_hints.dart';
import 'sms_lab/session.dart';
import 'ui/theme.dart';

/// Separate debug target. Neither phone nor browser launch imports this library.
const enabled =
    kDebugMode &&
    bool.fromEnvironment('PAISAPILOT_DEVICE_TEST') &&
    bool.fromEnvironment('PAISAPILOT_SMS_LAB');

Future<void> main() async {
  if (!enabled) throw UnsupportedError('Requires the isolated SMS lab debug build');
  WidgetsFlutterBinding.ensureInitialized();
  final json = await rootBundle.loadString('assets/shared/purpose_hints.json');
  final hints = PurposeHints.fromJson(jsonDecode(json) as Map<String, dynamic>);
  runApp(MaterialApp(theme: quietTheme(), home: SmsLab(hints)));
}

class SmsLab extends StatefulWidget {
  const SmsLab(this.hints, {super.key});
  final PurposeHints hints;

  @override
  State<SmsLab> createState() => _SmsLabState();
}

class _SmsLabState extends State<SmsLab> {
  // A deterministic clock lets us simulate arrivals without a background task.
  DateTime now = DateTime.utc(2027, 1, 15, 5);
  late final session = SmsSession(() => now, widget.hints);
  final selected = <Issuer>{};
  var history = History.off;
  var future = false;
  var declined = false;

  void clear() {
    session.revoke();
    selected.clear();
    history = History.off;
    future = false;
  }

  void approve() {
    session.approve(
      issuers: selected,
      history: history,
      future: future,
      samples: [
        (
          sender: Issuer.card.header,
          at: now.subtract(const Duration(days: 2)),
          body: () => '₹160 spent on your credit card XX4321 at Sample Cafe. Ref 820000000001',
        ),
        (
          sender: Issuer.bank.header,
          at: now.subtract(const Duration(days: 10)),
          body: () => '₹20 debited from a/c XX9876 to Sample Bike Service Centre. Ref 820000000002',
        ),
      ],
    );
  }

  void simulate() {
    now = now.add(const Duration(minutes: 15));
    for (final issuer in session.issuers) {
      session.receive((
        sender: issuer.header,
        at: now,
        body: () => issuer == Issuer.card
            ? '₹90 spent on your credit card XX4321 at Sample Cinema'
            : '₹80 debited from a/c XX9876 to Sample Pharmacy',
      ));
    }
  }

  @override
  void dispose() {
    session.revoke();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final ledger = session.preview();
    final ready = selected.isNotEmpty && (history != History.off || future);
    return Scaffold(
      appBar: AppBar(title: const Text('SMS preview')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'DEVELOPMENT ONLY  ·  FICTIONAL DATA',
                    style: TextStyle(color: Quiet.teal, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  if (declined) ...[
                    Text('SMS is off', style: theme.headlineMedium),
                    OutlinedButton(
                      onPressed: () => setState(() => declined = false),
                      child: const Text('Review options'),
                    ),
                  ] else if (session.issuers.isEmpty) ...[
                    Text('Try tracking payments by SMS', style: theme.headlineMedium),
                    const SizedBox(height: 12),
                    const Text(
                      'This preview uses made-up messages only. It cannot open your inbox or receive SMS.',
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Choose whose messages to check. History runs once. Future alerts start when you agree. '
                      'Android SMS access would cover more messages than these filters, so each option would need separate permission.',
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Only the amount, time, payee, reference, payment details and issuer stay in memory. '
                      'We discard codes, personal messages, message text and card or account numbers. Nothing goes to AI or leaves the device. '
                      'Pause to stop new alerts. Revoke or restart to clear the preview.',
                    ),
                    const SizedBox(height: 18),
                    Text('Banks and card issuers', style: theme.titleMedium),
                    for (final issuer in Issuer.values)
                      CheckboxListTile(
                        title: Text(issuer.label),
                        value: selected.contains(issuer),
                        onChanged: (value) => setState(() {
                          if (value == true) {
                            selected.add(issuer);
                          } else {
                            selected.remove(issuer);
                          }
                        }),
                      ),
                    Text('Import history once', style: theme.titleMedium),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final range in History.values)
                          ChoiceChip(
                            label: Text(range == History.off ? 'Off' : '${range.days} days'),
                            selected: range == history,
                            onSelected: (_) => setState(() => history = range),
                          ),
                      ],
                    ),
                    SwitchListTile(
                      title: const Text('Future alerts'),
                      value: future,
                      onChanged: (on) => setState(() => future = on),
                    ),
                    FilledButton(
                      onPressed: ready ? () => setState(approve) : null,
                      child: const Text('Start preview'),
                    ),
                    OutlinedButton(
                      onPressed: () => setState(() {
                        clear();
                        declined = true;
                      }),
                      child: const Text('Not now'),
                    ),
                  ] else ...[
                    Text(
                      !session.following
                          ? 'Import complete'
                          : session.paused
                          ? 'Alerts paused'
                          : 'Future alerts on',
                      style: theme.headlineMedium,
                    ),
                    Text(session.issuers.map((i) => i.label).join(' · ')),
                    const SizedBox(height: 16),
                    if (session.following) ...[
                      FilledButton(
                        onPressed: session.paused ? null : () => setState(simulate),
                        child: const Text('Simulate new payments'),
                      ),
                      OutlinedButton(
                        onPressed: () => setState(session.paused ? session.resume : session.pause),
                        child: Text(session.paused ? 'Resume' : 'Pause'),
                      ),
                    ],
                    OutlinedButton(
                      onPressed: () => setState(clear),
                      child: const Text('Revoke and clear'),
                    ),
                    const SizedBox(height: 20),
                    Text('Sample payments', style: theme.titleMedium),
                    if (ledger.all.isEmpty) const Text('No payments in this selection.'),
                    for (final r in ledger.all.where((r) => r.state != EntryState.merged))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(r.entry.merchant),
                        subtitle: Text(
                          '${session.reporter(r.entry.id)!.label} · ${r.review == null ? r.category?.label ?? 'Excluded' : 'Review'}',
                        ),
                        trailing: Text(formatPaise(r.contributionPaise), style: amountStyle),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
