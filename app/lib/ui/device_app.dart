import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/device_capture.dart';
import '../data/encrypted_ledger_store.dart' show LedgerLocked;
import 'app.dart';
import 'settings_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// Opens the ledger on this device, or explains why it can't be opened.
class DeviceApp extends StatefulWidget {
  const DeviceApp({required this.controller, this.capture, super.key});
  final LedgerController controller;

  /// Set only on Android. Alerts wait until the ledger is open.
  final DeviceCapture? capture;

  @override
  State<DeviceApp> createState() => _DeviceAppState();
}

class _DeviceAppState extends State<DeviceApp> {
  var _ready = false;
  Object? _problem;

  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Access may have changed in Android's settings, and an unsaved alert gets another try.
    _lifecycle = AppLifecycleListener(onResume: _startCapture);
    unawaited(_open());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _startCapture() async {
    if (_ready) await widget.capture?.start();
  }

  Future<void> _open() async {
    Object? problem;
    try {
      await widget.controller.load();
    } on Object catch (error) {
      problem = error;
    }
    if (!mounted) return;
    setState(() {
      _problem = problem;
      _ready = problem == null;
    });
    await _startCapture();
  }

  Future<void> _erase(BuildContext context) async {
    if (await eraseWithCapture(context, widget.controller, widget.capture) && mounted) {
      await _open();
    }
  }

  @override
  Widget build(BuildContext context) => _ready
      ? PaisaPilotApp(controller: widget.controller, capture: widget.capture)
      : MaterialApp(
          title: 'PaisaPilot',
          debugShowCheckedModeBanner: false,
          theme: quietTheme(),
          home: Scaffold(
            body: SafeArea(
              child: switch (_problem) {
                null => const Center(child: CircularProgressIndicator()),
                LedgerLocked() => _Problem(
                  title: 'We can’t open your ledger',
                  detail:
                      'It’s still on this phone, but the key that unlocks it is missing or has '
                      'changed. This can happen after restoring a phone. We can’t recover the '
                      'key, and we won’t delete anything unless you ask.',
                  action: 'Erase and start again',
                  onAction: _erase,
                  onRetry: _open,
                ),
                _ => _Problem(
                  title: 'Your ledger didn’t open',
                  detail: 'Nothing was changed or deleted.',
                  onRetry: _open,
                ),
              },
            ),
          ),
        );
}

class _Problem extends StatelessWidget {
  const _Problem({
    required this.title,
    required this.detail,
    required this.onRetry,
    this.action,
    this.onAction,
  });

  final String title;
  final String detail;
  final Future<void> Function() onRetry;
  final String? action;
  final Future<void> Function(BuildContext)? onAction;

  @override
  Widget build(BuildContext context) => ScreenBody(
    children: [
      const SizedBox(height: 40),
      Text(title, style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 10),
      Text(detail, style: Theme.of(context).textTheme.bodyLarge),
      const SizedBox(height: 24),
      FilledButton(onPressed: onRetry, child: const Text('Try again')),
      if (action case final action?) ...[
        const SizedBox(height: 10),
        TextButton(
          onPressed: () => onAction!(context),
          style: TextButton.styleFrom(foregroundColor: Quiet.red),
          child: Text(action),
        ),
      ],
    ],
  );
}
