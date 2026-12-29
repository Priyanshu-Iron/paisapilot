import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/device_capture.dart';
import '../demo/pretending.dart';
import '../discovery/upi_discovery.dart';
import '../domain/goal.dart';
import '../domain/money.dart';
import '../domain/setup.dart';
import '../privacy_policy.dart' show privacyVersion;
import 'ai_choice.dart';
import 'brand.dart';
import 'capture_settings.dart';
import 'goal.dart';
import 'language_picker.dart';
import 'privacy.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

enum _Step { welcome, capture, alerts, ai, goal }

/// A few short pages for a ledger nobody has used yet. One of them asks how to use Sarvam, in a
/// build that can. Only the first has to be read: manual
/// entry is always one tap away, and nothing asks for permission by itself.
class SetupScreen extends StatefulWidget {
  const SetupScreen({
    required this.controller,
    required this.onDone,
    this.capture,
    this.discovery,
    this.startedOver = false,
    this.newsBuild,
    super.key,
  }) : assert(capture == null || discovery != null);

  final LedgerController controller;
  final VoidCallback onDone;

  /// Null on iPhone, where the app can't read payment alerts.
  final DeviceCapture? capture;

  /// Always set when [capture] is.
  final UpiDiscovery? discovery;

  /// The person has just erased everything.
  final bool startedOver;

