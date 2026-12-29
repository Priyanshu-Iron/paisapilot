import 'dart:async';

import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/app_openings.dart';
import '../capture/ask_what_for.dart';
import '../capture/device_capture.dart';
import '../capture/evening_reminder.dart';
import '../capture/home_widgets.dart';
import '../capture/recap_tile.dart';
import '../capture/recorder.dart';
import '../capture/shared_intake.dart';
import '../data/ledger_store.dart' show BackupProtectionUnavailable, LedgerLocked;
import '../discovery/upi_discovery.dart';
import '../domain/setup.dart';
import 'strings.dart';
import 'app.dart';
import 'brand.dart';
import 'settings_screen.dart';
import 'setup_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// Opens the ledger on this device, or explains why it can't be opened. A ledger nobody has
/// used yet starts with setup.
class DeviceApp extends StatefulWidget {
  const DeviceApp({
    required this.controller,
    this.capture,
    this.discovery,
    this.intake,
    this.recap,
    this.reminder,
    this.tile,
    this.ask,
    this.widgets,
    this.openings,
    this.newsBuild,
    this.launch = false,
    super.key,
  }) : assert(capture == null || discovery != null),
       assert(recap != null || reminder == null && tile == null);
  final LedgerController controller;

  /// Set only on Android. Alerts wait until the ledger is open.
  final DeviceCapture? capture;

  /// The one list of UPI apps that setup, Settings and Add expense share. It is about the phone
  /// and not the ledger, so it outlives an erase. Always set when [capture] is.
  final UpiDiscovery? discovery;

  /// Shared files wait here until the ledger is open.
  final SharedIntake? intake;

  /// Set only if the build can reach Sarvam.
  final RecapTools? recap;

  /// A tap on it opens the recorder.
  final EveningReminder? reminder;

  /// Set only on Android. Opens the recorder too.
  final RecapTile? tile;

  /// Set only on Android. Asks what a payment was for.
  final AskWhatFor? ask;

  /// Set only on Android. What the widgets on the home screen show.
  final HomeWidgets? widgets;

  /// Set only on Android. A tap on either opens the app at the right place.
  final AppOpenings? openings;

  /// The build whose news is shown once after an update. Null shows none.
  final int? newsBuild;

  /// Whether to start with [LaunchScreen]. The browser demo starts over too often for that.
  final bool launch;

  @override
  State<DeviceApp> createState() => _DeviceAppState();
}

class _DeviceAppState extends State<DeviceApp> {
  var _ready = false;
  var _settingUp = false;
  var _startedOver = false;
  Object? _problem;

  late int _generation = widget.controller.generation;
  bool _erasing = false;
  bool _opening = false;

