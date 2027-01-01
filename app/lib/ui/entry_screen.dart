import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../assistant/classify_client.dart';
import '../demo/pretending.dart';
import '../demo/words.dart';
import '../discovery/upi_discovery.dart';
import '../domain/calendar.dart';
import '../domain/entry.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import '../domain/savings.dart';
import 'ai_choice.dart';
import 'edit_entry_sheet.dart';
import 'paid_via_field.dart';
import 'send_sheet.dart';
import 'reading_editor.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

Future<void> openEntry(
  BuildContext context,
  LedgerController controller,
  String id, {
  UpiDiscovery? discovery,
}) {
  // An earlier message would cover the buttons on this screen.
  ScaffoldMessenger.of(context).clearSnackBars();
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: readOnlyPage,
      builder: (_) => EntryScreen(controller: controller, id: id, discovery: discovery),
    ),
  );
}

/// One entry, with whatever the ledger still needs to know about it.
class EntryScreen extends StatelessWidget {
  const EntryScreen({required this.controller, required this.id, this.discovery, super.key});
  final LedgerController controller;
  final String id;

  /// Finds the UPI apps on this phone, for Paid via.
  final UpiDiscovery? discovery;

  @override
  Widget build(BuildContext context) => Speech(
    Strings.of(controller.data.language),
    child: Scaffold(
      appBar: AppBar(title: Text(Strings.of(controller.data.language).transaction)),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final s = Strings.of(controller.data.language);
          final item = controller.ledger[id];
          // Gone after an undo or erase.
          if (item == null) return Center(child: Text(s.entryRemoved));
          return ScreenBody(
            children: [
              Speech(
                s,
                child: _Header(
                  item,
                  s,
                  controller.clock(),
                  reporters: reportingBanks(controller, id),
                  // The question about an unclear reading has its own button for this.
                  onEdit: item.review == ReviewReason.shakyReading
                      ? null
                      : () => showEditEntry(context, controller, id, discovery: discovery),
                ),
              ),
              if (item.state == EntryState.notSpending || item.state == EntryState.counted)
                Speech(
                  s,
                  child: ExpansionTile(
                    key: ValueKey(item.state),
                    title: Text(s.changeType),
                    children: [_typeChoice(item, s)],
                  ),
                ),
              ...switch (item.review) {
                ReviewReason.possibleDuplicate => [_DuplicateChoice(controller, item)],
                ReviewReason.unclearType ||
                ReviewReason.conflictingDetails => [Speech(s, child: _typeChoice(item, s))],
                ReviewReason.shakyReading => [Speech(s, child: _ShakyChoice(controller, item, s))],
                ReviewReason.unclearStatus => [_wentThrough(s, s.checkStatus)],
                // Its second alert may never come.
                null when item.state == EntryState.pending => [_wentThrough(s, s.isPending)],
                null when item.state == EntryState.notSpending => [
                  Speech(s, child: Text(s.notSpent)),
                ],
                ReviewReason.unmatchedRefund => [
                  Text(s.refundTitle, style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 6),
                  Text(s.refundDetail),
                  const SizedBox(height: 18),
                  _OrderChoice(controller, item),
                ],
                ReviewReason.uncategorised || null when item.state == EntryState.counted => [
                  _CategoryChoice(
                    controller,
                    item,
                    key: ValueKey((item.category, controller.assistantRevision(id))),
                  ),
                  if (flexibleCategories.contains(item.category)) _OneOff(controller, item),
                ],
                null when item.state == EntryState.refunded => [
                  Text(_explain(item, s)),
                  const SizedBox(height: 8),
                  if (controller.ledger[item.relatedId!] case final order?)
                    EntryRow(
                      strings: s,
                      item: order,
                      showDate: true,
                      onTap: () =>
                          openEntry(context, controller, order.entry.id, discovery: discovery),
                    ),
                  if (item.entry.refundOf != null || controller.ledger.ordersFor(id).length > 1)
                    ExpansionTile(
                      title: Text(s.whichOrder),
                      children: [_OrderChoice(controller, item)],
                    ),
                ],
                _ => [Text(_explain(item, s))],
              },
              // The question about an unclear reading has its own button for this.
              if (_wasFound(item.entry) && item.review != ReviewReason.shakyReading ||
                  controller.canDismiss(id))
                Speech(
                  s,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: TextButton.icon(
                      onPressed: () async {
                        final alert = item.entry.source == EntrySource.alert;
                        await (alert ? controller.dismissAlert(id) : controller.removeEntry(id));
                        if (!context.mounted) return;
                        showUndo(context, alert ? s.entryRemoved : s.typeSaved, controller);
                        Navigator.of(context).pop();
                      },
                      icon: const Icon(Icons.delete_outline),
                      label: Text(
                        item.entry.source == EntrySource.alert ? s.notTransaction : s.shakyRemove,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );

  /// Whether this was read from a file or heard, so it may not be a payment at all.
  static bool _wasFound(Entry e) => switch (e.source) {
    EntrySource.screenshot ||
    EntrySource.statement ||
    EntrySource.voice ||
    EntrySource.message => true,
    EntrySource.alert || EntrySource.manual || EntrySource.import => false,
  };

  Widget _wentThrough(Strings s, String detail) => Speech(
    s,
    child: _Question(
      title: s.wentThrough,
      detail: detail,
      choices: {
        s.succeeded: () => controller.clarifyStatus(id, EntryStatus.settled),
        s.didFail: () => controller.clarifyStatus(id, EntryStatus.failed),
      },
      controller: controller,
    ),
  );

  Widget _typeChoice(ResolvedEntry item, Strings s) {
    final conflict = item.review == ReviewReason.conflictingDetails;
    final confirm = conflict || (item.entry.userStatus ?? item.entry.status) == EntryStatus.unknown;
    final amounts = conflict || item.entry.userAmountPaise != null
        ? controller.ledger.recordedAmounts(id)
        : const <int, EntrySource>{};
    int? selected = item.entry.userAmountPaise;
    Future<void> choose(EntryKind kind) =>
        controller.clarifyKind(id, kind, confirmSuccess: confirm, confirmedAmount: selected);
    final question = _Question(
      title: s.chooseType,
      detail: conflict && amounts.length < 2 ? s.conflictHelp : s.typeHelp,
      choices: {
        s.gotMoney: () => choose(EntryKind.income),
        s.sentMoney: () => choose(EntryKind.transfer),
        s.bought: () => choose(EntryKind.expense),
        // A statement shows a refund as money in, like any other.
        if (item.entry.kind == EntryKind.refund ||
            item.entry.direction == PaymentDirection.incoming)
          s.refundType: () => choose(EntryKind.refund),
        if (confirm) s.didFail: () => controller.clarifyStatus(id, EntryStatus.failed),
      },
      // A purchase goes on to its category, and a refund to its order if that isn't clear.
      staysFor: (label) =>
          label == s.bought ||
          label == s.refundType && controller.ledger[id]?.review == ReviewReason.unmatchedRefund,
      controller: controller,
    );
    if (amounts.length < 2) return question;
    return StatefulBuilder(
      builder: (context, redraw) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.amountInRupees, style: Theme.of(context).textTheme.titleMedium),
          Text(s.conflictHelp),
          for (final MapEntry(:key, :value) in amounts.entries)
            Align(
              alignment: Alignment.centerLeft,
              child: ChoiceChip(
                selected: selected == key,
                label: Text('${s.sourceName(value)} · ${formatPaise(key)}'),
                onSelected: (_) => redraw(() => selected = key),
              ),
            ),
          const SizedBox(height: 12),
          if (selected != null) question,
        ],
      ),
    );
  }

  static String _explain(ResolvedEntry item, Strings s) => switch (item.state) {
    EntryState.refunded => s.takenOff(s.categoryName(item.category!)),
    EntryState.duplicate => s.isDuplicate,
    EntryState.merged => s.isMerged,
    EntryState.pending => s.isPending,
    EntryState.failed => s.isFailed,
    EntryState.notSpending => s.notSpent,
    EntryState.counted || EntryState.held => '',
  };
}

class _Header extends StatelessWidget {
  const _Header(this.item, this.s, this.now, {required this.reporters, required this.onEdit});

  /// See [reportingBanks].
  final List<String> reporters;
  final VoidCallback? onEdit;
  final Strings s;
  final DateTime now;
  final ResolvedEntry item;

  @override
  Widget build(BuildContext context) {
    final e = item.entry;
    final from = switch (e.source) {
      EntrySource.manual => s.sourceName(EntrySource.manual),
      EntrySource.alert => s.fromAlert,
      EntrySource.import => s.importedByYou,
      EntrySource.screenshot => s.fromScreenshot,
      EntrySource.voice => s.fromVoice,
      EntrySource.statement => s.fromStatement,
      EntrySource.message => s.fromMessage,
    };
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            e.merchant == unknownPayee ? s.partyUnknown : e.merchant,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (e.recordedMerchant != unknownPayee && e.recordedKey != e.merchantKey)
            Text(
              '${s.recordedAs} ${e.recordedMerchant}',
              style: const TextStyle(color: Quiet.muted),
            ),
          if (e.source == EntrySource.alert) ...[
            if (transactionType(item, s) case final label?) Text(label),
            if (e.paymentPlatform != PaymentPlatform.unknown)
              Text(e.actualApp ?? s.platform(e.paymentPlatform))
            else if (e.instrument == PaymentInstrument.upi)
              const Text('UPI'),
            if (e.reference case final ref?) Text('${s.paymentRef} $ref'),
          ] else if (e.paymentPlatform != PaymentPlatform.unknown)
            Text(s.paidVia(e.paymentApp ?? s.platform(e.paymentPlatform))),
          for (final bank in reporters) Text(s.reportedBy(bank)),
          Text(formatPaise(e.amountPaise), style: amountStyle.copyWith(fontSize: 34)),
          Text(
            '${IstDay.of(e.at).labelAt(now, s.dates)}${e.timeKnown ? ', ${istTime(e.at)}' : ''} · $from',
            style: const TextStyle(color: Quiet.muted),
          ),
          if (onEdit != null) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
              label: Text(s.edit),
            ),
          ],
        ],
      ),
    );
  }
}

