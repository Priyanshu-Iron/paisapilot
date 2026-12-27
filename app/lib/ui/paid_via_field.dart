import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/alert_parser.dart';
import '../discovery/upi_discovery.dart';
import '../domain/entry.dart';
import '../domain/payment_app.dart';
import 'strings.dart';
import 'upi_app_picker.dart';

const PaidVia unknownPaidVia = (platform: PaymentPlatform.unknown, app: null);

/// Asks how a payment was made. With a [discovery], it also offers the UPI apps it finds on this
/// phone, including bank apps.
class PaidViaField extends StatefulWidget {
  const PaidViaField({
    required this.controller,
    required this.discovery,
    required this.value,
    required this.onChanged,
    required this.label,
    this.past = false,
    super.key,
  });

  final LedgerController controller;
  final UpiDiscovery? discovery;
  final PaidVia value;
  final ValueChanged<PaidVia> onChanged;
  final String label;

  /// An older payment may have been made with an app that is gone by now, so every built-in one is
  /// offered.
  final bool past;

  @override
  State<PaidViaField> createState() => _PaidViaFieldState();
}

class _PaidViaFieldState extends State<PaidViaField> with LooksForUpiApps<PaidViaField> {
  @override
  UpiDiscovery? get discovery => widget.discovery;

  /// Android lists only confirmed installed UPI apps. Generic payment choices remain available
  /// if discovery fails; iOS and the fictional browser demo retain their manual choices.
  List<PaidVia> get _choices {
    final discovery = widget.discovery;
    final detectsApps = discovery != null && discovery.state != UpiDiscoveryState.unsupported;
    final installed = discovery?.apps ?? const <PaymentApp>[];
    final knownInstalled = {for (final app in installed) ?AlertParser.platforms[app.package]};
    final saved = widget.controller.data.paymentApps;
    final apps = [
      if (detectsApps) ...installed,
      if (!detectsApps || widget.past) ...saved,
    ].where((app) => !AlertParser.platforms.containsKey(app.package));
    final choices = <PaidVia>[
      for (final platform in PaymentPlatform.values)
        if (widget.past ||
            !detectsApps ||
            !AlertParser.platforms.containsValue(platform) ||
            knownInstalled.contains(platform)) ...[
          if (platform == PaymentPlatform.otherUpi)
            for (final name in paidViaNames(apps)) (platform: platform, app: name),
          (platform: platform, app: null),
        ],
    ];
    // An app that disappears while this is open stays chosen.
    return choices.contains(widget.value) ? choices : [...choices, widget.value];
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.discovery]),
    builder: (context, _) => DropdownButtonFormField<PaidVia>(
      initialValue: widget.value,
      isExpanded: true,
      decoration: InputDecoration(labelText: widget.label),
      items: [
        for (final choice in _choices)
          DropdownMenuItem(
            value: choice,
            child: Text(
              choice.app ?? Strings.of(widget.controller.data.language).platform(choice.platform),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (value) => widget.onChanged(value ?? unknownPaidVia),
    ),
  );
}
