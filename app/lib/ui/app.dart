import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/device_capture.dart';
import '../demo/demo.dart';
import '../demo/voice_demo.dart';
import '../discovery/upi_discovery.dart';
import '../domain/money.dart';
import 'save_screen.dart';
import 'strings.dart';
import 'theme.dart';
import 'today_screen.dart';
import 'transactions_screen.dart';
import 'widgets.dart';

class PaisaPilotApp extends StatelessWidget {
  const PaisaPilotApp({
    required this.controller,
    this.demo,
    this.voice,
    this.capture,
    this.discovery,
    super.key,
  });

  final LedgerController controller;

  /// Set only in the browser demo.
  final Demo? demo;

  /// Set only in the browser demo.
  final VoiceDemo? voice;

  /// Set only on Android.
  final DeviceCapture? capture;

  /// The one list of UPI apps that Settings and Add expense share. Null in the browser demo.
  final UpiDiscovery? discovery;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'PaisaPilot',
    debugShowCheckedModeBanner: false,
    theme: quietTheme(),
    home: _Home(
      controller: controller,
      demo: demo,
      voice: voice,
      capture: capture,
      discovery: discovery,
    ),
  );
}

class _Home extends StatefulWidget {
  const _Home({
    required this.controller,
    required this.demo,
    required this.voice,
    required this.capture,
    required this.discovery,
  });
  final LedgerController controller;
  final Demo? demo;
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
            child: Column(
              children: [
                if (widget.demo case final demo?)
                  _DemoBar(controller: widget.controller, demo: demo),
                Expanded(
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
              ],
            ),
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

class _DemoBar extends StatelessWidget {
  const _DemoBar({required this.controller, required this.demo});
  final LedgerController controller;
  final Demo demo;

  Future<void> _play(BuildContext context) async {
    ScaffoldMessenger.of(context).clearSnackBars();
    final read = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Quiet.canvas,
      builder: (_) => _SampleAlert(demo.next!),
    );
    if (read != true) return;
    final entry = await demo.playNext(controller);
    if (!context.mounted) return;
    showMessage(
      context,
      entry == null
          ? 'Ignored. That isn’t a payment.'
          : 'Read ${formatPaise(entry.amountPaise)} at ${entry.merchant}.',
    );
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Quiet.sage,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Ends(
        children: [
          const Text(
            'Sample data',
            style: TextStyle(color: Quiet.ink, fontSize: 16, fontWeight: FontWeight.w700),
          ),
          TextButton(
            onPressed: demo.next != null ? () => _play(context) : null,
            child: const Text('Play a sample alert'),
          ),
        ],
      ),
    ),
  );
}

class _SampleAlert extends StatelessWidget {
  const _SampleAlert(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Sample payment alert', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 14),
          Panel(child: Text(text, style: Theme.of(context).textTheme.bodyLarge)),
          const Text(
            'PaisaPilot keeps the shop, amount, time and reference, then drops this text. '
            'Reading happens on this device.',
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Read this alert'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Not now'),
          ),
        ],
      ),
    ),
  );
}
