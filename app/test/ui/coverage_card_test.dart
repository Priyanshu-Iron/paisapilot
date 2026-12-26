import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/recorder.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/ui/app.dart';

import '../ai_doubles.dart';
import '../connected.dart';
import '../shared.dart';
import 'recap_screen_test.dart' show FakePlayer, FakeRecorder;

DateTime ist(String at) => DateTime.parse('2026-12-${at.replaceFirst(' ', 'T')}:00+05:30');

Entry entry(String id, String at, int rupees, {EntrySource source = EntrySource.alert}) => Entry(
  id: id,
  source: source,
  at: ist(at),
  merchant: 'Shop $id',
  amountPaise: rupees * 100,
  kind: EntryKind.expense,
  status: EntryStatus.settled,
  paymentPlatform: PaymentPlatform.phonePe,
);

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  late LedgerController controller;
  late FakeInternet internet;
  late DateTime now;
  var ids = 0;

  Future<void> start(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.english,
    bool recap = false,
  }) async {
    tester.view
      ..physicalSize = const Size(392, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    now = ist('26 08:00');
    internet = FakeInternet();
    controller = LedgerController(
      store: MemoryLedgerStore(
        LedgerData(
          aiEnabled: true,
          language: language,
          entries: [
            entry('a', '26 09:00', 20),
            entry('b', '26 10:00', 30),
            entry('c', '26 11:00', 140, source: EntrySource.screenshot),
          ],
        ),
      ),
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'n${++ids}',
      assistant: internet.gateway(FakeCodeStore(accessCode)),
    );
    await controller.load();
    await tester.pumpWidget(
      PaisaPilotApp(
        controller: controller,
        recap: recap ? RecapTools(recorder: FakeRecorder(), player: FakePlayer()) : null,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> check(WidgetTester tester, String at, String balance) async {
    now = ist(at);
    await tap(tester, 'Check bank balance');
    await tester.enterText(find.byType(TextField), balance);
    await tap(tester, 'Save balance');
  }

  testWidgets('Today shows how many payments came from where', (tester) async {
    await start(tester);
    expect(find.text('Recorded today'), findsOneWidget);
    expect(find.text('2 payments · ₹50'), findsOneWidget);
    expect(find.text('1 payment · ₹140'), findsOneWidget);
    expect(find.text('Payment alerts'), findsOneWidget);
    expect(find.text('Screenshots'), findsOneWidget);
    expect(find.text('Voice'), findsNothing);
  });

  testWidgets('two balances show what isn’t explained, and adding it closes the gap', (
    tester,
  ) async {
    await start(tester);
    await check(tester, '26 08:00', '1,000');
    expect(find.textContaining('Check again later'), findsOneWidget);
    await check(tester, '26 21:00', '750');
    expect(find.text('₹60 isn’t explained since 26 Dec, 08:00'), findsOneWidget);
    expect(find.textContaining('Cash and card payments aren’t part of this'), findsOneWidget);
    expect(controller.data.entries, hasLength(3), reason: 'nothing is added for the gap');
    now = ist('26 21:05');
    await controller.addExpense(amountPaise: 6000, merchant: 'Auto', at: ist('26 18:00'));
    await tester.pumpAndSettle();
    expect(find.text('Everything since 26 Dec, 08:00 is explained'), findsOneWidget);
  });

  testWidgets('more money than recorded is said in words', (tester) async {
    await start(tester);
    await check(tester, '26 08:00', '1000');
    await check(tester, '26 21:00', '900');
    expect(find.text('₹90 more came in than was recorded since 26 Dec, 08:00'), findsOneWidget);
  });

  testWidgets('a third balance replaces the first, and they can be forgotten', (tester) async {
    await start(tester);
    await check(tester, '26 08:00', '1000');
    await check(tester, '26 12:00', '810');
    await check(tester, '26 21:00', '0');
    expect(controller.data.balances.map((b) => b.paise), [81000, 0]);
    await tap(tester, 'Check bank balance');
    await tap(tester, 'Forget balances');
    expect(controller.data.balances, isEmpty);
    await tap(tester, 'Undo');
    expect(controller.data.balances, hasLength(2));
  });

  testWidgets('something that isn’t an amount isn’t saved', (tester) async {
    await start(tester);
    await tap(tester, 'Check bank balance');
    await tester.enterText(find.byType(TextField), 'about 900');
    await tap(tester, 'Save balance');
    expect(find.text('Enter an amount such as 12,450'), findsOneWidget);
    expect(controller.data.balances, isEmpty);
  });

  testWidgets('it can be said instead, and is saved only after a look', (tester) async {
    await start(tester, recap: true);
    internet.instead = (request) async => http.Response(
      jsonEncode({
        'text': 'Balance 12450 rupees',
        'transcript': 'balance barah hazaar chaar sau pachaas',
        'degraded': null,
        'output': '{"expenses":[],"unclear":[]}',
        'language_code': 'hi-IN',
        'seconds': 3,
      }),
      200,
    );
    await tap(tester, 'Check bank balance');
    await tap(tester, 'Say it');
    await tester.tap(find.text('Start recording'));
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(find.text('Read the list back to me'), findsNothing);
    await tap(tester, 'Send once');
    expect(find.widgetWithText(TextField, '12450'), findsOneWidget);
    expect(controller.data.balances, isEmpty);
    await tap(tester, 'Save balance');
    expect(controller.data.balances.single.paise, 1245000);
  });

  testWidgets('it is in Hindi too', (tester) async {
    await start(tester, language: AppLanguage.hindi);
    expect(find.text('आज दर्ज हुआ'), findsOneWidget);
    expect(find.text('बैंक बैलेंस मिलाएँ'), findsOneWidget);
  });
}
