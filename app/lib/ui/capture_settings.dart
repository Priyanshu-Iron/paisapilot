import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/alert_parser.dart';
import '../capture/device_capture.dart';
import '../discovery/upi_discovery.dart';
import '../domain/calendar.dart';
import '../domain/entry.dart';
import '../domain/payment_app.dart';
import '../privacy_policy.dart' show privacyVersion;
import 'privacy.dart';
import 'strings.dart';
import 'theme.dart';
import 'upi_app_picker.dart';
import 'widgets.dart';

/// Where a person picks their UPI apps, gives or removes access, and pauses. Android only.
/// Setup and Settings both show this, so the explanation is always the same.
///
/// No alert is read until they agree on [AlertsConsentScreen], turn on an app that has a reader
/// here and give access in Android's own settings. Picking only apps without a reader never leads to that access.
class CaptureSettings extends StatelessWidget {
  const CaptureSettings({
    required this.capture,
    required this.controller,
    required this.discovery,
    super.key,
  });
  final DeviceCapture capture;
  final LedgerController controller;
  final UpiDiscovery discovery;

  Future<void> _keepInPaidVia(BuildContext context, PaymentApp app, bool on) async {
    final session = controller.generation;
    try {
      await controller.usePaymentApp(app, on: on);
    } on Object {
      // Erasing also refuses the change, and then there is nothing to try again.
      if (!context.mounted || controller.erasing || session != controller.generation) return;
      showMessage(context, Strings.of(controller.data.language).saveFailed);
    }
  }

  /// Whether alerts may be read. Asks on a page of its own unless the person has agreed to what
  /// that page says now. Turning off the last app takes the agreement back.
  Future<bool> _agreed(BuildContext context, {bool withoutApps = false}) async {
    if (controller.data.alertsAgreed >= privacyVersion && !withoutApps) return true;
    final s = Strings.of(controller.data.language);
    final session = controller.generation;
    final agreed = await Navigator.of(context)
        .push(MaterialPageRoute<bool>(builder: (_) => AlertsConsentScreen(s)));
    if (agreed != true || controller.erasing || session != controller.generation) return false;
    try {
      await controller.agreeToAlerts();
      return true;
    } on Object {
      if (context.mounted) showMessage(context, s.saveFailed);
      return false;
    }
  }

  Future<void> _openAccess(BuildContext context, Strings s) async {
    if (capture.status?.access != true && !await _agreed(context)) return;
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
      for (final source in AlertParser.sources)
        if (status.chosen.contains(source)) AlertParser.nameOf(source)!,
    ];
    return s.alertsOn(names.join(', '));
  }

  /// What was recorded and what wasn't, so a gap is never hidden.
  static List<String> coverage(LedgerController controller, CaptureStatus? status) {
    final s = Strings.of(controller.data.language);
    final alerts = controller.data.entries.where(
      (e) => e.source == EntrySource.alert && !e.dismissed,
    );
    final unread = controller.data.unreadAlerts;
    return [
      if (status == null) s.alertsUnavailable,
      if (alerts.isNotEmpty)
        s.lastAlert(_when(alerts.map((e) => e.updatedAt ?? e.at).reduce(_later), s)),
      if (unread > 0) s.unreadAlerts(unread),
      if (status != null && status.missed > 0) s.droppedAlerts(status.missed),
    ];
  }

  static DateTime _later(DateTime a, DateTime b) => b.isAfter(a) ? b : a;
  static String _when(DateTime at, Strings s) => '${s.shortDate(IstDay.of(at))}, ${istTime(at)}';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: capture,
    builder: (context, _) {
      final s = Strings.of(controller.data.language);
      final status = capture.status;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // First whatever the status is, so it isn't rebuilt from scratch when that changes.
          UpiAppPicker(
            strings: s,
            discovery: discovery,
            sources: status?.chosen,
            installedSources: status?.installed ?? const {},
            saved: controller.data.paymentApps,
            mayRead: () => _agreed(context, withoutApps: status?.chosen.isEmpty ?? true),
            onSource: (package, on) => capture.choose(package, on: on),
            onManual: (app, on) => _keepInPaidVia(context, app, on),
          ),
          if (status == null) _unknown(s) else _alerts(context, s, status),
        ],
      );
    },
  );

  Widget _unknown(Strings s) => Panel(
    child: Column(
      children: [
        for (final line in coverage(controller, null)) Text(line),
        TextButton(onPressed: capture.start, child: Text(s.retryAlerts)),
      ],
    ),
  );

  Widget _alerts(BuildContext context, Strings s, CaptureStatus status) => Panel(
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
        if (status.earlierMissed > 0) Text(s.earlierDropped(status.earlierMissed)),
        if (status.hidden > 0) Text(s.hiddenAlerts(status.hidden)),
        if (status.missed + status.earlierMissed + status.hidden > 0)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(onPressed: capture.forgetMissed, child: Text(s.clearDropped)),
          ),
        const SizedBox(height: 12),
        Text(s.chooseApps),
        if (status.chosen.isNotEmpty)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(s.pause),
            value: status.paused,
            onChanged: (on) async {
              if (on || await _agreed(context)) await capture.setPaused(on);
            },
          ),
        const SizedBox(height: 12),
        Text(s.broadAccess),
        PrivacyLink(s),
        const SizedBox(height: 12),
        if (status.access)
          TextButton(onPressed: () => _openAccess(context, s), child: Text(s.changeAccess))
        else
          FilledButton(
            onPressed: status.chosen.isEmpty ? null : () => _openAccess(context, s),
            child: Text(s.openAccess, textAlign: TextAlign.center),
          ),
        if (!status.access && status.chosen.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(s.restrictedHint),
        ],
        const SizedBox(height: 12),
        Text(s.queueNote, style: const TextStyle(color: Quiet.muted)),
      ],
    ),
  );
}