class _Question extends StatelessWidget {
  const _Question({
    required this.title,
    required this.detail,
    required this.choices,
    required this.controller,
    this.staysFor,
  });

  final String title;
  final String detail;
  final Map<String, Future<void> Function()> choices;
  final LedgerController controller;

  /// Whether a choice, once made, leads to another question about the same entry.
  final bool Function(String label)? staysFor;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 6),
      Text(detail),
      const SizedBox(height: 18),
      for (final MapEntry(key: label, value: choose) in choices.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: OutlinedButton(
            onPressed: () async {
              await choose();
              if (!context.mounted) return;
              showUndo(context, Strings.of(controller.data.language).typeSaved, controller);
              if (!(staysFor?.call(label) ?? false)) Navigator.of(context).pop();
            },
            child: Text(label),
          ),
        ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(Strings.of(controller.data.language).later),
      ),
    ],
  );
}

/// Lets the person say which purchase a refund is for. The app never picks between them.
class _OrderChoice extends StatefulWidget {
  const _OrderChoice(this.controller, this.item);
  final LedgerController controller;
  final ResolvedEntry item;

  @override
  State<_OrderChoice> createState() => _OrderChoiceState();
}

class _OrderChoiceState extends State<_OrderChoice> {
  static const _few = 5;
  var _all = false;

