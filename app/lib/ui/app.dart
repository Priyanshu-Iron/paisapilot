import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/device_capture.dart';
import '../capture/evening_reminder.dart';
import '../capture/recorder.dart';
import '../capture/shared_intake.dart';
import '../demo/pretending.dart';
import '../demo/voice_demo.dart';
import '../discovery/upi_discovery.dart';
import 'capture_screen.dart';
import 'recap_screen.dart';
import 'save_screen.dart';
import 'strings.dart';
import 'theme.dart';
import 'today_screen.dart';
import 'transactions_screen.dart';

class PaisaPilotApp extends StatelessWidget {
  const PaisaPilotApp({
    required this.controller,
    this.voice,
    this.capture,
    this.discovery,
    this.intake,
    this.recap,
    this.reminder,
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

  /// Set only together with [recap].
  final EveningReminder? reminder;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'PaisaPilot',
    debugShowCheckedModeBanner: false,
    theme: quietTheme(),
    home: _Home(
      controller: controller,
      voice: voice ?? Pretending.of(context)?.voice,
      capture: capture,
      discovery: discovery,
      intake: intake,
      recap: recap,
      reminder: reminder,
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
  });
  final LedgerController controller;
  final VoiceDemo? voice;
  final DeviceCapture? capture;
  final UpiDiscovery? discovery;
  final SharedIntake? intake;
  final RecapTools? recap;
  final EveningReminder? reminder;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  var _tab = 0;

  void _open(int tab) => setState(() => _tab = tab);

  /// The last arrival that was shown.
  var _shown = 0;
  var _capturing = false;
  var _recapping = false;

  @override
  void initState() {
    super.initState();
    widget.intake?.addListener(_onArrival);
    // A share may be what opened the app.
    WidgetsBinding.instance.addPostFrameCallback((_) => _onArrival());
    widget.reminder?.addListener(_onReminder);
    if (widget.reminder != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _onReminder());
    }
  }

  @override
  void dispose() {
    widget.intake?.removeListener(_onArrival);
    widget.reminder?.removeListener(_onReminder);
    super.dispose();
  }

  void _onArrival() {
    final intake = widget.intake;
    if (!mounted || intake == null || intake.offered == _shown) return;
    _shown = intake.offered;
    if (intake.waiting.files.isNotEmpty || intake.problem != null) _openCapture();
  }

  Future<void> _openCapture() async {
    if (_capturing) return;
    _capturing = true;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CaptureScreen(
          controller: widget.controller,
          intake: widget.intake!,
          discovery: widget.discovery,
        ),
      ),
    );
    _capturing = false;
  }

  void _onReminder() {
    if (mounted && widget.reminder!.takeTap()) _openRecap();
  }

  Future<void> _openRecap() async {
    if (_recapping) return;
    _recapping = true;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecapScreen(controller: widget.controller, tools: widget.recap!),
      ),
    );
    _recapping = false;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final s = Strings.of(widget.controller.data.language);
      return PopScope<Object?>(
        // Back goes to Today first, and leaves the app from there.
        canPop: _tab == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _open(0);
        },
        child: Scaffold(
          body: SafeArea(
            child: switch (_tab) {
              0 => TodayScreen(
                controller: widget.controller,
                openTab: _open,
                capture: widget.capture,
                discovery: widget.discovery,
                intake: widget.intake,
                openCapture: _openCapture,
                openRecap: widget.recap == null ? null : _openRecap,
                reminder: widget.reminder,
                recap: widget.recap,
                voice: widget.voice,
              ),
              1 => TransactionsScreen(controller: widget.controller),
              _ => SaveScreen(controller: widget.controller, voice: widget.voice),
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
