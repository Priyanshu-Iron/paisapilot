import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/recap_tile.dart';
import 'package:paisapilot/capture/recorder.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/ui/device_app.dart';

import '../shared.dart';
import 'recap_screen_test.dart' show FakePlayer, FakeRecorder;

/// The Quick Settings tile, with Android's side played by the test.
void main() {
  late FakeRecorder recorder;
  late List<String> asked;
  late bool tapped;
  late bool canAdd;
  late bool added;

  setUp(() => (tapped, canAdd, added) = (false, true, true));

  Future<void> open(WidgetTester tester, {AppLanguage language = AppLanguage.english}) async {
    tester.view
      ..physicalSize = const Size(392, 1800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    asked = [];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(RecapTile.channel, (call) async {
      asked.add(call.method);
      switch (call.method) {
        case 'take':
          final was = tapped;
          tapped = false;
          return was;
        case 'canAdd':
          return canAdd;
        case 'add':
          return added;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(RecapTile.channel, null));
    recorder = FakeRecorder();
    await tester.pumpWidget(
      DeviceApp(
        controller: LedgerController(
          store: MemoryLedgerStore(LedgerData(setup: SetupStage.done, language: language)),
          hints: hints,
          strategies: strategies,
          clock: () => DateTime.parse('2026-12-26T21:30:00+05:30'),
          newId: () => 'e',
        ),
        recap: RecapTools(recorder: recorder, player: FakePlayer()),
        tile: RecapTile(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapWhileOpen(WidgetTester tester) async {
    tapped = true;
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      RecapTile.channel.name,
      const StandardMethodCodec().encodeMethodCall(const MethodCall('tapped')),
      (_) {},
    );
    await tester.pumpAndSettle();
  }

  Finder recorderPage() => find.text('Type what you spent');

  testWidgets('the tile opens the app at the recorder, and records nothing by itself', (
    tester,
  ) async {
    tapped = true;
    await open(tester);
    expect(recorderPage(), findsOneWidget);
    expect(recorder.log, isEmpty);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(recorderPage(), findsNothing, reason: 'One tap opens it once.');
  });

  testWidgets('it also works while the app is open, without a second page', (tester) async {
    await open(tester);
    expect(recorderPage(), findsNothing);
    await tapWhileOpen(tester);
    await tapWhileOpen(tester);
    expect(recorderPage(), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(recorderPage(), findsNothing);
  });

  testWidgets('Settings can ask Android to add it', (tester) async {
    await open(tester);
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    expect(asked, isNot(contains('add')));
    await tester.ensureVisible(find.text('Add the tile'));
    await tester.tap(find.text('Add the tile'));
    await tester.pumpAndSettle();
    expect(asked.where((a) => a == 'add'), hasLength(1));
    expect(find.text('The tile is in Quick Settings.'), findsOneWidget);
  });

  testWidgets('a person who says no to Android is told nothing more', (tester) async {
    added = false;
    await open(tester);
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add the tile'));
    await tester.tap(find.text('Add the tile'));
    await tester.pumpAndSettle();
    expect(find.text('The tile is in Quick Settings.'), findsNothing);
  });

  testWidgets('before Android 13, Settings says how to add it by hand', (tester) async {
    canAdd = false;
    await open(tester);
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    expect(find.text('Add the tile'), findsNothing);
    expect(find.textContaining('drag “Add by voice” in'), findsOneWidget);
  });

  testWidgets('Settings is in Hindi too', (tester) async {
    await open(tester, language: AppLanguage.hindi);
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    expect(find.text('टाइल जोड़ें'), findsOneWidget);
  });
}
