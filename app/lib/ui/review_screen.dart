import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../discovery/upi_discovery.dart';
import 'entry_screen.dart';
import 'strings.dart';
import 'widgets.dart';

class ReviewScreen extends StatelessWidget {
  const ReviewScreen({required this.controller, this.discovery, super.key});
  final LedgerController controller;
  final UpiDiscovery? discovery;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Review')),
    body: ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final items = controller.ledger.needsReview;
        return ScreenBody(
          children: [
            if (items.isEmpty)
              const Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Nothing to check', style: TextStyle(fontWeight: FontWeight.w600)),
                    SizedBox(height: 4),
                    Text('Your total includes every payment we could read.'),
                  ],
                ),
              )
            else
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text('Only you can settle these. Leave any of them for later.'),
              ),
            for (final r in items)
              EntryRow(
                strings: Strings.of(controller.data.language),
                item: r,
                showDate: true,
                onTap: () => openEntry(context, controller, r.entry.id, discovery: discovery),
              ),
          ],
        );
      },
    ),
  );
}
