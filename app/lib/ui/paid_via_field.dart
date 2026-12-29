import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/alert_parser.dart';
import '../discovery/upi_discovery.dart';
import '../domain/entry.dart';
import '../domain/payment_app.dart';
import 'strings.dart';
import 'upi_app_picker.dart';
import 'widgets.dart';

const PaidVia unknownPaidVia = (platform: PaymentPlatform.unknown, app: null);

/// The banks whose own alerts told of this payment. That says who reported it, not which app or card
/// paid, so it is shown next to Paid via and never fills it in.
List<String> reportingBanks(LedgerController controller, String id) => [
  for (final source in controller.ledger.reportersOf(id)) ?AlertParser.bankApps[source],
];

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

  /// An older payment may have been made with an app that is gone by now, so those are offered too,
  /// behind a choice of their own.
  final bool past;

  @override
  State<PaidViaField> createState() => _PaidViaFieldState();
}

class _PaidViaFieldState extends State<PaidViaField> with LooksForUpiApps<PaidViaField> {
  @override
  UpiDiscovery? get discovery => widget.discovery;

  /// What was recorded when this opened stays on offer after something else is picked.
  late final _before = widget.value;

  /// Goes up to make the field show [PaidViaField.value] again.
  var _shown = 0;

  bool get _detectsApps =>
      widget.discovery != null && widget.discovery!.state != UpiDiscoveryState.unsupported;

  static List<String> _names(Iterable<PaymentApp> apps) =>
      paidViaNames(apps.where((app) => !AlertParser.platforms.containsKey(app.package)));

  /// Android lists only confirmed installed UPI apps. Generic payment choices remain available
  /// if discovery fails; iOS and the fictional browser demo retain their manual choices.
  List<PaidVia> get _choices {
    final installed = widget.discovery?.apps ?? const <PaymentApp>[];
    final knownInstalled = {for (final app in installed) ?AlertParser.platforms[app.package]};
    final choices = <PaidVia>{
      for (final platform in PaymentPlatform.values)
        if (!_detectsApps ||
            !AlertParser.platforms.containsValue(platform) ||
            knownInstalled.contains(platform)) ...[
          if (platform == PaymentPlatform.otherUpi)
            for (final name in _names(
              _detectsApps ? installed : widget.controller.data.paymentApps,
            ))
              (platform: platform, app: name),
          (platform: platform, app: null),
        ],
      if (widget.past) _before,
      // An app that disappears while this is open stays chosen.
      widget.value,
    };
    return choices.toList();
  }

  /// Apps that aren't on this phone now: the built-in ones, those kept for Paid via, and those
  /// that earlier payments were made with.
  List<PaidVia> get _elsewhere {
    final offered = _choices.toSet();
    final data = widget.controller.data;
    return <PaidVia>{
      for (final platform in AlertParser.platforms.values) (platform: platform, app: null),
      for (final name in _names(data.paymentApps)) (platform: PaymentPlatform.otherUpi, app: name),
      for (final e in data.entries)
        if (e.paymentApp != null) (platform: e.paymentPlatform, app: e.paymentApp),
    }.difference(offered).toList();
  }

  String _name(PaidVia via) =>
      via.app ?? Strings.of(widget.controller.data.language).platform(via.platform);

  Future<void> _askElsewhere() async {
    final s = Strings.of(widget.controller.data.language);
    final picked = await showDialog<PaidVia>(
      context: context,
      builder: (context) => Speech(
        s,
        child: SimpleDialog(
          title: Text(s.anotherApp),
          children: [
            for (final via in _elsewhere)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, via),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(_name(via)),
                ),
              ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (picked != null) widget.onChanged(picked);
    setState(() => _shown++);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.discovery]),
    builder: (context, _) => DropdownButtonFormField<PaidVia?>(
      key: ValueKey(_shown),
      initialValue: widget.value,
      isExpanded: true,
      decoration: InputDecoration(labelText: widget.label),
      items: [
        for (final choice in _choices)
          DropdownMenuItem(
            value: choice,
            child: Text(_name(choice), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        if (widget.past && _detectsApps && _elsewhere.isNotEmpty)
          DropdownMenuItem(child: Text(Strings.of(widget.controller.data.language).anotherApp)),
      ],
      onChanged: (value) => value == null ? _askElsewhere() : widget.onChanged(value),
    ),
  );
}
