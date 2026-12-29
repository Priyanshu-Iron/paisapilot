import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/discovery/upi_discovery.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/ui/app.dart';
import 'package:paisapilot/ui/strings.dart';

import '../fake_android.dart' show kotak811, phonePe;
import '../fake_upi_apps.dart';
import '../shared.dart';

/// Changing a transaction from its own page.
void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  const s = Strings.english;
  final now = DateTime.parse('2026-12-26T21:00:00+05:30');
  late LedgerController controller;

  Entry paid(
    String id, {
    EntrySource source = EntrySource.screenshot,
    String merchant = 'Mira Fern',
    int paise = 14000,
    bool needsCheck = false,
    String? from,
    String? app,
    String? reference,
    PaymentPlatform via = PaymentPlatform.unknown,
  }) => Entry(
    id: id,
    source: source,
    alertSource: from,
    paymentPlatform: via,
    paymentApp: app,
    reference: reference,
    at: DateTime.parse('2026-12-25T12:00:00+05:30'),
    timeKnown: false,
    merchant: merchant,
    amountPaise: paise,
    kind: EntryKind.expense,
    status: EntryStatus.settled,
    batch: 's1',
    needsCheck: needsCheck,
  );

  Future<void> open(
    WidgetTester tester,
    List<Entry> entries, {
    String tap = 'Mira Fern',
    AppLanguage language = AppLanguage.english,
    Object? installed,
    Size size = const Size(392, 1500),
    double text = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    FakeUpiApps(installed);
    final discovery = UpiDiscovery(supported: installed != null);
    addTearDown(discovery.dispose);
    controller = LedgerController(
      store: MemoryLedgerStore(LedgerData(entries: entries, language: language)),
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'new',
    );
    await controller.load();
    await tester.pumpWidget(
      PaisaPilotApp(key: UniqueKey(), controller: controller, discovery: discovery),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.of(language).transactions).last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(tap).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(tap).first);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).hitTestable().last);
    await tester.pumpAndSettle();
  }

  testWidgets('a name and Paid via can be changed, and what was recorded stays visible', (
    tester,
  ) async {
    await open(tester, [paid('a')]);
    expect(find.textContaining('Paid via'), findsNothing);
    await tapText(tester, s.edit);
    await tester.enterText(find.widgetWithText(TextFormField, 'Mira Fern'), 'Chai Stall');
    await tapText(tester, 'Unknown');
    await tapText(tester, 'Paytm');
    await tapText(tester, 'Save changes');
    expect(find.text('Chai Stall'), findsOneWidget);
    expect(find.text('Paid via Paytm'), findsOneWidget);
    expect(find.text('${s.recordedAs} Mira Fern'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
    await tapText(tester, 'Undo');
    expect(find.text('Mira Fern'), findsOneWidget);
    expect(find.textContaining(s.recordedAs), findsNothing);
  });

  testWidgets('a screenshot payment can also get another amount', (tester) async {
    await open(tester, [paid('a')]);
    await tapText(tester, s.edit);
    await tester.enterText(find.widgetWithText(TextFormField, '140'), '95.50');
    await tapText(tester, 'Save changes');
    expect(controller.ledger['a']!.contributionPaise, 9550);
    expect(find.text('₹95.50'), findsOneWidget);
  });

  testWidgets('an alert keeps the amount its app gave', (tester) async {
    await open(tester, [paid('a', source: EntrySource.alert)]);
    await tapText(tester, s.edit);
    expect(find.text('Amount in rupees'), findsNothing);
    expect(
      find.text('The amount and day come from the payment alert, so they stay.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextFormField).first, '');
    await tapText(tester, 'Save changes');
    expect(find.text('Enter a name'), findsOneWidget);
    expect(controller.data.entries.single.merchant, 'Mira Fern');
  });

  testWidgets('offers what is installed, and keeps apps that are gone behind their own choice', (
    tester,
  ) async {
    await open(
      tester,
      [
        paid('a'),
        paid('old', merchant: 'Neem Books', via: PaymentPlatform.otherUpi, app: 'Fern Pay'),
      ],
      installed: const [phonePeApp, kotak],
    );
    await tapText(tester, s.edit);
    await tapText(tester, 'Unknown');
    for (final name in ['PhonePe', 'Kotak Bank', 'Other UPI', 'Card', 'Cash', 'Bank transfer']) {
      expect(find.text(name).hitTestable(), findsOneWidget, reason: name);
    }
    for (final name in ['Google Pay', 'Paytm', 'BHIM', 'Fern Pay']) {
      expect(find.text(name).hitTestable(), findsNothing, reason: name);
    }
    await tapText(tester, s.anotherApp);
    for (final name in ['Google Pay', 'Paytm', 'BHIM', 'Fern Pay']) {
      expect(find.text(name).hitTestable(), findsOneWidget, reason: name);
    }
    expect(find.text('Kotak Bank').hitTestable(), findsNothing);
    await tapText(tester, 'Fern Pay');
    await tapText(tester, 'Save changes');
    expect(find.text('Paid via Fern Pay'), findsOneWidget);
  });

  testWidgets('leaving the list of other apps changes nothing', (tester) async {
    await open(tester, [paid('a', via: PaymentPlatform.googlePay)], installed: const [phonePeApp]);
    await tapText(tester, s.edit);
    await tapText(tester, 'Google Pay');
    await tapText(tester, s.anotherApp);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text(s.anotherApp), findsNothing);
    expect(find.text('Google Pay').hitTestable(), findsOneWidget);
    // What was recorded stays in the list after something else is picked.
    await tapText(tester, 'Google Pay');
    await tapText(tester, 'PhonePe');
    await tapText(tester, 'PhonePe');
    await tapText(tester, 'Google Pay');
    await tapText(tester, 'Save changes');
    expect(controller.data.entries.single.paidVia, 'Google Pay');
  });

  testWidgets('every app can still be chosen when Android can’t say what is installed', (
    tester,
  ) async {
    await open(tester, [paid('a')], installed: 'not a list');
    await tapText(tester, s.edit);
    await tapText(tester, 'Unknown');
    await tapText(tester, s.anotherApp);
    await tapText(tester, 'Paytm');
    await tapText(tester, 'Save changes');
    expect(controller.data.entries.single.paidVia, 'Paytm');
  });

  testWidgets('says which bank reported a payment, without calling it the app that paid', (
    tester,
  ) async {
    await open(
      tester,
      [paid('a', source: EntrySource.alert, from: kotak811)],
      installed: const [phonePeApp],
    );
    expect(find.text('Reported by Kotak811'), findsOneWidget);
    expect(find.textContaining('Paid via'), findsNothing);
    await tapText(tester, s.edit);
    expect(find.text('Reported by Kotak811').hitTestable(), findsOneWidget);
    expect(find.text('Unknown').hitTestable(), findsOneWidget);
  });

  testWidgets('one payment told by its app and its bank names both', (tester) async {
    await open(tester, [
      paid(
        'a',
        source: EntrySource.alert,
        from: phonePe,
        via: PaymentPlatform.phonePe,
        reference: '512345678901',
      ),
      paid('b', source: EntrySource.alert, from: kotak811, reference: '512345678901'),
    ]);
    expect(controller.ledger.all.map((e) => e.contributionPaise).reduce((a, b) => a + b), 14000);
    expect(find.text('PhonePe'), findsOneWidget);
    expect(find.text('Reported by Kotak811'), findsOneWidget);
  });

  testWidgets('an older bank alert that kept no bank says nothing new', (tester) async {
    await open(tester, [paid('a', source: EntrySource.alert)]);
    expect(find.textContaining('Reported by'), findsNothing);
  });

  testWidgets('one tick gives Paid via to everything added with it', (tester) async {
    await open(tester, [paid('a', paise: 100), paid('b', merchant: 'Neem Books'), paid('c')]);
    await tapText(tester, s.edit);
    expect(find.textContaining('other payments added with this'), findsNothing);
    await tapText(tester, 'Unknown');
    await tapText(tester, 'BHIM');
    await tapText(tester, 'Also use it for the 2 other payments added with this one');
    await tapText(tester, 'Save changes');
    expect(controller.data.entries.map((e) => e.paidVia), ['BHIM', 'BHIM', 'BHIM']);
  });

  testWidgets('an unclear reading keeps its own question', (tester) async {
    await open(tester, [paid('a', needsCheck: true)]);
    expect(find.text(s.shakyFix), findsOneWidget);
    expect(find.text(s.edit), findsNothing);
  });

  testWidgets('has Hindi, and fits a small phone with large text', (tester) async {
    await open(tester, [paid('a')], language: AppLanguage.hindi);
    expect(find.text(Strings.hindi.edit), findsOneWidget);
    await open(tester, [paid('a')], size: const Size(320, 640), text: 2, tap: 'Mira Fern');
    await tapText(tester, s.edit);
    expect(tester.takeException(), isNull);
    expect(controller.ledger['a']!.state, EntryState.counted);
  });

  group('where a payment that was read was spent', () {
    final where = s.optionalLabel(s.whereSpent);
    Entry alert(String id, {String merchant = 'Fern Traders', int paise = 14000}) =>
        paid(id, source: EntrySource.alert, merchant: merchant, paise: paise);
    Finder field() => find.widgetWithText(TextField, where);
    bool picked(WidgetTester tester, String category) =>
        tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, category)).selected;

    testWidgets('can be typed in, picks a category it knows, and is found later', (tester) async {
      await open(tester, [alert('a')], tap: 'Fern Traders');
      expect(picked(tester, 'Food'), isFalse);
      await tester.enterText(field(), 'Chaap Maha');
      await tester.pumpAndSettle();
      expect(picked(tester, 'Food'), isTrue);
      expect(find.text(s.always('Chaap Maha')), findsOneWidget);
      await tapText(tester, s.saveCategory);
      expect(controller.ledger['a']!.category, Category.food);
      expect(find.text('Chaap Maha'), findsOneWidget);
      for (final name in ['chaap', 'fern']) {
        await tester.enterText(find.byType(TextField).first, name);
        await tester.pumpAndSettle();
        expect(find.text('Chaap Maha'), findsOneWidget, reason: name);
      }
    });

    testWidgets('can be left empty, and isn’t asked about what was typed by hand', (tester) async {
      await open(tester, [
        alert('a'),
        paid('b', source: EntrySource.manual, merchant: 'Neem Stop'),
      ], tap: 'Fern Traders');
      await tapText(tester, 'Food');
      await tapText(tester, s.saveCategory);
      expect(controller.ledger['a']!.entry.merchant, 'Fern Traders');
      expect(controller.ledger['a']!.category, Category.food);
      await tapText(tester, 'Neem Stop');
      expect(find.text(s.saveCategory), findsOneWidget);
      expect(field(), findsNothing);
    });

    testWidgets('can be saved without a category, which is then still asked for', (tester) async {
      await open(tester, [alert('a', merchant: unknownPayee)], tap: s.partyUnknown);
      FilledButton save() => tester.widget(find.widgetWithText(FilledButton, s.saveCategory));
      expect(save().onPressed, isNull);
      await tester.enterText(field(), '  ');
      await tester.pumpAndSettle();
      expect(save().onPressed, isNull);
      await tester.enterText(field(), 'Neem Stop');
      await tapText(tester, s.saveCategory);
      expect(controller.ledger['a']!.entry.merchant, 'Neem Stop');
      expect(controller.ledger['a']!.review, ReviewReason.uncategorised);
      await tapText(tester, 'Undo');
      expect(controller.ledger['a']!.entry.merchant, unknownPayee);
    });

    testWidgets('is offered again for the next payment to the same payee', (tester) async {
      await open(tester, [alert('a'), alert('b', paise: 9000)], tap: '₹140');
      await tester.enterText(field(), 'Chaap Maha');
      await tapText(tester, s.saveCategory);
      await tapText(tester, '₹90');
      expect(find.widgetWithText(ActionChip, 'Chaap Maha'), findsOneWidget);
      await tapText(tester, 'Chaap Maha');
      expect(tester.widget<TextField>(field()).controller!.text, 'Chaap Maha');
      expect(find.byType(ActionChip), findsNothing);
      expect(picked(tester, 'Food'), isTrue);
      await tapText(tester, s.saveCategory);
      expect(controller.ledger['b']!.entry.merchant, 'Chaap Maha');
    });

    testWidgets('has nothing to remember once the only name is taken out again', (tester) async {
      await open(tester, [alert('a', merchant: unknownPayee)], tap: s.partyUnknown);
      expect(find.text(s.alwaysNote), findsNothing);
      await tester.enterText(field(), 'Chaap Maha');
      await tester.pumpAndSettle();
      await tapText(tester, s.always('Chaap Maha'));
      await tapText(tester, 'Travel');
      await tester.enterText(field(), '');
      await tester.pumpAndSettle();
      expect(find.text(s.alwaysNote), findsNothing);
      await tapText(tester, s.saveCategory);
      expect(controller.data.rules, isEmpty);
    });

    testWidgets('is a field of its own for a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester, [alert('a')], tap: 'Fern Traders');
      final node = tester.getSemantics(field());
      expect(node.label, where);
      expect(node.rect.height, lessThan(100));
      handle.dispose();
    });

    testWidgets('never replaces a category the person picked', (tester) async {
      await open(tester, [alert('a')], tap: 'Fern Traders');
      await tapText(tester, 'Travel');
      await tester.enterText(field(), 'Chaap Maha');
      await tester.pumpAndSettle();
      expect((picked(tester, 'Travel'), picked(tester, 'Food')), (true, false));
    });

    for (final language in AppLanguage.values) {
      testWidgets('fits a small phone with large text in ${language.name}', (tester) async {
        final t = Strings.of(language);
        await open(
          tester,
          [alert('a'), alert('b', paise: 9000)],
          tap: 'Fern Traders',
          language: language,
          size: const Size(320, 640),
          text: 2,
        );
        final box = find.widgetWithText(TextField, t.optionalLabel(t.whereSpent));
        await tester.scrollUntilVisible(box, 100, scrollable: find.byType(Scrollable).last);
        await tester.enterText(box, 'Sharma Juice Corner And Chaap Maha House');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });
}
