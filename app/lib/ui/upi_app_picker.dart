import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../capture/alert_parser.dart';
import '../discovery/upi_discovery.dart';
import '../domain/payment_app.dart';
import 'theme.dart';
import 'widgets.dart';

typedef _Row = ({PaymentApp app, bool readsAlerts, bool on, bool missing});

/// Lets a person say which of the UPI apps on their phone they use.
///
/// Turning on an app that `AlertParser` can read calls [onSource]. Any other app, such as a bank's,
/// calls [onManual], which should only add its name to Paid via. An app that was picked stays
/// listed after it is uninstalled, so it can still be turned off.
///
/// It looks for apps when it appears and each time the person comes back to PaisaPilot. It never
/// asks for notification access, opens another app or starts a payment.
class UpiAppPicker extends StatefulWidget {
  const UpiAppPicker({
    required this.discovery,
    required this.sources,
    required this.saved,
    required this.onSource,
    required this.onManual,
    super.key,
  });

  /// The owner keeps one of these and disposes it.
  final UpiDiscovery discovery;

  /// Packages whose alerts are on. Null if capture can't say, which locks their switches.
  final Set<String>? sources;

  /// Picked apps whose alerts can't be read.
  final List<PaymentApp> saved;
  final void Function(String package, bool on) onSource;
  final void Function(PaymentApp app, bool on) onManual;

  @override
  State<UpiAppPicker> createState() => _UpiAppPickerState();
}

class _UpiAppPickerState extends State<UpiAppPicker> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Apps can be installed or removed while PaisaPilot is in the background.
    _lifecycle = AppLifecycleListener(onResume: _look);
    _look();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _look() => unawaited(widget.discovery.refresh());

  /// Everything that is installed or picked, apps with a reader first.
  List<_Row> _rows() {
    final UpiAppPicker(:discovery, :sources, :saved) = widget;
    const readable = AlertParser.platforms;
    final looked = discovery.state == UpiDiscoveryState.ready;
    final installed = {for (final app in discovery.apps) app.package};
    final picked = {
      ...?sources,
      for (final app in saved)
        if (!readable.containsKey(app.package)) app.package,
    };
    final apps = {
      for (final app in [...discovery.apps, ...saved])
        if (!readable.containsKey(app.package)) app.package: app,
      // Known by package, so another app's choice of name can't stand in for one of these.
      for (final MapEntry(key: package, value: platform) in readable.entries)
        if (installed.contains(package) || picked.contains(package))
          package: PaymentApp.of(package, platform.label)!,
    };
    final rows = <_Row>[
      for (final app in apps.values)
        (
          app: app,
          readsAlerts: readable.containsKey(app.package),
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

  static String _about(_Row row) {
    if (row.missing) return 'Not found on this phone. Turn it off to remove it.';
    if (row.readsAlerts) return 'PaisaPilot can read its payment alerts, if you allow it.';
    return 'Manual only. You add these payments yourself.';
  }

  void _change(_Row row, bool on) =>
      row.readsAlerts ? widget.onSource(row.app.package, on) : widget.onManual(row.app, on);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.discovery,
    builder: (context, _) {
      final state = widget.discovery.state;
      final note = switch (state) {
        UpiDiscoveryState.checking => 'Looking for UPI apps…',
        UpiDiscoveryState.ready when widget.discovery.apps.isEmpty =>
          'No UPI apps found. You can still add payments yourself.',
        UpiDiscoveryState.ready => null,
        UpiDiscoveryState.unavailable =>
          'We couldn’t check which UPI apps are installed. Anything you picked is still here.',
        UpiDiscoveryState.unsupported =>
          'PaisaPilot can’t see which payment apps are on this phone. Choose Paid via when you '
              'add an expense.',
      };
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Your UPI apps', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            if (note != null) Semantics(liveRegion: true, child: Text(note)),
            if (state == UpiDiscoveryState.unavailable)
              TextButton(onPressed: _look, child: const Text('Try again')),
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
              const Text(
                'We only ask Android which apps can open a UPI payment link. PaisaPilot never '
                'opens them or pays for you, and the list stays on this phone.',
                style: TextStyle(color: Quiet.muted),
              ),
            ],
          ],
        ),
      );
    },
  );
}
