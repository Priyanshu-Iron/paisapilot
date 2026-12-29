import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/app_openings.dart';
import '../capture/ask_what_for.dart';
import '../capture/device_capture.dart';
import '../capture/evening_reminder.dart';
import '../capture/home_widgets.dart';
import '../capture/recap_tile.dart';
import '../capture/one_tap.dart';
import '../capture/recorder.dart';
import '../capture/shared_intake.dart';
import '../demo/pretending.dart';
import '../demo/voice_demo.dart';
import '../discovery/upi_discovery.dart';
import '../domain/entry.dart' show Category;
import '../domain/setup.dart';
import '../privacy_policy.dart' show privacyVersion;
import 'add_expense_sheet.dart';
import 'capture_screen.dart';
import 'entry_screen.dart';
import 'message_screen.dart';
import 'insights_screen.dart';
import 'privacy.dart';
import 'recap_screen.dart';
import 'review_screen.dart';
import 'save_screen.dart';
import 'strings.dart';
import 'theme.dart';
import 'today_screen.dart';
import 'transactions_screen.dart';
import 'whats_new.dart';
import 'widgets.dart';

/// The places in the bar at the bottom.
abstract final class Tabs {
  static const today = 0;
  static const transactions = 1;
  static const insights = 2;
  static const save = 3;
}

class PaisaPilotApp extends StatelessWidget {
  const PaisaPilotApp({
    required this.controller,
    this.voice,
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
    super.key,
  });

  final LedgerController controller;

  /// Only for tests of these screens. The browser demo has its own in [Pretending].
  final VoiceDemo? voice;

  /// Set only on Android and in the browser demo, where Android is pretend.
  final DeviceCapture? capture;

  /// The one list of UPI apps that Settings and Add expense share.
  final UpiDiscovery? discovery;

  /// Where shared and picked screenshots arrive. Null where there is no way to add any.
  final SharedIntake? intake;

  /// Null where nothing can be recorded.
  final RecapTools? recap;

  /// Set only together with [recap], like [tile]. A tap on either opens the recorder.
  final EveningReminder? reminder;
  final RecapTile? tile;

  /// Set only on Android.
  final AskWhatFor? ask;
  final HomeWidgets? widgets;
  final AppOpenings? openings;

  /// The build whose news is shown until it has been read. Null shows none.
  final int? newsBuild;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'PaisaPilot',
    debugShowCheckedModeBanner: false,
    theme: quietTheme(),
    builder: (_, page) => FlutterWords(controller, child: page!),
    home: _Home(
      controller: controller,
      voice: voice ?? Pretending.of(context)?.voice,
      capture: capture,
      discovery: discovery,
      intake: intake,
      recap: recap,
      reminder: reminder,
      tile: tile,
      ask: ask,
      widgets: widgets,
      openings: openings,
      newsBuild: newsBuild,
    ),
  );
}

class _Home extends StatefulWidget {
  const _Home({
    required this.controller,
    required this.voice,
    required this.capture,
    required this.discovery,
    required this.intake,
    required this.recap,
    required this.reminder,
    required this.tile,
    required this.ask,
    required this.widgets,
    required this.openings,
    required this.newsBuild,
  });
  final LedgerController controller;
  final VoiceDemo? voice;
  final DeviceCapture? capture;
  final UpiDiscovery? discovery;
  final SharedIntake? intake;
  final RecapTools? recap;
  final EveningReminder? reminder;
  final RecapTile? tile;
  final AskWhatFor? ask;
  final HomeWidgets? widgets;
  final AppOpenings? openings;
  final int? newsBuild;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  var _tab = Tabs.today;

  void _open(int tab) => setState(() => _tab = tab);

  /// The last arrival that was shown.
  var _shown = 0;
  var _capturing = false;
  var _recapping = false;
  late final List<OneTap> _ways = [?widget.reminder, ?widget.tile];

  /// Read, or put off until the next start because someone came for something else.
  var _newsAway = false;

  bool get _hasNews {
    final data = widget.controller.data;
    return !_newsAway &&
        data.setup == SetupStage.done &&
        data.newsSeen < (widget.newsBuild ?? data.newsSeen);
  }

  void _putNewsAway() {
    if (!_newsAway) setState(() => _newsAway = true);
    _sayAlertsOff();
  }

  /// True until the person has been told.
  var _alertsWentOff = false;

  /// Waits until What's New is closed, as the message would cover its button.
  void _sayAlertsOff() {
    if (!_alertsWentOff || _hasNews) return;
    _alertsWentOff = false;
    showMessage(context, Strings.of(widget.controller.data.language).alertsNowOff);
  }

