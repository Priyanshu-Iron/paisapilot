import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../assistant/gateway.dart';
import 'privacy.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// Where a person connects the assistant, switches it on or off, checks it and disconnects.
///
/// Showing this sends nothing. Connecting and checking each make one request, and disconnecting
/// makes none. Rebuilt by its parent whenever [controller] changes.
class AssistantSettings extends StatefulWidget {
  const AssistantSettings({required this.controller, super.key});
  final LedgerController controller;

  @override
  State<AssistantSettings> createState() => _AssistantSettingsState();
}

class _AssistantSettingsState extends State<AssistantSettings> {
  var _checking = false;

  LedgerController get _controller => widget.controller;

  /// Runs [change], and says so if it couldn't be saved.
  Future<void> _try(Future<void> Function() change) async {
    final session = _controller.generation;
    if (_controller.erasing) return;
    try {
      await change();
    } on Object {
      if (!mounted || _controller.erasing || session != _controller.generation) return;
      showMessage(context, Strings.of(_controller.data.language).saveFailed);
    }
  }

  Future<void> _check(AssistantConnection assistant) async {
    setState(() => _checking = true);
    try {
      await assistant.check();
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _disconnect(Strings s) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => Speech(
        s.safety,
        child: AlertDialog(
          scrollable: true,
          title: Text(s.disconnectTitle),
          content: Text(s.disconnectDetail),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(s.keepConnected),
            ),
            TextButton(onPressed: () => Navigator.of(context).pop(true), child: Text(s.disconnect)),
          ],
        ),
      ),
    );
    if (sure == true && mounted) await _try(_controller.disconnectAssistant);
  }

  String _status(Strings s, AssistantConnection? assistant) {
    if (assistant == null) return s.assistantOff;
    if (_checking) return s.checkingGateway;
    final problem = assistant.problem;
    if (!assistant.hasCode) {
      return problem == null ? s.assistantNotSetUp(assistant.host) : s.assistantTrouble(problem);
    }
    if (!_controller.data.aiEnabled) return s.assistantSwitchedOff;
    if (problem != null) return s.assistantTrouble(problem);
    return assistant.answered ? s.assistantWorking : s.assistantUnchecked;
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(_controller.data.language);
    final assistant = _controller.assistant;
    final connected = _controller.hasAssistant;
    final on = connected && _controller.data.aiEnabled;
    // The code may still be on this device even though it can't be used.
    final leftover = const {
      AiProblem.codeUnreadable,
      AiProblem.codeStuck,
    }.contains(assistant?.problem);
    final status = Semantics(
      liveRegion: true,
      child: Text(_status(s, assistant), style: const TextStyle(fontWeight: FontWeight.w600)),
    );
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (connected)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.assistant),
              subtitle: status,
              value: on,
              onChanged: (value) => _try(() => _controller.setAiEnabled(value)),
            )
          else ...[
            Text(s.assistant, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            status,
          ],
          if (assistant != null) ...[
            const SizedBox(height: 8),
            Text(s.assistantConsent),
            PrivacyLink(s),
            const SizedBox(height: 8),
            if (!connected && !leftover)
              FilledButton(
                onPressed: () => connectWithCode(context, _controller),
                child: Text(s.connect),
              ),
            if (on)
              TextButton(
                onPressed: _checking ? null : () => _check(assistant),
                child: Text(s.checkConnection),
              ),
            if (connected || leftover)
              TextButton(onPressed: () => _disconnect(s), child: Text(s.disconnect)),
          ],
        ],
      ),
    );
  }
}

/// Asks for an access code and checks it with the gateway.
Future<void> connectWithCode(BuildContext context, LedgerController controller) {
  final s = Strings.of(controller.data.language);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Quiet.canvas,
    builder: (_) => Speech(
      s.safety,
      child: _ConnectSheet(controller: controller, strings: s),
    ),
  );
}

class _ConnectSheet extends StatefulWidget {
  const _ConnectSheet({required this.controller, required this.strings});
  final LedgerController controller;
  final Strings strings;

  @override
  State<_ConnectSheet> createState() => _ConnectSheetState();
}

class _ConnectSheetState extends State<_ConnectSheet> {
  final _code = TextEditingController();
  var _checking = false;
  AiProblem? _problem;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    setState(() {
      _checking = true;
      _problem = null;
    });
    AiProblem? problem;
    try {
      problem = await widget.controller.connectAssistant(_code.text);
    } on Object {
      problem = AiProblem.codeNotSaved;
    }
    if (!mounted) return;
    setState(() {
      _checking = false;
      _problem = problem;
    });
    if (problem == null) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return PopScope<void>(
      // Closing the sheet during the check cancels it at once, however it is closed.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _checking) widget.controller.assistant!.release();
      },
      child: SafeArea(child: _form(s)),
    );
  }

  Widget _form(Strings s) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 24, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.connect, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 6),
          EnglishNote(s),
          Text(s.codeDetail(widget.controller.assistant!.host)),
          const SizedBox(height: 6),
          Text(kIsWeb ? s.codeKeptInPage : s.codeKeptOnDevice),
          const SizedBox(height: 14),
          TextField(
            controller: _code,
            enabled: !_checking,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            decoration: InputDecoration(labelText: s.codeLabel, errorMaxLines: 6),
          ),
          if (_checking || _problem != null) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Text(_checking ? s.checkingGateway : s.assistantProblem(_problem!)),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(onPressed: _checking ? null : _connect, child: Text(s.checkAndConnect)),
          const SizedBox(height: 8),
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s.cancel)),
        ],
      ),
    );
  }
}
