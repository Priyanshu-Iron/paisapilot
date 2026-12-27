import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../discovery/upi_discovery.dart';
import '../domain/calendar.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import 'entry_screen.dart';
import 'strings.dart';
import 'widgets.dart';

enum _Filter { all, review, expenses, refunds }

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({required this.controller, this.discovery, super.key});
  final LedgerController controller;
  final UpiDiscovery? discovery;

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final _search = TextEditingController();
  var _filter = _Filter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(ResolvedEntry r) {
    final kept = switch (_filter) {
      _Filter.all => true,
      _Filter.review => r.review != null,
      _Filter.expenses => r.state == EntryState.counted,
      _Filter.refunds => r.state == EntryState.refunded || r.review == ReviewReason.unmatchedRefund,
    };
    final query = _search.text.trim().toLowerCase();
    return kept &&
        (query.isEmpty ||
            r.entry.merchantKey.contains(query) ||
            r.entry.recordedKey.contains(query) ||
            formatPaise(r.entry.amountPaise).replaceAll(',', '').contains(query));
  }

  @override
  Widget build(BuildContext context) {
    final days = <IstDay, List<ResolvedEntry>>{};
    final totals = <IstDay, int>{};
    for (final r in widget.controller.ledger.all.toList().reversed) {
      // Extra records of one payment are evidence, not transactions.
      if (r.state == EntryState.merged) continue;
      final day = IstDay.of(r.entry.at);
      totals.update(day, (v) => v + r.contributionPaise, ifAbsent: () => r.contributionPaise);
      if (_matches(r)) days.putIfAbsent(day, () => []).add(r);
    }
    final narrowed = _filter != _Filter.all || _search.text.trim().isNotEmpty;
    final text = Theme.of(context).textTheme;
    final s = Strings.of(widget.controller.data.language);

    return Speech(
      s,
      child: ScreenBody(
        children: [
          Text(s.transactions, style: text.headlineMedium),
          const SizedBox(height: 14),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: s.searchHint,
              prefixIcon: const Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final (filter, label) in [
                (_Filter.all, s.all),
                (_Filter.review, s.review),
                (_Filter.expenses, s.expenses),
                (_Filter.refunds, s.refunds),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _filter == filter,
                  onSelected: (_) => setState(() => _filter = filter),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (days.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Column(
                children: [
                  Text(narrowed ? s.noMatches : s.emptyTitle),
                  if (narrowed)
                    TextButton(
                      onPressed: () => setState(() {
                        _search.clear();
                        _filter = _Filter.all;
                      }),
                      child: Text(s.clearSearch),
                    ),
                ],
              ),
            ),
          for (final MapEntry(key: day, value: items) in days.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
              child: Ends(
                children: [
                  Text(s.dayLabel(day), style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (!narrowed) Text(s.spent(formatPaise(totals[day]!))),
                ],
              ),
            ),
            for (final r in items)
              EntryRow(
                strings: s,
                item: r,
                onTap: () =>
                    openEntry(context, widget.controller, r.entry.id, discovery: widget.discovery),
              ),
          ],
        ],
      ),
    );
  }
}
