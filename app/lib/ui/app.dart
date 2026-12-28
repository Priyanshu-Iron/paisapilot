import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/device_capture.dart';
import '../capture/evening_reminder.dart';
import '../capture/recap_tile.dart';
import '../capture/one_tap.dart';
import '../capture/recorder.dart';
import '../capture/shared_intake.dart';
import '../demo/pretending.dart';
import '../demo/voice_demo.dart';
import '../discovery/upi_discovery.dart';
import 'capture_screen.dart';
import 'insights_screen.dart';
import 'recap_screen.dart';
import 'save_screen.dart';
import 'strings.dart';
import 'theme.dart';
import 'today_screen.dart';
import 'transactions_screen.dart';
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
  });
  final LedgerController controller;
  final VoiceDemo? voice;
  final DeviceCapture? capture;
  final UpiDiscovery? discovery;
  final SharedIntake? intake;
  final RecapTools? recap;
  final EveningReminder? reminder;
  final RecapTile? tile;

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
    if (_ways.isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => _onTap());
  }

  @override
  void dispose() {
    _resumed.dispose();
    widget.intake?.removeListener(_onArrival);
    for (final way in _ways) {
      way.removeListener(_onTap);
    }
    super.dispose();
  }

  void _onArrival() {
    final intake = widget.intake;
    if (!mounted || intake == null || intake.offered == _shown) return;
    _shown = intake.offered;
    if (intake.waiting.files.isNotEmpty || _hasNews(intake) || intake.problem != null) {
      _openCapture();
    }
  }

  /// Something that is gone if nobody looks at it now.
  static bool _hasNews(SharedIntake intake) => intake.statement != null || intake.locked > 0;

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
    } while (mounted && _hasNews(widget.intake!));
    _capturing = false;
  }

  void _onTap() {
    if (!mounted) return;
    for (final way in _ways) {
      if (way.takeTap()) _openRecap();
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
    listenable: widget.controller,
    builder: (context, _) {
      final s = Strings.of(widget.controller.data.language);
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
                openRecap: widget.recap == null ? null : _openRecap,
                reminder: widget.reminder,
                tile: widget.tile,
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
