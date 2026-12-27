import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/recorder.dart';
import '../domain/calendar.dart';
import '../domain/coverage.dart';
import '../domain/money.dart';
import 'recap_screen.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// Where today's payments came from, and whether the bank balance agrees.
class CoverageCard extends StatelessWidget {
  const CoverageCard({required this.controller, this.recap, super.key});
  final LedgerController controller;

  /// Lets the balance be said. Null where nothing can be recorded.
  final RecapTools? recap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(controller.data.language);
    final coverage = coverageOf(controller.ledger, IstDay.of(controller.clock()));
    final balances = controller.data.balances;
    String tally(Tally t) => s.coverageTally(t.count, formatPaise(t.paise));
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.coverageTitle, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          if (coverage.bySource.isEmpty) Text(s.coverageNone),
          for (final MapEntry(key: source, value: sum) in coverage.bySource.entries)
            Ends(children: [Text(s.sourceName(source)), Text(tally(sum))]),
          if (coverage.held.count > 0)
            DefaultTextStyle.merge(
              style: const TextStyle(color: Quiet.amberInk),
              child: Ends(children: [Text(s.coverageHeld), Text(tally(coverage.held))]),
            ),
          const SizedBox(height: 10),
          if (balances.length == 1) Text(s.balanceFirst(formatPaise(balances.single.paise))),
          if (balances case [final before, final now])
            Semantics(
              liveRegion: true,
              child: _Gap(
                s,
                unexplainedPaise(before: before, now: now, ledger: controller.ledger),
                '${s.shortDate(IstDay.of(before.at))}, ${istTime(before.at)}',
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _checkBalance(context, controller, recap),
              icon: const Icon(Icons.account_balance_outlined),
              label: Text(s.checkBalance),
            ),
          ),
        ],
      ),
    );
  }
}

class _Gap extends StatelessWidget {
  const _Gap(this.strings, this.paise, this.since);
  final Strings strings;
  final int paise;
  final String since;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        paise == 0
            ? strings.balanceFits(since)
            : paise > 0
            ? strings.balanceGap(formatPaise(paise), since)
            : strings.balanceMore(formatPaise(-paise), since),
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: paise == 0 ? Quiet.forest : Quiet.amberInk,
        ),
      ),
      Text(strings.balanceLeavesOut, style: const TextStyle(color: Quiet.muted)),
    ],
  );
}

Future<void> _checkBalance(BuildContext context, LedgerController controller, RecapTools? recap) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Quiet.canvas,
      builder: (_) => _BalanceSheet(controller, recap),
    );

class _BalanceSheet extends StatefulWidget {
  const _BalanceSheet(this.controller, this.recap);
  final LedgerController controller;
  final RecapTools? recap;

  @override
  State<_BalanceSheet> createState() => _BalanceSheetState();
}

class _BalanceSheetState extends State<_BalanceSheet> with SavesChanges<_BalanceSheet> {
  final _balance = TextEditingController();
  var _unclear = false;

  @override
  void dispose() {
    _balance.dispose();
    super.dispose();
  }

  Future<void> _say() async {
    final paise = await Navigator.of(context).push(
      MaterialPageRoute<int>(
        builder: (_) => RecapScreen.balance(controller: widget.controller, tools: widget.recap!),
      ),
    );
    if (paise == null || !mounted) return;
    setState(() {
      _unclear = false;
      _balance.text = paise % 100 == 0
          ? '${paise ~/ 100}'
          : '${paise ~/ 100}.${'${paise % 100}'.padLeft(2, '0')}';
    });
  }

  Future<void> _save() async {
    // An empty account is a balance too.
    final empty = RegExp(r'^\s*₹?\s*0+(\.0{1,2})?\s*$').hasMatch(latinDigits(_balance.text));
    final paise = empty ? 0 : parseRupees(_balance.text);
    if (paise == null) {
      setState(() => _unclear = true);
      return;
    }
    if (await store(() => widget.controller.checkBalance(paise)) && mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _forget(Strings s) async {
    if (!await store(widget.controller.forgetBalances) || !mounted) return;
    showUndo(context, s.balancesForgotten, widget.controller);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(widget.controller.data.language);
    final canSay = widget.recap != null && widget.controller.assistantConsent != null;
    return guardSave(
      Padding(
        padding: EdgeInsets.fromLTRB(20, 24, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s.checkBalance, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 6),
              Text(s.balanceDetail),
              const SizedBox(height: 14),
              TextField(
                controller: _balance,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onSubmitted: (_) => _save(),
                decoration: InputDecoration(
                  labelText: s.balanceNow,
                  prefixText: '₹ ',
                  errorText: _unclear ? s.balanceUnclear : null,
                ),
              ),
              if (canSay)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _say,
                    icon: const Icon(Icons.mic_none),
                    label: Text(s.balanceSay),
                  ),
                ),
              const SizedBox(height: 14),
              if (saveFailed) SaveFailed(s.saveFailed),
              FilledButton(onPressed: _save, child: Text(s.balanceSave)),
              if (widget.controller.data.balances.isNotEmpty)
                TextButton(onPressed: () => _forget(s), child: Text(s.balancesForget)),
            ],
          ),
        ),
      ),
    );
  }
}
