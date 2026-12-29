import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../assistant/gateway.dart';
import '../assistant/own_key.dart';
import '../demo/pretend_sarvam.dart';
import '../demo/pretending.dart';
import '../demo/words.dart';
import '../domain/ai_route.dart';
import 'privacy.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// Lets a person pick between a free trial, their own Sarvam key and staying offline.
///
/// Setup and Settings share it. Showing it sends nothing. Switching between things that are
/// already set up sends nothing either. Only starting a trial or checking one makes a request.
/// Rebuilt by its parent whenever [controller] changes.
class AiChoice extends StatefulWidget {
  const AiChoice({required this.controller, super.key});
  final LedgerController controller;

  @override
  State<AiChoice> createState() => _AiChoiceState();
}

class _AiChoiceState extends State<AiChoice> {
  var _checking = false;

  LedgerController get _controller => widget.controller;

  Future<void> _check(AssistantConnection assistant) async {
    setState(() => _checking = true);
    try {
      await assistant.check();
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _eraseKey(Strings s) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => Speech(
        s.safety,
        child: AlertDialog(
          scrollable: true,
          title: Text(s.keyEraseTitle),
          content: Text(s.keyEraseDetail),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(s.keyKeep)),
            TextButton(onPressed: () => Navigator.of(context).pop(true), child: Text(s.keyErase)),
          ],
        ),
      ),
    );
    if (sure == true && mounted) await _try(context, _controller, _controller.eraseOwnKey);
  }

  String _trialStatus(Strings s, AssistantConnection assistant) {
    if (_checking) return s.checkingGateway;
    if (assistant.trialOver) return s.trialOver;
    if (assistant.problem case final problem?) return s.assistantTrouble(problem);
    if (!assistant.hasCode) return s.trialDetail(assistant.host);
    // A code from a build for testers.
    if (!assistant.isTrial) return s.assistantUnchecked;
    return switch (assistant.trialLeft) {
      final left? => s.trialLeft(left),
      null => s.trialUnchecked,
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(_controller.data.language);
    final active = _controller.activeRoute;
    final assistant = _controller.assistant;
    final ownKey = _controller.ownKey;
    final trying = active == AiRoute.gateway;
    return RadioGroup<AiRoute?>(
      groupValue: active,
      onChanged: (route) => switch (route) {
        AiRoute.gateway => useTrial(context, _controller),
        AiRoute.ownKey => useOwnKey(context, _controller),
        null => goOffline(context, _controller),
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DemoNote(s, (w) => w.sarvam, aboutSarvam: true),
          if (assistant != null && (assistant.offersTrial || assistant.hasCode))
            _Way(
              route: AiRoute.gateway,
              title: s.trialTitle,
              detail: _trialStatus(s, assistant),
              actions: [
                if (trying && !assistant.trialOver)
                  TextButton(
                    onPressed: _checking ? null : () => _check(assistant),
                    child: Text(s.trialCheck),
                  ),
                // Each of these leaves a code or pass here that is no use, and in the way of a
                // new trial. A used-up trial isn't one of them.
                if (const {
                  AiProblem.codeUnreadable,
                  AiProblem.codeStuck,
                  AiProblem.codeRefused,
                  AiProblem.trialEnded,
                }.contains(assistant.problem))
                  TextButton(
                    onPressed: () => _try(context, _controller, _controller.disconnectAssistant),
                    child: Text(s.disconnect),
                  ),
              ],
            ),
          if (ownKey != null)
            _Way(
              route: AiRoute.ownKey,
              title: s.keyTitle,
              detail: switch (ownKey.problem) {
                final problem? => s.assistantTrouble(problem),
                _ when !ownKey.hasKey => s.keyDetail,
                _ => ownKey.answered ? s.keyWorking : s.keySaved,
              },
              actions: [
                if (ownKey.hasKey ||
                    const {AiProblem.keyUnreadable, AiProblem.keyStuck}.contains(ownKey.problem))
                  TextButton(onPressed: () => _eraseKey(s), child: Text(s.keyErase)),
              ],
            ),
          _Way(route: null, title: s.offlineMode, detail: s.offlineModeDetail),
          Text(s.aiPromise),
          PrivacyLink(s),
        ],
      ),
    );
  }
}

class _Way extends StatelessWidget {
  const _Way({
    required this.route,
    required this.title,
    required this.detail,
    this.actions = const [],
  });

  final AiRoute? route;
  final String title;
  final String detail;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RadioListTile<AiRoute?>(
          contentPadding: EdgeInsets.zero,
          value: route,
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Semantics(liveRegion: true, child: Text(detail)),
        ),
        ...actions,
      ],
    ),
  );
}

/// Takes the place of an Ask button once the free trial has nothing left.
class TrialOverPanel extends StatelessWidget {
  const TrialOverPanel({required this.controller, super.key});
  final LedgerController controller;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(controller.data.language);
    final ownKey = controller.ownKey != null;
    return Speech(
      s.safety,
      child: Panel(
        color: Quiet.sage,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(ownKey ? s.trialOver : s.trialOverOffline),
            const SizedBox(height: 12),
            if (ownKey) ...[
              FilledButton(
                onPressed: () => useOwnKey(context, controller),
                child: Text(s.keyTitle),
              ),
              const SizedBox(height: 8),
            ],
            TextButton(onPressed: () => goOffline(context, controller), child: Text(s.offlineMode)),
          ],
        ),
      ),
    );
  }
}

/// Runs [change], and says so if it couldn't be saved.
Future<void> _try(
  BuildContext context,
  LedgerController controller,
  Future<void> Function() change, {
  String Function(Strings)? failure,
}) async {
  final session = controller.generation;
  if (controller.erasing) return;
  try {
    await change();
  } on Object {
    if (!context.mounted || controller.erasing || session != controller.generation) return;
    final s = Strings.of(controller.data.language);
    showMessage(context, failure?.call(s) ?? s.saveFailed);
  }
}

