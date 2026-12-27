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
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final s = Strings.of(controller.data.language);
      return Speech(
        s,
        child: Scaffold(
          appBar: AppBar(title: Text(s.review)),
          body: Builder(
            builder: (context) {
              final items = controller.ledger.needsReview;
              return ScreenBody(
                children: [
                  if (items.isEmpty)
                    Panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.nothingToCheck,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          Text(s.allIncluded),
                        ],
                      ),
                    )
                  else
                    Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(s.onlyYou)),
                  for (final r in items)
                    EntryRow(
                      strings: s,
                      item: r,
                      showDate: true,
                      onTap: () => openEntry(context, controller, r.entry.id, discovery: discovery),
                    ),
                ],
              );
            },
          ),
        ),
      );
    },
  );
}