  /// See [DeviceApp.newsBuild].
  final int? newsBuild;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> with SavesChanges<SetupScreen> {
  late final _session = widget.controller.generation;
  late var _step = widget.controller.data.setup != SetupStage.started
      ? _Step.welcome
      : (widget.capture?.status?.chosen.isNotEmpty ?? false)
      ? _Step.alerts
      : _Step.capture;
  late bool _showErased = widget.startedOver;
  var _manualFailed = false;
  var _captureStep = _Step.capture;

  bool get _asksAboutAi => widget.controller.offersAiChoice;
  _Step get _afterCapture => _asksAboutAi ? _Step.ai : _Step.goal;

  bool get _busy =>
      saving ||
      widget.controller.erasing ||
      (widget.capture?.busy ?? false) ||
      widget.controller.generation != _session;

  void _open(_Step step) {
    if (!mounted || _busy) return;
    setState(() {
      if (_step == _Step.capture || _step == _Step.alerts) _captureStep = _step;
      if (step != _Step.welcome) _showErased = false;
      _step = step;
      _manualFailed = false;
      saveFailed = false;
    });
  }

  void _back() => _open(switch (_step) {
    _Step.alerts => _Step.capture,
    _Step.ai => _captureStep,
    _Step.goal => _asksAboutAi ? _Step.ai : _captureStep,
    _ => _Step.welcome,
  });

  Future<void> _manual() async {
    if (!mounted || _busy) return;
    final capture = widget.capture;
    if (capture != null && capture.status?.chosen.isEmpty != true) {
      final cleared = await store(() => capture.forget());
      if (!mounted) return;
      if (!cleared) {
        setState(() {
          _manualFailed = true;
          saveFailed = false;
        });
        return;
      }
    }
    _open(_afterCapture);
  }

  Future<void> _start() async {
    if (!_busy && await store(widget.controller.startSetup)) _open(_Step.capture);
  }

  Future<void> _finish([SavingsGoal? goal]) async {
    if (_busy) return;
    if (await store(
          () => widget.controller.finishSetup(
            goal: goal,
            newsSeen: widget.newsBuild,
            privacySeen: privacyVersion,
          ),
        ) &&
        mounted &&
        widget.controller.generation == _session) {
      widget.onDone();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.controller, widget.capture]),
    builder: (context, _) {
      final s = Strings.of(widget.controller.data.language);
      final (name, page) = switch (_step) {
        _Step.welcome => ('${s.welcomeFirst} ${s.welcomeSecond}', _welcome(s)),
        _Step.capture || _Step.alerts => (s.captureTitle, _capture(s)),
        _Step.ai => (s.aiTitle, _ai(s)),
        _Step.goal => (s.setGoal, _goal(s)),
      };
      return PopScope<Object?>(
        canPop: !_busy && _step == _Step.welcome,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !_busy) _back();
        },
        child: Speech(
          s,
          child: AbsorbPointer(
            absorbing: _busy,
            child: ExcludeFocus(
              excluding: _busy,
              child: Scaffold(
                backgroundColor: _step == _Step.welcome ? Quiet.forest : null,
                body: AnnotatedRegion<SystemUiOverlayStyle>(
                  value: _step == _Step.welcome
                      ? SystemUiOverlayStyle.light
                      : SystemUiOverlayStyle.dark,
                  child: SafeArea(
                    // A new page is announced, and starts from the top.
                    child: Semantics(
                      key: ValueKey(_step),
                      scopesRoute: true,
                      namesRoute: true,
                      explicitChildNodes: true,
                      label: name,
                      child: page,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  String _progress(Strings s) => s.step(switch (_step) {
    _Step.welcome => 1,
    _Step.capture || _Step.alerts => 2,
    _Step.ai => 3,
    _Step.goal => _asksAboutAi ? 4 : 3,
  }, _asksAboutAi ? 4 : 3);

  Widget _welcome(Strings s) => _WelcomePage(
    action: FilledButton(
      onPressed: _busy ? null : _start,
      style: FilledButton.styleFrom(backgroundColor: Quiet.lime, foregroundColor: Quiet.ink),
      child: Text(s.getStarted),
    ),
    problem: saveFailed ? SaveFailed(s.saveFailed) : null,
    progress: _progress(s),
    promise: '${s.welcomeFirst} ${s.welcomeSecond}',
    notes: [
      if (_showErased)
        Panel(
          color: Quiet.sage,
          child: Text(s.startedOver(alerts: widget.capture != null)),
        ),
      DemoNote(s, (w) => w.welcome),
    ],
    children: [
      Text(s.welcomeBody, style: const TextStyle(fontSize: 17, height: 1.45)),
      const SizedBox(height: 22),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Title(s.chooseLanguage),
            const SizedBox(height: 10),
            LanguagePicker(
              controller: widget.controller,
              onSelect: (language) {
                if (!_busy) store(() => widget.controller.chooseLanguage(language));
              },
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _SampleDay(s),
      const SizedBox(height: 10),
      Text(s.sampleNote),
      const SizedBox(height: 28),
      _Point(
        Icons.lock_outline,
        s.localTitle,
        '${s.localBody} ${widget.capture == null ? s.iosBackup : s.androidBackup}',
      ),
      _Point(Icons.cloud_off, s.offlineTitle, s.offlineBody),
      _Point(Icons.assistant_outlined, s.approvalTitle, s.approvalBody),
      PrivacyLink(s, color: Quiet.lime),
    ],
  );

  Widget _capture(Strings s) {
    final capture = widget.capture;
    final intro = [
      _TopBar(back: s.back, progress: _progress(s), onBack: _back),
      _Heading(s.captureTitle),
      const SizedBox(height: 8),
      Text(
        capture == null ? s.manualOnly : s.captureBody,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      const SizedBox(height: 18),
      if (capture != null) DemoNote(s, (w) => w.phone),
    ];
    if (capture != null && _step == _Step.alerts) {
      final status = capture.status;
      final on = status != null && status.access && status.chosen.isNotEmpty && !status.paused;
      return ActionPage(
        action: [
          if (capture.busy)
            Text(s.checking)
          else if (on)
            FilledButton(onPressed: () => _open(_afterCapture), child: Text(s.continueWithAlerts))
          else
            FilledButton(onPressed: _busy ? null : _manual, child: Text(s.continueManually)),
        ],
        children: [
          ...intro,
          EnglishNote(s),
          CaptureSettings(
            capture: capture,
            controller: widget.controller,
            discovery: widget.discovery!,
          ),
          if (!on && status?.chosen.isEmpty != true) Text(s.manualWarning),
          ..._fallback(s),
          Text(s.changeLater),
        ],
      );
    }
    return ScreenBody(
      children: [
        ...intro,
        _WayCard(
          icon: Icons.edit_outlined,
          title: s.manualTitle,
          details: [
            s.manualBody,
            if (capture != null) s.manualApps,
            if (capture != null && capture.status == null) s.alertsUnavailable,
            if (capture != null && capture.status?.chosen.isEmpty != true) s.manualWarning,
          ],
          action: FilledButton(
            onPressed: _busy ? null : _manual,
            child: Text(s.useManual, textAlign: TextAlign.center),
          ),
        ),
        ..._fallback(s),
        if (capture != null) ...[
          EnglishNote(s),
          _WayCard(
            icon: Icons.notifications_none,
            title: s.alertsTitle,
            tag: s.optional,
            details: [s.alertsBody, s.alertsDecision],
            action: OutlinedButton(
              onPressed: () => _open(_Step.alerts),
              child: Text(s.setUpAlerts, textAlign: TextAlign.center),
            ),
          ),
          Text(s.changeLater),
        ],
      ],
    );
  }

  List<Widget> _fallback(Strings s) => [
    if (_manualFailed) ...[
      SaveFailed(s.manualFailed),
      TextButton(onPressed: () => _open(_afterCapture), child: Text(s.keepAlerts)),
    ],
  ];

  Widget _ai(Strings s) => ActionPage(
    action: [
      FilledButton(onPressed: _busy ? null : () => _open(_Step.goal), child: Text(s.aiContinue)),
    ],
    children: [
      _TopBar(back: s.back, progress: _progress(s), onBack: _back),
      EnglishNote(s),
      _Heading(s.aiTitle),
      const SizedBox(height: 8),
      Text(s.aiBody, style: Theme.of(context).textTheme.bodyLarge),
      const SizedBox(height: 18),
      AiChoice(controller: widget.controller),
    ],
  );

  Widget _goal(Strings s) => ScreenBody(
    children: [
      _TopBar(back: s.back, progress: _progress(s), onBack: _back),
      _Heading(s.setGoal),
      const SizedBox(height: 8),
      Text(s.goalBody, style: Theme.of(context).textTheme.bodyLarge),
      const SizedBox(height: 22),
      GoalForm(strings: s, onSave: _finish),
      if (saveFailed) SaveFailed(s.saveFailed),
      const SizedBox(height: 8),
      TextButton(onPressed: _busy ? null : _finish, child: Text(s.skipGoal)),
    ],
  );
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.back, required this.progress, required this.onBack});
  final String back;
  final String progress;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Row(
      children: [
        IconButton(tooltip: back, onPressed: onBack, icon: const Icon(Icons.arrow_back)),
        const SizedBox(width: 4),
        const BrandMark(size: 28),
        const SizedBox(width: 12),
        Expanded(
          child: Text(progress, textAlign: TextAlign.end, style: const TextStyle(fontSize: 16)),
        ),
      ],
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    // Taller than the theme's heading, so vowel signs in Hindi don't touch the line above.
    child: Text(text, style: Theme.of(context).textTheme.headlineMedium!.copyWith(height: 1.35)),
  );
}

class _Title extends StatelessWidget {
  const _Title(this.text, {this.color = Quiet.ink});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(text, style: Theme.of(context).textTheme.titleMedium!.copyWith(color: color)),
  );
}

/// The first thing a person sees: the mark, the name and the promise, on the brand's own green.
class _WelcomePage extends StatelessWidget {
  const _WelcomePage({
    required this.progress,
    required this.promise,
    required this.notes,
    required this.children,
    required this.action,
    required this.problem,
  });

  final String progress;
  final String promise;

  /// Above the mark. Mostly empty.
  final List<Widget> notes;
  final List<Widget> children;
  final Widget action;
  final Widget? problem;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = sideMargin(box.maxWidth);
      final end = [?problem, action];
      // As in ActionPage.
      final pinned = box.maxHeight >= 520 && MediaQuery.textScalerOf(context).scale(16) <= 22;
      final page = ListView(
        padding: EdgeInsets.only(bottom: pinned ? 20 : 32),
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(side, 14, side, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(progress, textAlign: TextAlign.end, style: const TextStyle(fontSize: 16)),
                if (notes.isNotEmpty) const SizedBox(height: 8),
                ...notes,
              ],
            ),
          ),
          BrandHero(height: (box.maxHeight * .27).clamp(120, 260)),
          Padding(
            padding: EdgeInsets.fromLTRB(side, 18, side, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Already large, so it stops growing before a word has to break.
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'PaisaPilot',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 48,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -1,
                            height: 1.15,
                          ),
                        ),
                      ),
                      Semantics(
                        header: true,
                        child: Text(
                          promise,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 23,
                            fontWeight: FontWeight.w600,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                ...children,
                if (!pinned) ...end,
              ],
            ),
          ),
        ],
      );
      return DefaultTextStyle.merge(
        style: const TextStyle(color: Quiet.onForest),
        child: !pinned
            ? page
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: page),
                  Padding(
                    padding: EdgeInsets.fromLTRB(side, 10, side, 14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: end),
                  ),
                ],
              ),
      );
    },
  );
}

