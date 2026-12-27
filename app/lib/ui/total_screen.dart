import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../discovery/upi_discovery.dart';
import '../domain/calendar.dart';
import '../domain/money.dart';
import 'entry_screen.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// How the total for one week or month was worked out, and every record it leaves out.
class TotalScreen extends StatelessWidget {
  const TotalScreen({required this.controller, required this.period, this.discovery, super.key});
  final LedgerController controller;
  final Period period;
  final UpiDiscovery? discovery;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final s = Strings.of(controller.data.language);
      final sum = controller.ledger.summary(period);
      final leftOut = controller.ledger.all
          .where((r) => r.contributionPaise == 0 && period.contains(r.entry.at))
          .toList()
          .reversed;
      return Speech(
        s,
        child: Scaffold(
          appBar: AppBar(title: Text(s.recordedSpend)),
          body: Builder(
            builder: (context) => ScreenBody(
              children: [
                Text(s.howTotal, style: Theme.of(context).textTheme.titleMedium),
                Text(s.periodLabel(period)),
                const SizedBox(height: 10),
                Panel(
                  child: Column(
                    children: [
                      _Line(s.expenses, formatPaise(sum.grossPaise)),
                      _Line(s.refunds, '− ${formatPaise(sum.refundPaise)}'),
                      const Divider(height: 20),
                      _Line(s.recordedSpend, formatPaise(sum.netPaise), strong: true),
                    ],
                  ),
                ),
                Text(s.workedOutHere, style: const TextStyle(color: Quiet.muted)),
                if (leftOut.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Semantics(
                    header: true,
                    child: Text(s.notInTotal, style: Theme.of(context).textTheme.titleMedium),
                  ),
                  const SizedBox(height: 8),
                  for (final r in leftOut)
                    EntryRow(
                      strings: s,
                      item: r,
                      showDate: true,
                      onTap: () => openEntry(context, controller, r.entry.id, discovery: discovery),
                    ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.amount, {this.strong = false});
  final String label;
  final String amount;
  final bool strong;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 16, fontWeight: strong ? FontWeight.w700 : null),
            ),
          ),
          const SizedBox(width: 10),
          Text(amount, style: amountStyle.copyWith(fontSize: strong ? 20 : 16)),
        ],
      ),
    ),
  );
}