  Future<void> _then(Future<void> Function() change) async {
    final s = Strings.of(widget.controller.data.language);
    try {
      await change();
    } on Object {
      if (mounted) showMessage(context, s.saveFailed);
      return;
    }
    if (!mounted) return;
    showUndo(context, s.typeSaved, widget.controller);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final s = Strings.of(controller.data.language);
    final id = widget.item.entry.id;
    final orders = controller.ledger.ordersFor(id);
    final shown = _all ? orders : orders.take(_few).toList();
    String label(ResolvedEntry r) =>
        '${s.shortDate(IstDay.of(r.entry.at))} · '
        '${r.entry.merchant == unknownPayee ? s.partyUnknown : r.entry.merchant} · '
        '${formatPaise(r.entry.amountPaise)}';
    // The time only helps where the rest is the same.
    final seen = <String, int>{};
    for (final r in orders) {
      seen.update(label(r), (n) => n + 1, ifAbsent: () => 1);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (orders.isNotEmpty && widget.item.state == EntryState.held) ...[
          Text(s.whichOrder, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
        ],
        for (final r in shown)
          if (r.entry.id != widget.item.relatedId)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: OutlinedButton(
                onPressed: () => _then(() => controller.matchRefund(id, r.entry.id)),
                child: Text(
                  '${label(r)}'
                  '${seen[label(r)]! > 1 && r.entry.timeKnown ? ' · ${istTime(r.entry.at)}' : ''}',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        if (shown.length < orders.length)
          TextButton(onPressed: () => setState(() => _all = true), child: Text(s.viewAll)),
        TextButton(
          onPressed: () => _then(() => controller.clarifyKind(id, EntryKind.income)),
          child: Text(s.leaveOut),
        ),
        if (widget.item.state == EntryState.held)
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s.later)),
      ],
    );
  }
}