  /// True for a ledger from before [privacyVersion], and while alerts are on without an agreement
  /// to what it says. Reading goes on as it was agreed before, until the person answers.
  bool get _hasPrivacyNews {
    final data = widget.controller.data;
    return !_newsAway &&
        !_privacyAway &&
        widget.newsBuild != null &&
        data.setup == SetupStage.done &&
        (data.privacySeen < privacyVersion || _readsAlerts && data.alertsAgreed < privacyVersion);
  }

  /// Answered, though the answer may not have been saved.
  var _privacyAway = false;

  bool get _readsAlerts => widget.capture?.status?.chosen.isNotEmpty ?? false;

  Future<void> _answerPrivacy(Future<void> Function() save) async {
    try {
      await save();
    } on Object {
      // Nothing is lost. It is asked again the next time the app starts.
    }
    if (mounted) setState(() => _privacyAway = true);
  }

  /// False if Android didn't confirm it.
  Future<bool> _turnAlertsOff() async {
    final capture = widget.capture!;
    for (final source in {...?capture.status?.chosen}) {
      await capture.choose(source, on: false);
    }
    if (capture.status?.chosen.isEmpty != true) return false;
    await _answerPrivacy(widget.controller.readPrivacy);
    if (mounted) {
      _alertsWentOff = true;
      _sayAlertsOff();
    }
    return true;
  }

  Future<void> _readNews() async {
    try {
      await widget.controller.readNews(widget.newsBuild!);
    } on Object {
      // Nothing is lost. It is shown again the next time the app starts.
    }
    if (mounted) _putNewsAway();
  }

  /// The day may have changed since the app was last looked at.
  late final AppLifecycleListener _resumed;