/// An illustration only. These rows are never added to the ledger.
class _SampleDay extends StatelessWidget {
  const _SampleDay(this.strings);
  final Strings strings;

  static const _rows = [
    (Icons.restaurant, 'Neem Café', 25000),
    (Icons.directions_bus_outlined, 'Gulmohar Metro', 60000),
  ];

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(14),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Quiet.ink),
        child: Column(
          children: [
            Ends(
              children: [
                Text(strings.sampleLedger, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(strings.sampleDate, style: const TextStyle(color: Quiet.muted)),
              ],
            ),
            const Divider(color: Quiet.border),
            for (final (icon, shop, paise) in _rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Ends(
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, color: Quiet.forest, size: 22),
                        const SizedBox(width: 10),
                        Flexible(child: Text(shop, style: const TextStyle(fontSize: 16))),
                      ],
                    ),
                    Text(formatPaise(paise), style: amountStyle.copyWith(fontSize: 16)),
                  ],
                ),
              ),
            const Divider(color: Quiet.border),
            Ends(
              children: [
                Text(strings.sampleTotal, style: const TextStyle(color: Quiet.muted)),
                Text(
                  formatPaise(_rows.fold(0, (sum, row) => sum + row.$3)),
                  style: amountStyle.copyWith(fontSize: 20),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _Point extends StatelessWidget {
  const _Point(this.icon, this.title, this.detail);
  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Quiet.bars[1], size: 26),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Title(title, color: Colors.white),
              const SizedBox(height: 2),
              Text(detail),
            ],
          ),
        ),
      ],
    ),
  );
}

/// One way to add expenses, with the button that chooses it.
class _WayCard extends StatelessWidget {
  const _WayCard({
    required this.icon,
    required this.title,
    required this.details,
    required this.action,
    this.tag,
  });

  final IconData icon;
  final String title;
  final String? tag;
  final List<String> details;
  final Widget action;

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconTile(icon),
            const SizedBox(width: 12),
            Expanded(
              child: Ends(
                children: [
                  _Title(title),
                  if (tag case final tag?)
                    Text(
                      tag,
                      style: const TextStyle(color: Quiet.teal, fontWeight: FontWeight.w600),
                    ),
                ],
              ),
            ),
          ],
        ),
        for (final detail in details)
          Padding(padding: const EdgeInsets.only(top: 10), child: Text(detail)),
        const SizedBox(height: 16),
        action,
      ],
    ),
  );
}