/// Lets the person say whether a purchase belongs to a habit.
class _OneOff extends StatelessWidget {
  const _OneOff(this.controller, this.item);
  final LedgerController controller;
  final ResolvedEntry item;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(controller.data.language);
    final automatic = item.entry.userOneOff == null;
    final outlier =
        automatic &&
        !item.oneOff &&
        costlyOneOffs(controller.ledger, now: controller.clock()).contains(item.entry.id);
    final explanation = outlier
        ? s.oneOffCostly
        : automatic && item.oneOff
        ? s.oneOffDurable
        : item.oneOff
        ? s.oneOffChosen
        : s.oneOffNot;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Panel(
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(s.oneOff),
          subtitle: Text('$explanation ${s.stillSpending}'),
          value: item.oneOff || outlier,
          onChanged: (on) async {
            await controller.markOneOff(item.entry.id, on);
            if (!context.mounted) return;
            showUndo(context, on ? s.oneOffOut : s.oneOffIn, controller);
          },
        ),
      ),
    );
  }
}

/// For a payment that Sarvam didn't read or hear clearly.
class _ShakyChoice extends StatelessWidget {
  const _ShakyChoice(this.controller, this.item, this.s);
  final LedgerController controller;
  final ResolvedEntry item;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    final e = item.entry;
    Future<void> settle(Future<void> Function() change) async {
      await change();
      if (!context.mounted) return;
      showUndo(context, s.typeSaved, controller);
      Navigator.of(context).pop();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s.shakyTitle, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 6),
        Text(s.shakyHelp),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: () => settle(() => controller.confirmReading(e.id)),
          child: Text(s.shakyRight),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: () async {
            final fix = await editReading(
              context,
              amountPaise: e.amountPaise,
              payee: e.merchant,
              at: e.at,
              timeKnown: e.timeKnown,
              now: controller.clock(),
            );
            if (fix == null) return;
            await settle(
              () => controller.confirmReading(
                e.id,
                amountPaise: fix.amountPaise,
                merchant: fix.payee,
                at: fix.at,
                timeKnown: fix.timeKnown,
              ),
            );
          },
          child: Text(s.shakyFix),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: () => settle(() => controller.removeEntry(e.id)),
          child: Text(s.shakyRemove),
        ),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s.later)),
      ],
    );
  }
}

class _DuplicateChoice extends StatelessWidget {
  const _DuplicateChoice(this.controller, this.item);
  final LedgerController controller;
  final ResolvedEntry item;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(controller.data.language);
    final match = controller.ledger[item.relatedId!]!.entry;
    final period = Period.week(item.entry.at);
    final week = controller.ledger.summary(period).netPaise;
    final separate = controller.previewSeparate(item.entry.id);
    final refund = (item.entry.userKind ?? item.entry.kind) == EntryKind.refund;

