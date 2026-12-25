import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/alert_parser.dart';
import '../capture/device_capture.dart';
import '../domain/calendar.dart';
import '../domain/entry.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// Where a person chooses the payment apps, gives or removes access, and pauses. Android only.
/// Setup and Settings both show this, so the explanation is always the same.
///
/// Nothing is on until they choose an app here and turn on access in Android's own settings.
class CaptureSettings extends StatelessWidget {
  const CaptureSettings({required this.capture, required this.controller, super.key});
  final DeviceCapture capture;
  final LedgerController controller;

  Future<void> _openAccess(BuildContext context, Strings s) async {
    final opened = await capture.openAccessSettings();
    if (opened || !context.mounted) return;
    showMessage(context, s.accessHint);
  }

  static String? saveWarning(Strings s, CaptureStatus status) {
    if (status.stalled) return s.alertStalled;
    if (status.unsaved) return s.alertsUnsaved;
    return null;
  }

  static String _state(Strings s, CaptureStatus status) {
    if (saveWarning(s, status) case final warning?) return warning;
    if (status.chosen.isEmpty) return s.alertsOff;
    if (!status.access) return s.alertsDenied;
    if (status.paused) return s.alertsPaused;
    if (!status.connected) return s.alertsConnecting;
    final names = [
      for (final MapEntry(key: source, value: app) in AlertParser.platforms.entries)
        if (status.chosen.contains(source)) app.label,
    ];
    return s.alertsOn(names.join(', '));
  }

  /// What was recorded and what wasn't, so a gap is never hidden.
  static List<String> coverage(LedgerController controller, CaptureStatus? status) {
    final s = Strings.of(controller.data.language);
    final alerts = controller.data.entries.where((e) => e.source == EntrySource.alert);
    final unread = controller.data.unreadAlerts;
    return [
      if (status == null) s.alertsUnavailable,
      if (alerts.isNotEmpty)
        s.lastAlert(_when(alerts.map((e) => e.updatedAt ?? e.at).reduce(_later))),
      if (unread > 0) s.unreadAlerts(unread),
      if (status != null && status.missed > 0) s.droppedAlerts(status.missed),
    ];
  }

  static DateTime _later(DateTime a, DateTime b) => b.isAfter(a) ? b : a;
  static String _when(DateTime at) => '${IstDay.of(at).shortDate}, ${istTime(at)}';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: capture,
    builder: (context, _) {
      final s = Strings.of(controller.data.language);
      final status = capture.status;
      if (status == null) {
        return Panel(
          child: Column(
            children: [
              for (final line in coverage(controller, null)) Text(line),
              TextButton(onPressed: capture.start, child: Text(s.retryAlerts)),
            ],
          ),
        );
      }
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.alertsTitle, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Semantics(
              liveRegion: true,
              child: Text(_state(s, status), style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
            for (final line in coverage(controller, status)) Text(line),
            const SizedBox(height: 12),
            Text(s.chooseApps),
            for (final MapEntry(key: source, value: app) in AlertParser.platforms.entries)
              _AppSwitch(
                name: app.label,
                on: status.chosen.contains(source),
                missing: status.installed.contains(source) ? null : s.notInstalled,
                onChanged: (on) => capture.choose(source, on: on),
              ),
            if (status.chosen.isNotEmpty)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s.pause),
                value: status.paused,
                onChanged: capture.setPaused,
              ),
            const SizedBox(height: 12),
            Text(s.broadAccess),
            const SizedBox(height: 12),
            if (status.access)
              TextButton(onPressed: () => _openAccess(context, s), child: Text(s.changeAccess))
            else
              FilledButton(
                onPressed: status.chosen.isEmpty ? null : () => _openAccess(context, s),
                child: Text(s.openAccess, textAlign: TextAlign.center),
              ),
            const SizedBox(height: 12),
            Text(s.queueNote, style: const TextStyle(color: Quiet.muted)),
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
    required this.missing,
    required this.onChanged,
  });

  final String name;
  final bool on;

  /// Says that the app isn't on this phone, or null if it is.
  final String? missing;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(name),
    subtitle: switch (missing) {
      final missing? => Text(missing),
      null => null,
    },
    value: on,
    // An app that was removed can still be switched off.
    onChanged: missing == null || on ? onChanged : null,
  );
}
