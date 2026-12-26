import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/evening_reminder.dart';
import 'package:paisapilot/capture/recorder.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/ui/device_app.dart';

import '../shared.dart';
import 'recap_screen_test.dart' show FakePlayer, FakeRecorder;

class FakeReminder extends EveningReminder {
  var allowed = true;
  var starts = 0;

  @override
  Future<void> start() async => starts++;

  @override
  Future<bool> turnOn(DayTime time) async {
    if (allowed) at = time;
    return allowed;
  }

  @override
  Future<void> turnOff() async => at = null;
}

void main() {
  late FakeReminder reminder;
  late LedgerController controller;
  late FakeRecorder recorder;

  Future<void> open(WidgetTester tester, {AppLanguage language = AppLanguage.english}) async {
    tester.view
      ..physicalSize = const Size(392, 1800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    reminder = FakeReminder();
    recorder = FakeRecorder();
    controller = LedgerController(
      store: MemoryLedgerStore(LedgerData(setup: SetupStage.done, language: language)),
      hints: hints,
      strategies: strategies,
      clock: () => DateTime.parse('2026-12-26T21:30:00+05:30'),
      newId: () => 'e',
    );
    await tester.pumpWidget(
      DeviceApp(
        controller: controller,
        recap: RecapTools(recorder: recorder, player: FakePlayer()),
        reminder: reminder,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> settings(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
  }

  testWidgets('is off until the person switches it on, at 21:00 unless changed', (tester) async {
    await open(tester);
    expect(reminder.starts, 1);
    await settings(tester);
    expect(find.text('Evening reminder'), findsOneWidget);
    expect(reminder.at, isNull);
    await tester.tap(find.widgetWithText(SwitchListTile, 'Evening reminder'));
    await tester.pumpAndSettle();
    expect(reminder.at, (hour: 21, minute: 0));
    expect(find.text('Every day at about 21:00'), findsOneWidget);
    await tester.tap(find.widgetWithText(SwitchListTile, 'Evening reminder'));
    await tester.pumpAndSettle();
    expect(reminder.at, isNull);
  });

  testWidgets('says so when notifications are blocked', (tester) async {
    await open(tester);
    reminder.allowed = false;
    await settings(tester);
    await tester.tap(find.widgetWithText(SwitchListTile, 'Evening reminder'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Allow notifications'), findsOneWidget);
    expect(reminder.at, isNull);
  });

  testWidgets('is in Hindi too', (tester) async {
    await open(tester, language: AppLanguage.hindi);
    await settings(tester);
    expect(find.text('शाम की याद'), findsOneWidget);
  });

  testWidgets('a tap opens the recorder, once, and records nothing by itself', (tester) async {
    await open(tester);
    reminder.tapped();
    await tester.pumpAndSettle();
    // Sarvam is off here, so it is the typing page.
    expect(find.text('Type what you spent'), findsOneWidget);
    reminder.tapped();
    await tester.pumpAndSettle();
    expect(recorder.log, isEmpty);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Type what you spent'), findsNothing, reason: 'it was opened only once');
  });

  testWidgets('erasing everything turns it off', (tester) async {
    await open(tester);
    await reminder.turnOn((hour: 21, minute: 0));
    await controller.eraseAll();
    await tester.pumpAndSettle();
    expect(reminder.at, isNull);
  });
}
