import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../discovery/upi_discovery.dart';
import '../domain/calendar.dart';
import '../domain/entry.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import '../domain/payment_filter.dart';
import 'entry_screen.dart';
import 'filter_chips.dart';
import 'strings.dart';
import 'theme.dart';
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
  var _only = const PaymentFilter();

  /// What the chosen dates are called.
  String? _when;

  /// The option that opens a calendar.
  static const _choose = 'choose';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reset() => setState(() {
    _filter = _Filter.all;
    _only = const PaymentFilter();
    _when = null;
  });

  Future<void> _pickWhen(Object? picked, Strings s) async {
    switch (picked) {
      case final Period period:
        final last = IstDay.of(period.end).addDays(-1);
        setState(() {
          _only = _only.copyWith(days: () => (IstDay.of(period.start), last));
          _when = s.periodLabel(period);
        });
      case null:
        setState(() {
          _only = _only.copyWith(days: () => null);
          _when = null;
        });
      default:
        final days = await _pickDays(context, now: widget.controller.clock());
        if (days == null || !mounted) return;
        setState(() {
          _only = _only.copyWith(days: () => days);
          _when = '${s.shortDate(days.$1)} – ${s.shortDate(days.$2)}';
        });
    }
  }

  bool _matches(ResolvedEntry r) {
    if (!_only.matches(widget.controller.ledger, r)) return false;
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
    final filtered = _filter != _Filter.all || !_only.isEmpty;
    final narrowed = filtered || _search.text.trim().isNotEmpty;
    final ledger = widget.controller.ledger;
    final listed = ledger.all.where((r) => r.state != EntryState.merged).toList();
    final categories = {for (final r in listed) ?r.category};
    final ways = {for (final r in listed) ledger.paidWith(r).paidVia};
    final now = widget.controller.clock();
    final month = Period.month(now);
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
          // One line each, so that they don't push the list off a small phone.
          _Line([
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
          ]),
          if (listed.isNotEmpty)
            _Line([
              PickChip<Object>(
                strings: s,
                name: s.whenPaid,
                options: [
                  for (final period in [Period.week(now), month, month.previous])
                    (period, s.periodLabel(period)),
                  (_choose, s.chooseDates),
                ],
                value: _only.days,
                shown: _when,
                onChanged: (picked) => _pickWhen(picked, s),
              ),
              PickChip<Category>(
                strings: s,
                name: s.category,
                options: [
                  for (final category in Category.values)
                    if (categories.contains(category) || category == _only.category)
                      (category, s.categoryName(category)),
                ],
                value: _only.category,
                onChanged: (picked) =>
                    setState(() => _only = _only.copyWith(category: () => picked)),
              ),
              PickChip<String>(
                strings: s,
                name: s.paidViaLabel,
                options: paidViaOptions(s, {...ways, ?_only.paidVia}),
                value: _only.paidVia,
                onChanged: (picked) =>
                    setState(() => _only = _only.copyWith(paidVia: () => picked)),
              ),
            ]),
          // Only how many. Some of them aren't counted, so a sum here would mislead.
          if (narrowed && days.isNotEmpty)
            Ends(
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    s.payments(days.values.fold(0, (sum, items) => sum + items.length)),
                    style: const TextStyle(color: Quiet.muted),
                  ),
                ),
                if (filtered) TextButton(onPressed: _reset, child: Text(s.resetFilters)),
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
                      onPressed: () {
                        _search.clear();
                        _reset();
                      },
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

/// Chips that scroll sideways when they don't fit.
class _Line extends StatelessWidget {
  const _Line(this.chips);
  final List<Widget> chips;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(spacing: 8, children: chips),
  );
}

/// Two days in India up to today, or null.
Future<(IstDay, IstDay)?> _pickDays(BuildContext context, {required DateTime now}) async {
  final today = IstDay.of(now);
  final picked = await showDateRangePicker(
    context: context,
    // Typing would want the month first in some languages. See [pickDay].
    initialEntryMode: DatePickerEntryMode.calendarOnly,
    firstDate: DateTime(2016, 4),
    lastDate: DateTime(today.year, today.month, today.day),
    currentDate: DateTime(today.year, today.month, today.day),
  );
  if (picked == null) return null;
  IstDay day(DateTime date) => IstDay.tryDate(date.year, date.month, date.day)!;
  return (day(picked.start), day(picked.end));
}