Future<void> goOffline(BuildContext context, LedgerController controller) =>
    _try(context, controller, () => controller.setAiEnabled(false));

/// Switches to the trial, or offers to start one.
Future<void> useTrial(BuildContext context, LedgerController controller) => _use(
  context,
  controller,
  AiRoute.gateway,
  ready: controller.assistant!.hasCode,
  sheet: (s) => _TrialSheet(assistant: controller.assistant!, strings: s),
);

/// Switches to the saved key, or asks for one.
Future<void> useOwnKey(BuildContext context, LedgerController controller) => _use(
  context,
  controller,
  AiRoute.ownKey,
  ready: controller.ownKey!.hasKey,
  sheet: (s) => _KeySheet(ownKey: controller.ownKey!, strings: s),
);

/// Switches to [route], first opening [sheet] to get its pass or key unless that is [ready].
///
/// The sheet only stores the secret. Switching waits until it has closed, so Cancel can never
/// come too late to undo everything the sheet did.
Future<void> _use(
  BuildContext context,
  LedgerController controller,
  AiRoute route, {
  required bool ready,
  required Widget Function(Strings) sheet,
}) async {
  if (!ready) {
    final s = Strings.of(controller.data.language);
    final stored = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Quiet.canvas,
      builder: (_) => Speech(s.safety, child: sheet(s)),
    );
    if (stored != true || !context.mounted) return;
  }
  await _try(
    context,
    controller,
    () => controller.useRoute(route),
    failure: ready ? null : (s) => s.savedNotSwitched,
  );
}

class _TrialSheet extends StatefulWidget {
  const _TrialSheet({required this.assistant, required this.strings});
  final AssistantConnection assistant;
  final Strings strings;

  @override
  State<_TrialSheet> createState() => _TrialSheetState();
}

class _TrialSheetState extends State<_TrialSheet> {
  var _asking = false;
  AiProblem? _problem;

  Future<void> _start() async {
    setState(() {
      _asking = true;
      _problem = null;
    });
    final problem = await widget.assistant.startTrial();
    if (!mounted) return;
    setState(() {
      _asking = false;
      _problem = problem;
    });
    if (problem == null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final host = widget.assistant.host;
    return PopScope<bool>(
      // Closing the sheet cancels the request at once, however it is closed.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _asking) widget.assistant.release();
      },
      child: _Sheet(
        title: s.trialStart,
        strings: s,
        note: DemoNote(s, (w) => w.sarvam, aboutSarvam: true),
        details: [s.trialAsks(host), s.trialLimits, s.aiPromise],
        status: _asking
            ? s.checkingGateway
            : _problem == null
            ? null
            : s.assistantProblem(_problem!),
        action: s.trialGet,
        onAction: _asking ? null : _start,
        cancel: s.cancel,
      ),
    );
  }
}

class _KeySheet extends StatefulWidget {
  const _KeySheet({required this.ownKey, required this.strings});
  final OwnKeyConnection ownKey;
  final Strings strings;

  @override
  State<_KeySheet> createState() => _KeySheetState();
}

class _KeySheetState extends State<_KeySheet> {
  final _key = TextEditingController();
  var _saving = false;
  AiProblem? _problem;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  /// The browser demo has no box to type a key into, so nobody can give it a real one.
  Future<void> _save({required bool pretend}) async {
    setState(() => _saving = true);
    final problem = await widget.ownKey.save(pretend ? PretendSarvam.key : _key.text);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _problem = problem;
    });
    if (problem == null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final pretend = Pretending.ofSarvam(context);
    return PopScope<bool>(
      // Closing the sheet while the key is being stored takes it back out, however it is closed.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _saving) widget.ownKey.release();
      },
      child: _Sheet(
        title: s.keyTitle,
        strings: s,
        note: DemoNote(s, (w) => w.key, aboutSarvam: true),
        details: [s.keySource, s.keyKept, s.keyUntested, s.keyCaution],
        field: pretend
            ? null
            : TextField(
                controller: _key,
                enabled: !_saving,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                enableIMEPersonalizedLearning: false,
                decoration: InputDecoration(labelText: s.keyLabel, errorMaxLines: 6),
              ),
        status: _problem == null ? null : s.assistantProblem(_problem!),
        action: pretend ? DemoWords.of(s).useKey : s.keySave,
        onAction: _saving ? null : () => _save(pretend: pretend),
        cancel: s.cancel,
      ),
    );
  }
}

class _Sheet extends StatelessWidget {
  const _Sheet({
    required this.strings,
    required this.title,
    required this.note,
    required this.details,
    required this.status,
    required this.action,
    required this.onAction,
    required this.cancel,
    this.field,
  });

  final Strings strings;
  final String title;
  final DemoNote note;
  final List<String> details;
  final Widget? field;
  final String? status;
  final String action;
  final VoidCallback? onAction;
  final String cancel;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 24, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineMedium!.copyWith(height: 1.35)),
          const SizedBox(height: 8),
          EnglishNote(strings),
          note,
          for (final detail in details)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(detail)),
          if (field case final field?) ...[const SizedBox(height: 14), field],
          if (status case final status?) ...[
            const SizedBox(height: 10),
            Semantics(liveRegion: true, child: Text(status)),
          ],
          PrivacyLink(strings),
          const SizedBox(height: 8),
          FilledButton(onPressed: onAction, child: Text(action)),
          const SizedBox(height: 8),
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(cancel)),
        ],
      ),
    ),
  );
}