    Widget choice(String label, String detail, int total, DuplicateDecision decision) => Panel(
      onTap: () async {
        await controller.decideDuplicate(item.entry.id, decision);
        if (!context.mounted) return;
        showUndo(context, s.savedWeekTotal(formatPaise(total)), controller);
        Navigator.of(context).pop();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.titleMedium!.copyWith(color: Quiet.teal)),
          Text(detail),
          const SizedBox(height: 6),
          Text(s.weekTotal(formatPaise(total)), style: amountStyle),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          refund ? s.oneOrTwoRefunds : s.oneOrTwoExpenses,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 6),
        Text(
          s.anotherRecord(
            formatPaise(match.amountPaise),
            match.merchant,
            s.shortDate(IstDay.of(match.at)),
            match.timeKnown ? istTime(match.at) : null,
          ),
        ),
        const SizedBox(height: 16),
        choice(s.markDuplicate, s.leaveRecordOut, week, DuplicateDecision.duplicate),
        choice(
          refund ? s.keepBothRefunds : s.keepBothExpenses,
          separate[item.entry.id]!.review == ReviewReason.unmatchedRefund
              ? s.refundNeedsPurchase
              : s.keepSeparate,
          separate.summary(period).netPaise,
          DuplicateDecision.separate,
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(Strings.of(controller.data.language).later),
        ),
      ],
    );
  }
}

class _CategoryChoice extends StatefulWidget {
  const _CategoryChoice(this.controller, this.item, {super.key});
  final LedgerController controller;
  final ResolvedEntry item;

  @override
  State<_CategoryChoice> createState() => _CategoryChoiceState();
}

class _CategoryChoiceState extends State<_CategoryChoice> {
  late Category? _manualChoice = widget.item.review == null ? widget.item.category : null;
  Category? get _choice =>
      _manualChoice ??
      switch (_answer) {
        AiSuggestion(:final category) => category,
        _ => switch (_newName) {
          final name? => widget.controller.categoryOf(name),
          null => null,
        },
      };
  var _remember = false;
  Strings get _strings => Strings.of(widget.controller.data.language);
  var _asking = false;
  AiOutcome? _answer;
  final _place = TextEditingController();

  /// The name in the field, or null if it says nothing new.
  String? get _newName {
    final name = cleanAppName(_place.text);
    return name == widget.item.entry.merchant ? null : name;
  }

  String get _payee => _newName ?? widget.item.entry.merchant;

  @override
  void dispose() {
    _place.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    final controller = widget.controller;
    final id = widget.item.entry.id;
    final revision = controller.assistantRevision(id);
    final selected = await choosePurpose(context, controller.hints);
    if (!mounted || selected == null || revision != controller.assistantRevision(id)) return;
    final preview = controller.previewFor(id, selected);
    if (preview == null) return;
    final journey = Journey.now(controller, '/v1/classify', preview.body);
    final approved = await confirmSend(
      context,
      title: preview.hints.length == 1 ? 'Send this word?' : 'Send these words?',
      body: preview.body,
      journey: journey,
      purpose:
          'It goes ${journey.via} to Sarvam 105B, which suggests a category. '
          'Only the words you picked are sent. Your ledger and alerts stay on this phone.',
    );
    if (!approved || !mounted) return;
    setState(() {
      _asking = true;
      _answer = null;
    });
    AiOutcome answer;
    try {
      answer = await widget.controller.send(preview);
    } on StateError {
      answer = const AiStale();
    }
    if (!mounted) return;
    setState(() {
      _asking = false;
      _answer = answer;
    });
  }

  Future<void> _save() async {
    final choice = _choice;
    final controller = widget.controller;
    final messenger = context;
    final id = widget.item.entry.id;
    final name = _newName;
    await (choice == null
        ? controller.editEntry(id, merchant: name)
        : controller.chooseCategory(
            id,
            choice,
            remember: _remember && canRememberPayee(_payee),
            name: name,
          ));
    if (!messenger.mounted) return;
    showUndo(
      messenger,
      choice == null ? _strings.typeSaved : _strings.savedIn(_strings.categoryName(choice)),
      controller,
    );
    Navigator.of(messenger).pop();
  }