  /// Until [LaunchScreen] has gone, once for as long as the app runs.
  late var _launching = widget.launch;
  var _settled = false;
  var _opened = false;
  AppLanguage _language = AppLanguage.english;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onLedger);
    // Access may have changed in Android's settings, and an unsaved alert gets another try.
    _lifecycle = AppLifecycleListener(onResume: _startCapture);
    unawaited(_open());
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onLedger);
    _lifecycle.dispose();
    super.dispose();
  }

  // Tear down the old Navigator, including every sheet and snackbar, even
  // when erase starts and finishes before the next frame.
  void _onLedger() {
    final controller = widget.controller;
    if (controller.erasing && !_erasing) {
      if (_ready) _language = controller.data.language;
      unawaited(widget.reminder?.turnOff());
      unawaited(widget.intake?.forget());
      unawaited(widget.ask?.turnOff());
      setState(() {
        _erasing = true;
        _ready = _settingUp = false;
        _problem = null;
        _generation = controller.generation;
      });
    } else if (_erasing && !controller.erasing) {
      setState(() {
        _erasing = false;
        _problem = controller.eraseFailure;
        _ready = _settingUp = _startedOver = _problem == null;
      });
      if (_ready) unawaited(_startCapture());
    }
  }

  Future<void> _startCapture() async {
    if (!_ready) return;
    await widget.capture?.start();
    await widget.intake?.start();
    await widget.reminder?.start();
    await widget.tile?.start();
    await widget.ask?.start();
    await widget.widgets?.start();
    // Last, because a tap can bring an answer.
    await widget.openings?.start();
  }

  Future<void> _open() async {
    if (_opening || _erasing) return;
    final controller = widget.controller;
    final session = controller.generation;
    setState(() {
      _opening = true;
      _problem = null;
    });
    Object? problem;
    try {
      await controller.load();
    } on Object catch (error) {
      problem = error;
    }
    final unused = problem == null && controller.data.needsSetup;
    // Payment apps are chosen outside the ledger, so an empty one may still be in use.
    if (unused && mounted) await widget.capture?.start();
    if (!mounted) return;
    _opening = false;
    if (session != controller.generation) return;
    final status = widget.capture?.status;
    // A fresh ledger with unknown Android state could belong to an existing
    // capture-only user. Offer Today, but defer migration until we know.
    final unknown =
        unused &&
        controller.data.setup == SetupStage.fresh &&
        widget.capture != null &&
        status == null;
    final inUse =
        controller.data.setup == SetupStage.fresh &&
        (unknown || (status?.chosen.isNotEmpty ?? false));
    setState(() {
      _problem = problem;
      _ready = problem == null;
      _settingUp = unused && !inUse && controller.data.needsSetup;
      _opened = true;
      if (wantsLessMotion(context)) _launching = false;
    });
    if (!unused) await _startCapture();
    if (mounted &&
        _ready &&
        !unknown &&
        !_settingUp &&
        session == controller.generation &&
        controller.data.setup != SetupStage.done) {
      await _skipSetup();
    }
  }

  /// Remembers that this ledger was already in use, so clearing it later doesn't bring setup up.
  Future<void> _skipSetup() async {
    try {
      await widget.controller.finishSetup();
    } on Object {
      // Nothing is lost. The same check runs the next time the app opens.
    }
  }

  @override
  Widget build(BuildContext context) {
    final showing = !_launching || _settled && _opened;
    return Stack(
      alignment: Alignment.topLeft,
      fit: StackFit.expand,
      children: [
        if (showing)
          AnnotatedRegion<SystemUiOverlayStyle>(value: darkIcons, child: _app(context))
        else
          const SizedBox(),
        if (_launching)
          LaunchScreen(
            ready: showing,
            onSettled: () => setState(() => _settled = true),
            onDone: () => setState(() => _launching = false),
          ),
      ],
    );
  }

  Widget _app(BuildContext context) {
    if (_ready && !_settingUp) {
      return PaisaPilotApp(
        key: ValueKey(_generation),
        controller: widget.controller,
        capture: widget.capture,
        discovery: widget.discovery,
        intake: widget.intake,
        recap: widget.recap,
        reminder: widget.reminder,
        tile: widget.tile,
        ask: widget.ask,
        widgets: widget.widgets,
        openings: widget.openings,
        newsBuild: widget.newsBuild,
      );
    }
    final s = Strings.of(_language);
    final locked = _problem is LedgerLocked;
    final failedErase = _problem != null && identical(_problem, widget.controller.eraseFailure);
    return MaterialApp(
      key: ValueKey(_generation),
      title: 'PaisaPilot',
      debugShowCheckedModeBanner: false,
      theme: quietTheme(),
      builder: (_, page) => FlutterWords(widget.controller, child: page!),
      home: switch (_problem) {
        _ when _settingUp => SetupScreen(
          controller: widget.controller,
          capture: widget.capture,
          discovery: widget.discovery,
          startedOver: _startedOver,
          newsBuild: widget.newsBuild,
          onDone: () {
            setState(() => _settingUp = false);
            unawaited(_startCapture());
          },
        ),
        null => const OpeningScreen(),
        _ => _Problem(
          strings: s,
          changeLanguage: () => setState(
            () => _language = _language == AppLanguage.english
                ? AppLanguage.hindi
                : AppLanguage.english,
          ),
          title: locked
              ? s.lockedTitle
              : failedErase
              ? s.eraseTitle
              : s.openFailed,
          detail: failedErase
              ? (_problem is CaptureEraseFailed ? s.captureFailed : s.eraseFailed)
              : locked
              ? s.lockedBody
              : _problem is BackupProtectionUnavailable
              ? s.backupFailed
              : s.openDetail,
          action: locked || failedErase ? s.eraseAgain : null,
          onAction: (context) => eraseWithCapture(context, widget.controller, widget.capture, s),
          onRetry: _open,
        ),
      },
    );
  }
}

class _Problem extends StatelessWidget {
  const _Problem({
    required this.strings,
    required this.changeLanguage,
    required this.title,
    required this.detail,
    required this.onRetry,
    this.action,
    this.onAction,
  });

  final Strings strings;
  final VoidCallback changeLanguage;
  final String title;
  final String detail;
  final Future<void> Function() onRetry;
  final String? action;
  final Future<void> Function(BuildContext)? onAction;

  @override
  Widget build(BuildContext context) => Speech(
    strings,
    child: Scaffold(
      body: SafeArea(
        child: ScreenBody(
          children: [
            TextButton(
              onPressed: changeLanguage,
              child: Text(strings == Strings.hindi ? 'English' : 'हिन्दी'),
            ),
            const Align(alignment: Alignment.centerLeft, child: BrandMark(size: 40)),
            const SizedBox(height: 20),
            Text(title, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 10),
            Text(detail, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 24),
            FilledButton(onPressed: onRetry, child: Text(strings.retry)),
            if (action case final action?) ...[
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => onAction!(context),
                style: TextButton.styleFrom(foregroundColor: Quiet.red),
                child: Text(action),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
