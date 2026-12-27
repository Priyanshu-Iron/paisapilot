import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/assistant/gateway.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/demo/demo.dart';
import 'package:paisapilot/domain/entry.dart';

import 'shared.dart';

/// A ledger that already holds the demo's week, for tests of the screens after setup.
extension SampleWeek on Demo {
  static const source = 'sample.payments';

  LedgerController controller({AssistantConnection? assistant}) {
    var ids = 0;
    String newId() => 'demo-${++ids}';
    return LedgerController(
      store: MemoryLedgerStore(LedgerData(entries: entries)),
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: newId,
      parser: AlertParser(allowedSources: const {source}, newId: newId),
      assistant: assistant,
    );
  }

  /// Runs one of the demo's alerts through the real parser.
  Future<Entry?> play(LedgerController controller, int index) => controller.captureAlert(
    source: source,
    texts: [Demo.alerts[index]],
    receivedAt: Demo.alertTime(index, now),
  );
}
