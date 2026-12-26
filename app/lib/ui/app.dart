import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/device_capture.dart';
import '../demo/pretending.dart';
import '../demo/voice_demo.dart';
import '../discovery/upi_discovery.dart';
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
    super.key,
  });

  final LedgerController controller;

  /// Only for tests of these screens. The browser demo has its own in [Pretending].
  final VoiceDemo? voice;

  /// Set only on Android and in the browser demo, where Android is pretend.
  final DeviceCapture? capture;

  /// The one list of UPI apps that Settings and Add expense share.
  final UpiDiscovery? discovery;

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
    ),
  );
}

class _Home extends StatefulWidget {
  const _Home({
    required this.controller,
    required this.voice,
    required this.capture,
    required this.discovery,
  });
  final LedgerController controller;
  final VoiceDemo? voice;
  final DeviceCapture? capture;
  final UpiDiscovery? discovery;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  var _tab = 0;

  void _open(int tab) => setState(() => _tab = tab);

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
