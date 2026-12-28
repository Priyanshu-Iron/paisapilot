import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../discovery/upi_discovery.dart';
import 'entry_screen.dart';
import 'strings.dart';
import 'widgets.dart';

/// The payments behind one amount. Each can be opened and corrected.
class PaymentsScreen extends StatelessWidget {
  const PaymentsScreen({
    required this.controller,
    required this.discovery,
    required this.title,
    required this.ids,
    super.key,
  });
  final LedgerController controller;
  final UpiDiscovery? discovery;
  final String title;
  final List<String> ids;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => ScreenBody(
          children: [
            for (final id in ids)
              if (controller.ledger[id] case final item?)
                EntryRow(
                  strings: Strings.of(controller.data.language),
                  item: item,
                  showDate: true,
                  onTap: () => openEntry(context, controller, id, discovery: discovery),
                ),
          ],
        ),
      ),
    ),
  );
}
