import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/alert_parser.dart';
import '../capture/device_capture.dart';
import '../domain/calendar.dart';
import '../domain/entry.dart';
import 'theme.dart';
import 'widgets.dart';

/// Where a person chooses the payment apps, gives or removes access, and pauses. Android only.
///
/// Nothing is on until they choose an app here and turn on access in Android's own settings.
class CaptureSettings extends StatelessWidget {
  const CaptureSettings({required this.capture, required this.controller, super.key});
  final DeviceCapture capture;
  final LedgerController controller;

  Future<void> _openAccess(BuildContext context) async {
    final opened = await capture.openAccessSettings();
    if (opened || !context.mounted) return;
    showMessage(context, 'We couldn’t open it. Look for “notification access” in Settings.');
  }

  static String _state(CaptureStatus status) {
    if (status.saveWarning case final warning?) return warning;
    if (status.chosen.isEmpty) return 'Off. You add expenses yourself.';
    if (!status.access) return 'Off. PaisaPilot doesn’t have notification access.';
    if (status.paused) {
      return 'Paused. Alerts that arrive now won’t be recorded, even after you resume.';
    }
    if (!status.connected) {
      return 'Waiting for Android to connect. If this doesn’t change, turn access off and on '
          'again.';
    }
    final names = [
      for (final MapEntry(key: source, value: app) in AlertParser.platforms.entries)
        if (status.chosen.contains(source)) app.label,
    ];
    return 'On for ${names.join(', ')}.';
  }

  /// What was recorded and what wasn't, so a gap is never hidden.
  static List<String> coverage(LedgerController controller, CaptureStatus? status) {
    final alerts = controller.data.entries.where((e) => e.source == EntrySource.alert);
    final unread = controller.data.unreadAlerts;
    return [
      if (status == null) 'Payment alerts unavailable. Add expenses by hand.',
      if (alerts.isNotEmpty)
        'Last payment alert recorded: ${_when(alerts.map((e) => e.updatedAt ?? e.at).reduce(_later))}.',
      if (unread > 0)
        unread == 1
            ? '1 payment alert couldn’t be read. Add it by hand.'
            : '$unread payment alerts couldn’t be read. Add them by hand.',
      if (status != null && status.missed > 0)
        '${status.missed == 1 ? '1 alert was' : '${status.missed} alerts were'} dropped. Check for missing payments.',
    ];
  }

  static DateTime _later(DateTime a, DateTime b) => b.isAfter(a) ? b : a;
  static String _when(DateTime at) => '${IstDay.of(at).shortDate}, ${istTime(at)}';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: capture,
    builder: (context, _) {
      final status = capture.status;
      if (status == null) {
        return Panel(
          child: Column(
            children: [
              for (final line in coverage(controller, null)) Text(line),
              TextButton(onPressed: capture.start, child: const Text('Retry payment alerts')),
            ],
          ),
        );
      }
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Payment alerts', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Semantics(
              liveRegion: true,
              child: Text(_state(status), style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
            for (final line in coverage(controller, status)) Text(line),
            const SizedBox(height: 12),
            const Text(
              'Choose the apps to read. We’ve only tested made-up alerts so far, so check what '
              'gets recorded.',
            ),
            for (final MapEntry(key: source, value: app) in AlertParser.platforms.entries)
              _AppSwitch(
                name: app.label,
                on: status.chosen.contains(source),
                installed: status.installed.contains(source),
                onChanged: (on) => capture.choose(source, on: on),
              ),
            if (status.chosen.isNotEmpty)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Pause'),
                value: status.paused,
                onChanged: capture.setPaused,
              ),
            const SizedBox(height: 12),
            const Text(
              'Android’s notification access is broad. It lets PaisaPilot see notifications from '
              'every app on this phone. We check which app sent each one, and only read those from '
              'the apps you choose. We keep the shop, amount, time and reference on this phone, '
              'and never save the notification text to storage.',
            ),
            const SizedBox(height: 12),
            if (status.access)
              TextButton(
                onPressed: () => _openAccess(context),
                child: const Text('Change or remove access'),
              )
            else
              FilledButton(
                onPressed: status.chosen.isEmpty ? null : () => _openAccess(context),
                child: const Text('Open notification access settings'),
              ),
            const SizedBox(height: 12),
            const Text(
              'Up to 50 alerts, including their text, can wait in memory for up to 30 seconds '
              'for an open ledger. Pausing or losing access clears the queue. After a restart '
              'or disconnect we only read new alerts. Add missed payments by hand.',
              style: TextStyle(color: Quiet.muted),
            ),
          ],
        ),
      );
    },
  );
}

class _AppSwitch extends StatelessWidget {
  const _AppSwitch({
    required this.name,
    required this.on,
    required this.installed,
    required this.onChanged,
  });

  final String name;
  final bool on;
  final bool installed;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(name),
    subtitle: installed ? null : const Text('Not installed on this phone'),
    value: on,
    // An app that was removed can still be switched off.
    onChanged: installed || on ? onChanged : null,
  );
}