  @override
  Widget build(BuildContext context) {
    final unknown = widget.item.review != null;
    final s = _strings;
    final entry = widget.item.entry;
    final payee = _payee;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(unknown ? s.whatFor : s.category, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 6),
        Text(
          unknown
              ? s.alreadyCounted
              : switch (widget.item.categoryFrom) {
                  CategorySource.wordList => s.pickedByName,
                  CategorySource.rememberedRule => s.pickedByRule,
                  _ => s.chosenByYou,
                },
        ),
        const SizedBox(height: 14),
        // Not if the person has already named it. Edit can still change that.
        if (entry.source != EntrySource.manual && entry.userMerchant == null) ...[
          // Otherwise a screen reader takes the question above for part of the field.
          Semantics(
            container: true,
            child: TextField(
              controller: _place,
              textCapitalization: TextCapitalization.words,
              maxLength: 40,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: s.optionalLabel(s.whereSpent),
                counterText: '',
              ),
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final name in widget.controller.namesFor(entry.id, _place.text))
                ActionChip(label: Text(name), onPressed: () => setState(() => _place.text = name)),
            ],
          ),
          const SizedBox(height: 14),
        ],
        if (_answer case final answer?) _Answer(answer),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final c in Category.choices)
              ChoiceChip(
                label: Text(s.categoryName(c)),
                selected: _choice == c,
                onSelected: (_) => setState(() => _manualChoice = c),
              ),
          ],
        ),
        // Payments without a name have nothing in common.
        if (canRememberPayee(payee))
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _remember,
            onChanged: (on) => setState(() => _remember = on ?? false),
            title: Text(s.always(payee)),
            subtitle: Text(s.alwaysNote),
          ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _choice == null && _newName == null || _asking ? null : _save,
          child: Text(s.saveCategory),
        ),
        if (unknown && widget.controller.trialOver) ...[
          const SizedBox(height: 18),
          TrialOverPanel(controller: widget.controller),
        ] else if (widget.controller.assistantRevision(widget.item.entry.id) != null) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _asking ? null : _ask,
            icon: _asking
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.assistant_outlined),
            label: Text(_asking ? 'Waiting for an answer' : 'Ask Sarvam'),
          ),
          const SizedBox(height: 6),
          const Text(
            'Choose words and preview them before sending.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Quiet.muted),
          ),
        ],
      ],
    );
  }
}

class _Answer extends StatelessWidget {
  const _Answer(this.answer);
  final AiOutcome answer;

  @override
  Widget build(BuildContext context) {
    final example = Pretending.ofSarvam(context) ? DemoWords.of(Strings.english) : null;
    final (title, detail) = switch (answer) {
      AiSuggestion(:final category, :final reason) when example != null => (
        '${example.exampleSuggestion}: ${category.label}',
        '${reason.text} Save it or pick another.',
      ),
      AiSuggestion(:final category, :final reason) => (
        'Sarvam suggests ${category.label}',
        '${reason.text} Save it or pick another.',
      ),
      AiUnsure(:final reason, :final guess) => (
        'Sarvam isn’t sure',
        '${guess == null ? '' : 'It may be ${guess.label}. '}${reason.text} Pick what fits.',
      ),
      AiFailed(:final problem) => ('No suggestion', '${problem.text} Pick a category yourself.'),
      AiStale() => ('This entry changed', 'The answer was ignored.'),
    };
    return Semantics(
      liveRegion: true,
      child: Panel(
        color: answer is AiSuggestion ? Quiet.mint : Quiet.sage,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            Text(detail),
            if (example != null && (answer is AiSuggestion || answer is AiUnsure))
              Text(example.answer, style: const TextStyle(color: Quiet.muted)),
          ],
        ),
      ),
    );
  }
}
