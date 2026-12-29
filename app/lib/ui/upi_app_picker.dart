import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../capture/alert_parser.dart';
import '../discovery/upi_discovery.dart';
import '../domain/payment_app.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// Looks for UPI apps when a widget appears and each time the person comes back to PaisaPilot,
/// because apps can be installed or removed while it is in the background.
mixin LooksForUpiApps<T extends StatefulWidget> on State<T> {
  /// Null where there is no phone to ask, as in the browser demo.
  UpiDiscovery? get discovery;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: look);
    look();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void look() => unawaited(discovery?.refresh());
}

typedef _Row = ({PaymentApp app, bool readsAlerts, bool on, bool missing});

/// Lets a person say which of the UPI apps on their phone they use.
///
/// Turning on an app that `AlertParser` can read calls [onSource]. A bank app asks first, each one
/// by itself, because a bank also sends balances and offers. Any other app calls [onManual], which
/// should only keep its name in Paid via. An app that was picked stays listed after it is
/// uninstalled, so it can still be turned off.
///
/// It never asks for notification access, opens another app or starts a payment.
class UpiAppPicker extends StatefulWidget {
  const UpiAppPicker({
    required this.strings,
    required this.discovery,
    required this.sources,
    required this.saved,
    required this.onSource,
    required this.onManual,
    this.installedSources = const {},
    this.mayRead,
    super.key,
  });

  final Strings strings;

  /// Shared by the whole app. Whoever made it disposes it.
  final UpiDiscovery discovery;

  /// Packages whose alerts are on. Null if capture can't say, which locks their switches.
  final Set<String>? sources;

  /// Apps with a reader that capture found on this phone. A bank app may open no UPI links, and
  /// then [discovery] doesn't know about it.
  final Set<String> installedSources;

  /// Picked apps whose alerts can't be read.
  final List<PaymentApp> saved;
  final void Function(String package, bool on) onSource;

  /// Asked before an app's alerts are turned on, and before anything a bank app asks by itself.
  final Future<bool> Function()? mayRead;
  final void Function(PaymentApp app, bool on) onManual;

  @override
  State<UpiAppPicker> createState() => _UpiAppPickerState();
}

class _UpiAppPickerState extends State<UpiAppPicker> with LooksForUpiApps<UpiAppPicker> {
  @override
  UpiDiscovery get discovery => widget.discovery;

  /// Everything that is installed or picked, apps with a reader first.
  List<_Row> _rows() {
    final UpiAppPicker(:discovery, :sources, :saved) = widget;
    final readable = AlertParser.sources;
    final looked = discovery.state == UpiDiscoveryState.ready;
    final installed = {
      for (final app in discovery.apps) app.package,
      ...widget.installedSources.where(AlertParser.bankApps.containsKey),
    };
    final picked = {
      ...?sources,
      for (final app in saved)
        if (!readable.contains(app.package)) app.package,
    };
    final apps = {
      for (final app in [...discovery.apps, ...saved])
        if (!readable.contains(app.package)) app.package: app,
      // Known by package, so another app's choice of name can't stand in for one of these.
      for (final package in readable)
        if (installed.contains(package) || picked.contains(package))
          package: PaymentApp.of(package, AlertParser.nameOf(package))!,
    };
    final rows = <_Row>[
      for (final app in apps.values)
        (
          app: app,
          readsAlerts: readable.contains(app.package),
          on: picked.contains(app.package),
          // Only a completed look can say that an app is gone.
          missing: looked && !installed.contains(app.package),
        ),
    ];
    return rows..sort((a, b) {
      if (a.readsAlerts != b.readsAlerts) return a.readsAlerts ? -1 : 1;
      final byName = a.app.name.toLowerCase().compareTo(b.app.name.toLowerCase());
      return byName != 0 ? byName : a.app.package.compareTo(b.app.package);
    });
  }

  String _about(_Row row) {
    final s = widget.strings;
    if (row.missing) return s.appMissing;
    if (!row.readsAlerts) return s.appManualOnly;
    // A locked switch looks off, but its alerts may still be read.
    return widget.sources == null ? s.appAlertsUnknown : s.appReadsAlerts;
  }

  Future<void> _change(_Row row, bool on) async {
    final PaymentApp(:package, :name) = row.app;
    if (!row.readsAlerts) return widget.onManual(row.app, on);
    if (on) {
      if (widget.mayRead case final mayRead? when !await mayRead()) return;
      if (!mounted) return;
      if (AlertParser.bankApps.containsKey(package) && !await _allows(name)) return;
    }
    if (mounted) widget.onSource(package, on);
  }

  Future<bool> _allows(String app) async {
    final s = widget.strings;
    final allowed = await showDialog<bool>(
      context: context,
      builder: (context) => Speech(
        s.safety,
        child: AlertDialog(
          scrollable: true,
          title: Text(s.bankConsentTitle(app)),
          content: Text(s.bankConsentBody),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(s.notNow)),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(s.bankConsentAllow(app)),
            ),
          ],
        ),
      ),
    );
    return allowed ?? false;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.discovery,
    builder: (context, _) {
      final s = widget.strings;
      final state = widget.discovery.state;
      final note = switch (state) {
        UpiDiscoveryState.checking => s.upiAppsChecking,
        UpiDiscoveryState.ready when widget.discovery.apps.isEmpty => s.upiAppsNone,
        UpiDiscoveryState.ready => null,
        UpiDiscoveryState.unavailable => s.upiAppsUnavailable,
        UpiDiscoveryState.unsupported => s.upiAppsUnsupported,
      };
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(s.upiAppsTitle, style: Theme.of(context).textTheme.titleMedium),
            ),
            const SizedBox(height: 4),
            if (note != null) Semantics(liveRegion: true, child: Text(note)),
            if (state == UpiDiscoveryState.unavailable)
              TextButton(onPressed: look, child: Text(s.retry)),
            for (final row in _rows())
              SwitchListTile(
                key: ValueKey(row.app.package),
                contentPadding: EdgeInsets.zero,
                title: Text(row.app.name),
                subtitle: Text(_about(row)),
                value: row.on,
                onChanged: row.readsAlerts && widget.sources == null
                    ? null
                    : (on) => _change(row, on),
              ),
            if (state != UpiDiscoveryState.unsupported) ...[
              const SizedBox(height: 8),
              Text(s.upiAppsPrivacy, style: const TextStyle(color: Quiet.muted)),
            ],
          ],
        ),
      );
    },
  );
}
