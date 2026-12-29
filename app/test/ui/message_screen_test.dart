import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/shared_intake.dart';
import 'package:paisapilot/capture/waiting_files.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/ui/app.dart';
import 'package:paisapilot/ui/strings.dart';

import '../ai_doubles.dart';
import '../connected.dart';
import '../shared.dart';

/// Messages the person shares or pastes. All of them are made up.
void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  const s = Strings.english;
  const recharge = 'Recharge of Rs. 299 is successful for your Jio number 0000000000.';
  const bank = 'Rs 80 debited from a/c XX1234 to NEEM CAFE on 25-12-26. Ref no 512345678901';
  final now = DateTime.parse('2026-12-26T21:00:00+05:30');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late LedgerController controller;
  late FakeInternet internet;
  String? shared;
  String? copied;
  var ids = 0;

  Entry alert(int paise, {String? reference, String merchant = 'Jio Prepaid'}) => Entry(
    id: 'known',
    source: EntrySource.alert,
    paymentPlatform: PaymentPlatform.phonePe,
    at: DateTime.parse('2026-12-26T18:00:00+05:30'),
    merchant: merchant,
    amountPaise: paise,
    kind: EntryKind.expense,
    direction: PaymentDirection.outgoing,
    status: EntryStatus.settled,
    reference: reference,
  );

  Future<void> start(WidgetTester tester, {List<Entry> entries = const [], bool ai = false}) async {
    tester.view
      ..physicalSize = const Size(392, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    internet = FakeInternet();
    copied = null;
    messenger.setMockMethodCallHandler(SharedIntake.channel, (call) async {
      if (call.method != 'takeMessage') return <Object?>[];
      final text = shared;
      shared = null;
      return text;
    });
    messenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => call.method == 'Clipboard.getData' ? {'text': copied} : null,
    );
    addTearDown(() {
      messenger.setMockMethodCallHandler(SharedIntake.channel, null);
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });
    final waiting = WaitingFiles(null, clock: () => now, newId: () => 'w${++ids}');
    final intake = SharedIntake(waiting, clock: () => now);
    addTearDown(intake.dispose);
    controller = LedgerController(
      store: MemoryLedgerStore(LedgerData(entries: entries, aiEnabled: ai)),
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'n${++ids}',
      assistant: ai ? internet.gateway(FakeCodeStore(accessCode)) : null,
      waiting: waiting,
    );
    await controller.load();
    await intake.start();
    await tester.pumpWidget(
      PaisaPilotApp(key: UniqueKey(), controller: controller, intake: intake),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).hitTestable().last);
    await tester.pumpAndSettle();
  }

  Future<void> paste(WidgetTester tester, String text) async {
    copied = text;
    await tapText(tester, s.addMessage);
    await tapText(tester, 'Paste');
    await tapText(tester, 'Read it here');
  }

  bool ticked(WidgetTester tester) => tester.widget<Checkbox>(find.byType(Checkbox)).value!;

  testWidgets('a shared recharge message is shown, and added only when the person says so', (
    tester,
  ) async {
    shared = recharge;
    await start(tester);
    expect(find.text('Jio Recharge'), findsOneWidget);
    expect(find.textContaining('doesn’t prove that you paid'), findsOneWidget);
    expect(ticked(tester), isFalse);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    expect(controller.data.entries, isEmpty);

    // Ticking it asks who paid, how much and when. Nothing else can turn Add on.
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(find.text('Did you pay this?'), findsOneWidget);
    expect(find.textContaining('2026'), findsOneWidget);
    final use = find.widgetWithText(FilledButton, 'Use this');
    expect(tester.widget<FilledButton>(use).onPressed, isNull);
    await tapText(tester, 'I paid this amount myself, on this day');
    await tapText(tester, 'Use this');
    expect(ticked(tester), isTrue);
    await tapText(tester, 'Add 1');
    final entry = controller.data.entries.single;
    expect((entry.source, entry.amountPaise), (EntrySource.message, 29900));
    expect(controller.ledger[entry.id]!.contributionPaise, 29900);
    expect('${entry.toJson()}', isNot(contains('0000000000')));
    await tapText(tester, s.transactions);
    await tapText(tester, 'Jio Recharge');
    expect(find.textContaining(s.fromMessage), findsOneWidget);
  });

  testWidgets('a plan’s price is only a suggestion, which can be put right', (tester) async {
    shared =
        'Recharge Successful!\nJio Number : 0000000000\nPlan Name : 29.00\n'
        'Transaction ID : BR000TEST0001\nBenefits : ${'Data 2 GB. ' * 80}'
        'https://www.example.com/${'x' * 400}';
    await start(tester);
    expect(find.text('₹29'), findsOneWidget);
    expect(find.textContaining('0000000000'), findsNothing);
    expect(find.textContaining('BR000'), findsNothing);
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(find.textContaining('This is what the message says'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Amount in rupees'), '25');
    await tapText(tester, 'I paid this amount myself, on this day');
    await tapText(tester, 'Use this');
    await tapText(tester, 'Add 1');
    final entry = controller.data.entries.single;
    expect((entry.amountPaise, entry.merchant), (2500, 'Jio Recharge'));
    for (final secret in ['0000000000', 'BR000', 'example', 'Benefits']) {
      expect('${entry.toJson()}', isNot(contains(secret)));
    }
  });

  testWidgets('closing the question leaves the payment out', (tester) async {
    shared = recharge;
    await start(tester);
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tapText(tester, 'I paid this amount myself, on this day');
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(ticked(tester), isFalse);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
  });

  testWidgets('another app can’t swap the message being looked over', (tester) async {
    shared = bank;
    await start(tester);
    expect(find.text('Neem Cafe'), findsOneWidget);
    shared = 'Rs 9,000 debited from a/c XX1234 to BANYAN BASKET on 25-12-26.';
    await messenger.handlePlatformMessage(
      SharedIntake.channel.name,
      const StandardMethodCodec().encodeMethodCall(const MethodCall('arrived')),
      (_) {},
    );
    await tester.pumpAndSettle();
    expect(find.text('Neem Cafe'), findsOneWidget);
    expect(find.text('Banyan Basket'), findsNothing);
    expect(find.text('1 more message is waiting. It opens after this one.'), findsOneWidget);
    await tapText(tester, 'Add 1');
    expect(controller.data.entries.single.merchant, 'Neem Cafe');
    expect(find.text('Banyan Basket'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tapText(tester, 'Leave');
    expect(find.text(s.addMessage), findsOneWidget);
    expect(controller.data.entries, hasLength(1));
  });

  testWidgets('leaving adds nothing', (tester) async {
    shared = recharge;
    await start(tester);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tapText(tester, 'Leave');
    expect(controller.data.entries, isEmpty);
    expect(find.text(s.addMessage), findsOneWidget);
  });

  testWidgets('a pasted bank message is read here, and the box is emptied', (tester) async {
    await start(tester);
    await paste(tester, bank);
    expect(find.text('Neem Cafe'), findsOneWidget);
    expect(find.textContaining('debited'), findsNothing);
    expect(find.textContaining('prove'), findsNothing);
    expect(ticked(tester), isTrue);
    await tapText(tester, 'Add 1');
    final entry = controller.data.entries.single;
    expect((entry.merchant, entry.reference), ('Neem Cafe', '512345678901'));
    // The same message again is already there.
    await paste(tester, bank);
    expect(find.textContaining('Already added, from a message'), findsOneWidget);
    await tapText(tester, 'Done');
    expect(controller.data.entries, hasLength(1));
  });

  testWidgets('the clipboard is read only when Paste is tapped', (tester) async {
    await start(tester);
    copied = bank;
    await tapText(tester, s.addMessage);
    expect(find.textContaining('debited'), findsNothing);
    final box = tester.widget<TextField>(find.byType(TextField));
    expect(
      (box.enableSuggestions, box.autocorrect, box.enableIMEPersonalizedLearning),
      (false, false, false),
    );
  });

  testWidgets('the box keeps its place when the keyboard opens over a phone', (tester) async {
    await start(tester);
    tester.view.physicalSize = const Size(392, 850);
    await tapText(tester, s.addMessage);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    tester.testTextInput.enterText(bank);
    await tester.pumpAndSettle();
    await tapText(tester, 'Read it here');
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(find.text('Neem Cafe'), findsOneWidget);
  });

  testWidgets('one that an alert already told of isn’t counted twice', (tester) async {
    shared = bank;
    await start(
      tester,
      entries: [alert(8000, reference: '512345678901', merchant: 'Neem Cafe')],
    );
    expect(find.textContaining('Already added, from a payment alert'), findsOneWidget);
    await tapText(tester, 'Done');
    expect(controller.data.entries, hasLength(1));

    shared = recharge;
    await start(tester, entries: [alert(29900)]);
    expect(find.textContaining('May be the same as Jio Prepaid'), findsOneWidget);
    expect(ticked(tester), isFalse);
  });

  testWidgets('a message without a payment says so, and another can be tried', (tester) async {
    shared = '482913 is your OTP to pay ₹73 to MIRA FERN';
    await start(tester);
    expect(find.text('No payment found'), findsOneWidget);
    expect(find.textContaining('482913'), findsNothing);
    await tapText(tester, 'Try another message');
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('nothing is sent, and Sarvam isn’t offered, even when it is on', (tester) async {
    shared = recharge;
    await start(tester, entries: [alert(29900)], ai: true);
    expect(find.textContaining('Read on this device'), findsOneWidget);
    expect(find.textContaining('Ask Sarvam'), findsNothing);
    expect(internet.sent, isEmpty);
  });
}
