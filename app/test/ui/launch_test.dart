import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/app_openings.dart';
import 'package:paisapilot/capture/shared_intake.dart';
import 'package:paisapilot/capture/waiting_files.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/ui/brand.dart';
import 'package:paisapilot/ui/device_app.dart';
import 'package:paisapilot/ui/privacy.dart';
import 'package:paisapilot/ui/setup_screen.dart';
import 'package:paisapilot/ui/strings.dart';
import 'package:paisapilot/ui/theme.dart';
import 'package:paisapilot/ui/whats_new.dart';

import '../shared.dart';

/// A ledger that takes as long to open as a test wants.
class SlowStore extends MemoryLedgerStore {
  SlowStore(super.data);
  final opened = Completer<void>();
  Object? problem;

  @override
  Future<LedgerData> load() async {
    await opened.future;
    if (problem case final problem?) throw problem;
    return super.load();
  }
}

/// The full-screen logo, once each time the app starts.
void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  const ms = Duration(milliseconds: 1);
  final now = DateTime.parse('2026-12-29T18:00:00+05:30');
  final launch = find.byType(LaunchScreen);
  final app = find.byType(NavigationBar);
  late LedgerController controller;

  /// The first frame. The ledger is ready before it unless [slow].
  Future<SlowStore> start(
    WidgetTester tester, {
    SetupStage setup = SetupStage.done,
    bool slow = false,
    SharedIntake? intake,
    AppOpenings? openings,
    int? newsBuild,
  }) async {
    tester.view
      ..physicalSize = const Size(392, 850)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = SlowStore(LedgerData(setup: setup));
    if (!slow) store.opened.complete();
    controller = LedgerController(
      store: store,
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'typed',
    );
    await tester.pumpWidget(
      DeviceApp(
        controller: controller,
        intake: intake,
        openings: openings,
        newsBuild: newsBuild,
        launch: true,
      ),
    );
    return store;
  }

  /// Pumps every [frame] until [gone], and says how long that took.
  Future<Duration> until(
    WidgetTester tester,
    bool Function() gone, {
    Duration frame = const Duration(milliseconds: 10),
    void Function()? each,
  }) async {
    var spent = Duration.zero;
    while (!gone()) {
      each?.call();
      await tester.pump(frame);
      spent += frame;
      expect(spent, lessThan(const Duration(seconds: 5)));
    }
    return spent;
  }

  for (final hertz in [60, 90, 120]) {
    testWidgets('fills the screen for a second, drawing every frame at $hertz Hz', (tester) async {
      await start(tester);
      expect(tester.getSize(launch), const Size(392, 850));
      expect(app, findsNothing);
      final seen = <double>{};
      var frames = 0;
      final spent = await until(
        tester,
        () => launch.evaluate().isEmpty,
        frame: Duration(microseconds: 1000000 ~/ hertz),
        each: () {
          frames++;
          seen.add(LaunchScreen.courseOf(tester.element(launch)));
        },
      );
      expect(spent.inMilliseconds, inInclusiveRange(960, 1070));
      // It holds still for a while at the end. Until then every frame is a new one.
      expect(seen.length, greaterThan(frames * .7));
      expect(app, findsOneWidget);
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  }

  testWidgets('starts as the plain colour the phone was already showing', (tester) async {
    await start(tester);
    final page = tester.widget<ColoredBox>(
      find.descendant(of: launch, matching: find.byType(ColoredBox)).first,
    );
    expect(page.color, Quiet.teal);
    expect(LaunchScreen.courseOf(tester.element(launch)), 0);
    String read(String path) => File(path).readAsStringSync();
    const res = 'android/app/src/main/res';
    final hex = (page.color.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0');
    expect(read('$res/values/colors.xml'), contains('<color name="launch">#$hex</color>'));
    for (final file in ['values/styles.xml', 'values-night/styles.xml']) {
      expect(
        read('$res/$file'),
        contains('SplashScreenBackground" tools:targetApi="31">@color/launch<'),
      );
    }
    final [_, red, green, blue] = RegExp(r'red="([\d.]+)" green="([\d.]+)" blue="([\d.]+)"')
        .firstMatch(read('ios/Runner/Base.lproj/LaunchScreen.storyboard'))!
        .groups([0, 1, 2, 3]);
    expect(double.parse(red!), closeTo(page.color.r, .001));
    expect(double.parse(green!), closeTo(page.color.g, .001));
    expect(double.parse(blue!), closeTo(page.color.b, .001));
    await tester.pumpAndSettle();
  });

  testWidgets('builds the app only once the logo has settled', (tester) async {
    await start(tester);
    final built = await until(tester, () => app.evaluate().isNotEmpty);
    expect(built.inMilliseconds, inInclusiveRange(600, 720));
    await tester.pumpAndSettle();
  });

  testWidgets('nothing under it can be tapped by accident until it fades', (tester) async {
    await start(tester);
    await until(tester, () => app.evaluate().isNotEmpty);
    await tester.tapAt(tester.getCenter(find.text('Insights')));
    await tester.pump(ms * 10);
    expect(tester.widget<NavigationBar>(app).selectedIndex, 0);

    await tester.pump(ms * 200);
    expect(launch, findsOneWidget);
    await tester.tap(find.text('Insights'));
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationBar>(app).selectedIndex, 2);
  });

  testWidgets('a slow ledger holds the logo, then says it is still opening', (tester) async {
    final store = await start(tester, slow: true);
    await tester.pump();
    await tester.pump(ms * 1000);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pump(ms * 1000);
    await tester.pump(ms * 300);
    expect(find.bySemanticsLabel('Opening your ledger'), findsOneWidget);
    expect(app, findsNothing);

    store.opened.complete();
    await tester.idle();
    final spent = await until(tester, () => launch.evaluate().isEmpty);
    expect(spent.inMilliseconds, lessThan(280), reason: 'no second wait');
    expect(app, findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('a ledger that can’t be opened still says so', (tester) async {
    final store = await start(tester, slow: true);
    store
      ..problem = const LedgerLocked()
      ..opened.complete();
    await tester.pumpAndSettle();
    expect(launch, findsNothing);
    expect(find.text('We can’t open your ledger'), findsOneWidget);
  });

  testWidgets('goes on to first-time setup', (tester) async {
    await start(tester, setup: SetupStage.fresh);
    await tester.pumpAndSettle();
    expect(launch, findsNothing);
    expect(find.byType(SetupScreen), findsOneWidget);
  });

  testWidgets('goes on to the privacy notice and what’s new after an update', (tester) async {
    await start(tester, newsBuild: currentBuild);
    await tester.pumpAndSettle();
    expect(find.byType(PrivacyNewsScreen), findsOneWidget);
    await tester.tap(find.text(Strings.english.gotIt));
    await tester.pumpAndSettle();
    expect(find.byType(WhatsNewScreen), findsOneWidget);
  });

  testWidgets('doesn’t play again when the app comes back, or after an erase', (tester) async {
    await start(tester);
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
      expect(launch, findsNothing);
    }
    unawaited(controller.eraseAll());
    await tester.pump();
    expect(launch, findsNothing);
    await tester.pumpAndSettle();
    expect(launch, findsNothing);
    expect(find.byType(SetupScreen), findsOneWidget);
  });

  testWidgets('leaving in the middle doesn’t strand it', (tester) async {
    await start(tester);
    await tester.pump(ms * 300);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(const Duration(minutes: 1));
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(launch, findsNothing);
    expect(app, findsOneWidget);
  });

  testWidgets('a tap on a widget or a question still arrives', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    Map<String, Object?>? waiting = {'to': 'save'};
    messenger.setMockMethodCallHandler(AppOpenings.channel, (_) async {
      final was = waiting;
      waiting = null;
      return was;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(AppOpenings.channel, null));
    await start(tester, openings: AppOpenings());
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationBar>(app).selectedIndex, 3);
  });

  testWidgets('a shared message still arrives', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    String? shared = 'Rs 80 debited from a/c XX1234 to NEEM CAFE.';
    messenger.setMockMethodCallHandler(SharedIntake.channel, (call) async {
      if (call.method != 'takeMessage') return const <Object?>[];
      final was = shared;
      shared = null;
      return was;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SharedIntake.channel, null));
    final intake = SharedIntake(
      WaitingFiles(null, clock: () => now, newId: () => 'w'),
      clock: () => now,
    );
    addTearDown(intake.dispose);
    await start(tester, intake: intake);
    await tester.pumpAndSettle();
    expect(find.text('Neem Cafe'), findsOneWidget);
  });

  testWidgets('the phone’s own icons stay readable on it and after it', (tester) async {
    await start(tester);
    await tester.pump(ms * 100);
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.light);
    await tester.pumpAndSettle();
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.dark);
  });

  for (final (phone, features) in const [
    ('Android', FakeAccessibilityFeatures(disableAnimations: true)),
    ('iPhone', FakeAccessibilityFeatures(reduceMotion: true)),
  ]) {
    testWidgets('an $phone set to less motion gets a still logo and no wait', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = features;
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final store = await start(tester, slow: true);
      expect(launch, findsOneWidget);
      final name = find.ancestor(
        of: find.descendant(of: launch, matching: find.text('PaisaPilot')),
        matching: find.byType(FadeTransition),
      );
      for (final fade in tester.widgetList<FadeTransition>(name)) {
        expect(fade.opacity.value, 1);
      }
      expect(find.text('Opening your ledger'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
      store.opened.complete();
      await tester.idle();
      await tester.pump();
      expect(launch, findsNothing);
      expect(app, findsOneWidget);
      await tester.pumpAndSettle();
    });
  }

  testWidgets('a small phone with large text shows all of it', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await start(tester);
    tester.view.physicalSize = const Size(320, 480);
    await tester.pump(ms * 700);
    expect(tester.takeException(), isNull);
    final name = tester.getRect(
      find.descendant(of: launch, matching: find.text('PaisaPilot')).first,
    );
    expect(const Rect.fromLTWH(0, 0, 320, 480).contains(name.topLeft), isTrue);
    expect(const Rect.fromLTWH(0, 0, 320, 480).contains(name.bottomRight), isTrue);
    await tester.pumpAndSettle();
  });
}
