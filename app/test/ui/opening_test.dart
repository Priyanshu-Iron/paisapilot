import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/ui/brand.dart';
import 'package:paisapilot/ui/device_app.dart';
import 'package:paisapilot/ui/setup_screen.dart';

import '../shared.dart';

/// A ledger that takes as long to open as a test wants.
class SlowStore extends MemoryLedgerStore {
  SlowStore(super.data);
  final opened = Completer<void>();

  @override
  Future<LedgerData> load() async {
    await opened.future;
    return super.load();
  }
}

/// The mark that gives way to the first screen, once each time the app starts.
void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  final leaving = find.byType(OpeningReveal);

  Future<SlowStore> start(WidgetTester tester, {SetupStage setup = SetupStage.done}) async {
    tester.view
      ..physicalSize = const Size(392, 850)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = SlowStore(LedgerData(setup: setup));
    final controller = LedgerController(
      store: store,
      hints: hints,
      strategies: strategies,
      clock: () => DateTime.parse('2026-12-29T18:00:00+05:30'),
      newId: () => 'typed',
    );
    await tester.pumpWidget(DeviceApp(controller: controller));
    return store;
  }

  Future<void> ready(WidgetTester tester, SlowStore store) async {
    store.opened.complete();
    // Opening ends between frames, and the next frame has the first screen.
    await tester.idle();
    await tester.pump();
  }

  testWidgets('waits for the ledger and nothing else', (tester) async {
    final store = await start(tester);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(OpeningScreen), findsOneWidget);
    expect(leaving, findsNothing);

    await ready(tester, store);
    expect(find.byType(OpeningScreen), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget, reason: 'in the very next frame');
    expect(leaving, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(leaving, findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('the first screen can be tapped and read out while the mark leaves', (tester) async {
    final handle = tester.ensureSemantics();
    await ready(tester, await start(tester));
    expect(leaving, findsOneWidget);
    expect(find.text('PaisaPilot'), findsNWidgets(2));
    expect(
      find.semantics.byLabel(RegExp('^PaisaPilot')),
      findsOne,
      reason: 'only the title on Today',
    );
    await tester.tap(find.text('Insights'));
    await tester.pump(const Duration(milliseconds: 16));
    expect(leaving, findsOneWidget);
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 2);
    await tester.pumpAndSettle();
    handle.dispose();
  });

  for (final hertz in [60, 90, 120]) {
    testWidgets('draws every frame of a $hertz Hz screen, in the same time', (tester) async {
      await ready(tester, await start(tester));
      final frame = Duration(microseconds: 1000000 ~/ hertz);
      final seen = <double>{};
      var frames = 0;
      while (leaving.evaluate().isNotEmpty) {
        seen.add(
          tester
              .widget<FadeTransition>(
                find.descendant(of: leaving, matching: find.byType(FadeTransition)).last,
              )
              .opacity
              .value,
        );
        await tester.pump(frame);
        frames++;
      }
      expect(frames * frame.inMicroseconds / 1000, closeTo(420, 40));
      // The mark holds still at first, then every frame is a new one.
      expect(seen.length, greaterThan(frames * .5));
    });
  }

  testWidgets('doesn’t play again when the app comes back', (tester) async {
    await ready(tester, await start(tester));
    await tester.pumpAndSettle();
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pump();
      expect(leaving, findsNothing);
    }
  });

  testWidgets('leaves first-time setup to its own opening', (tester) async {
    await ready(tester, await start(tester, setup: SetupStage.fresh));
    expect(find.byType(SetupScreen), findsOneWidget);
    expect(leaving, findsNothing);
    await tester.pumpAndSettle();
  });

  for (final (phone, features) in const [
    ('Android', FakeAccessibilityFeatures(disableAnimations: true)),
    ('iPhone', FakeAccessibilityFeatures(reduceMotion: true)),
  ]) {
    testWidgets('nothing moves if an $phone is set to less motion', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = features;
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final store = await start(tester);
      expect(find.text('Opening your ledger'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await ready(tester, store);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(leaving, findsNothing);
      await tester.pumpAndSettle();
    });
  }
}