  @override
  void initState() {
    super.initState();
    _resumed = AppLifecycleListener(onResume: () => setState(() {}));
    widget.intake?.addListener(_onArrival);
    // A share may be what opened the app.
    WidgetsBinding.instance.addPostFrameCallback((_) => _onArrival());
    for (final way in _ways) {
      way.addListener(_onTap);
    }
    widget.openings?.addListener(_onOpening);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onOpening());
    if (_ways.isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => _onTap());
  }

  @override
  void dispose() {
    _resumed.dispose();
    widget.intake?.removeListener(_onArrival);
    widget.openings?.removeListener(_onOpening);
    for (final way in _ways) {
      way.removeListener(_onTap);
    }
    super.dispose();
  }

  void _onArrival() {
    final intake = widget.intake;
    if (!mounted || intake == null || intake.offered == _shown) return;
    _shown = intake.offered;
    _putNewsAway();
    if (intake.message != null) _openMessage();
    if (intake.waiting.files.isNotEmpty || _isPressing(intake) || intake.problem != null) {
      _openCapture();
    }
  }

  /// Something that is gone if nobody looks at it now.
  static bool _isPressing(SharedIntake intake) => intake.statement != null || intake.locked > 0;

  Future<void> _openCapture() async {
    if (_capturing) return;
    _capturing = true;
    do {
      await openClear(
        context,
        CaptureScreen(
          controller: widget.controller,
          intake: widget.intake!,
          discovery: widget.discovery,
        ),
      );
      // A statement can arrive while the screen shows an answer from Sarvam.
    } while (mounted && _isPressing(widget.intake!));
    _capturing = false;
  }

  var _messaging = false;

  /// Shows a message that was shared, or asks for one.
  Future<void> _openMessage() async {
    if (_messaging) return;
    _messaging = true;
    do {
      await openClear(
        context,
        MessageScreen(
          controller: widget.controller,
          intake: widget.intake!,
          discovery: widget.discovery,
        ),
      );
      // Another may have been shared in the meantime.
    } while (mounted && widget.intake!.message != null);
    _messaging = false;
  }

  void _onTap() {
    if (!mounted) return;
    for (final way in _ways) {
      if (way.takeTap()) {
        _putNewsAway();
        _openRecap();
      }
    }
  }

  var _adding = false;

  /// A widget or a question about a payment was tapped.
  Future<void> _onOpening() async {
    if (!mounted) return;
    final opening = widget.openings?.take();
    if (opening == null) return;
    _putNewsAway();
    final controller = widget.controller;
    switch (opening) {
      case AppOpening(to: 'today'):
        _leaveFor(Tabs.today);
      case AppOpening(to: 'save'):
        _leaveFor(Tabs.save);
      case AppOpening(to: 'review'):
        // Alerts that waited may still be on their way, and appear there as they come in.
        leaveReadOnlyPages(context);
        await openClear(
          context,
          ReviewScreen(controller: controller, discovery: widget.discovery),
          settings: readOnlyPage,
        );
      case AppOpening(to: 'add') when !_adding:
        _adding = true;
        await showAddExpense(context, controller, discovery: widget.discovery);
        _adding = false;
      case AppOpening(to: 'entry', :final id?) when controller.ledger[id] != null:
        await openEntry(context, controller, id, discovery: widget.discovery);
      case AppOpening(to: 'answer', :final id?, :final code?) when controller.ledger[id] != null:
        await _finish(id, code, opening.value);
    }
  }

  void _leaveFor(int tab) {
    leaveReadOnlyPages(context);
    // Never throw away something that is being typed.
    if (Navigator.of(context).canPop()) return;
    _open(tab);
  }

  Future<void> _finish(String id, String code, String? value) async {
    final s = Strings.of(widget.controller.data.language);
    Category? category;
    try {
      category = await widget.ask?.finish(id, code, value);
    } on Object {
      if (mounted) showMessage(context, s.saveFailed);
      return;
    }
    if (!mounted) return;
    if (category == null) {
      await openEntry(context, widget.controller, id, discovery: widget.discovery);
    } else {
      showUndo(context, s.savedIn(s.categoryName(category)), widget.controller);
    }
  }

  Future<void> _openRecap() async {
    if (_recapping) return;
    _recapping = true;
    await openClear(context, RecapScreen(controller: widget.controller, tools: widget.recap!));
    _recapping = false;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.controller, widget.capture]),
    builder: (context, _) {
      final s = Strings.of(widget.controller.data.language);
      if (_hasPrivacyNews) {
        final capture = widget.capture;
        return PrivacyNewsScreen(
          strings: s,
          alerts: _readsAlerts,
          // Until Android answers, nobody knows which of the two questions to ask.
          busy: capture != null && capture.busy,
          onKeep: () => _answerPrivacy(widget.controller.agreeToAlerts),
          onTurnOff: _turnAlertsOff,
          onDone: () => _answerPrivacy(widget.controller.readPrivacy),
        );
      }
      if (_hasNews) {
        return WhatsNewScreen(
          strings: s,
          alerts: widget.capture != null,
          since: widget.controller.data.newsSeen,
          onDone: _readNews,
        );
      }
      return PopScope<Object?>(
        // Back goes to Today first, and leaves the app from there.
        canPop: _tab == Tabs.today,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _open(Tabs.today);
        },
        child: Scaffold(
          body: SafeArea(
            child: switch (_tab) {
              Tabs.today => TodayScreen(
                controller: widget.controller,
                openTab: _open,
                capture: widget.capture,
                discovery: widget.discovery,
                intake: widget.intake,
                openCapture: _openCapture,
                openMessage: widget.intake == null ? null : _openMessage,
                openRecap: widget.recap == null ? null : _openRecap,
                reminder: widget.reminder,
                tile: widget.tile,
                ask: widget.ask,
                widgets: widget.widgets,
                recap: widget.recap,
                voice: widget.voice,
              ),
              Tabs.transactions => TransactionsScreen(
                controller: widget.controller,
                discovery: widget.discovery,
              ),
              Tabs.insights => InsightsScreen(
                controller: widget.controller,
                discovery: widget.discovery,
                onAddFile: (widget.intake?.canChoose ?? false) ? widget.intake!.choose : null,
                onOpenSave: () => _open(Tabs.save),
              ),
              _ => SaveScreen(
                controller: widget.controller,
                voice: widget.voice,
                discovery: widget.discovery,
                onAddFile: (widget.intake?.canChoose ?? false) ? widget.intake!.choose : null,
              ),
            },
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: _open,
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.today_outlined),
                selectedIcon: const Icon(Icons.today),
                label: s.today,
              ),
              NavigationDestination(
                icon: const Icon(Icons.receipt_long_outlined),
                selectedIcon: const Icon(Icons.receipt_long),
                label: s.transactions,
              ),
              NavigationDestination(
                icon: const Icon(Icons.insights_outlined),
                selectedIcon: const Icon(Icons.insights),
                label: s.insights,
              ),
              NavigationDestination(
                icon: const Icon(Icons.savings_outlined),
                selectedIcon: const Icon(Icons.savings),
                label: s.save,
              ),
            ],
          ),
        ),
      );
    },
  );
}
