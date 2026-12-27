import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/demo/demo.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/ui/app.dart';
import 'package:paisapilot/ui/strings.dart';
import 'package:paisapilot/ui/total_screen.dart';
import 'package:paisapilot/ui/widgets.dart';

import '../connected.dart';
import '../sample_week.dart';
import '../shared.dart';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  late List<http.Request> requests;
  late http.Response Function() reply;
  late LedgerController controller;
  late Demo week;
  var played = 0;

  Future<void> start(
    WidgetTester tester, {
    bool demo = true,
    Size size = const Size(392, 904),
    List<Entry> entries = const [],
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    requests = [];
    reply = () => http.Response(
      '{"category":"education","reason":"likely_purpose","needs_review":false}',
      200,
    );
    final assistant = connection(
      MockClient((r) async {
        requests.add(r);
        return reply();
      }),
    );
    week = Demo.fromJson(canonicalWeek);
    played = 0;
    controller = demo
        ? week.controller(assistant: assistant)
        : LedgerController(
            store: MemoryLedgerStore(LedgerData(entries: entries)),
            hints: hints,
            strategies: strategies,
            clock: () => week.now,
            newId: () => 'typed',
            assistant: assistant,
          );
    await controller.load();
    await tester.pumpWidget(PaisaPilotApp(controller: controller));
    await tester.pumpAndSettle();
  }

  /// Taps like a person would: scrolls the list first if the target is not on screen.
  Future<void> tap(WidgetTester tester, Finder target) async {
    for (final step in [250.0, -250.0]) {
      for (var i = 0; i < 20 && target.hitTestable().evaluate().isEmpty; i++) {
        final lists = find.byType(ListView);
        if (lists.evaluate().isEmpty) break;
        // Near the top edge, clear of any message at the bottom.
        await tester.dragFrom(
          tester.getRect(lists.last).topCenter + const Offset(0, 40),
          Offset(0, -step),
        );
        await tester.pumpAndSettle();
      }
    }
    await tester.tap(target.hitTestable().last);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) => tap(tester, find.text(text));

  Future<void> playAlert(WidgetTester tester) async {
    await week.play(controller, played++);
    await tester.pumpAndSettle();
  }

  Future<void> openPrintShop(WidgetTester tester) async {
    await playAlert(tester);
    await tapText(tester, 'Transactions');
    await tapText(tester, 'Sri Print Point');
  }

  testWidgets('Today shows the canonical week', (tester) async {
    await start(tester);
    expect(find.text('₹1,788'), findsOneWidget);
    expect(find.text('16–22 Nov 2026 · After ₹20 refund'), findsOneWidget);
    expect(find.text('₹900'), findsOneWidget);
    expect(find.text('Check 1 entry'), findsOneWidget);
    expect(find.text('₹200 potential savings'), findsOneWidget);
  });

  testWidgets('amounts, totals and the period switch line up on the right', (tester) async {
    await start(tester);
    double right(Finder f) => tester.getRect(f.first).right;
    final card = right(find.byType(Panel));
    expect(right(find.widgetWithText(TextButton, 'Month')), closeTo(card - 16, 1));
    expect(
      right(find.descendant(of: find.byType(EntryRow), matching: find.text('₹250'))),
      closeTo(card - 14, 1),
    );
    await tapText(tester, 'Transactions');
    expect(right(find.text('₹850 spent')), closeTo(392 - 22, 1));
  });

  testWidgets('unknown purchase: capture, confirm, recompute, undo', (tester) async {
    await start(tester);
    await playAlert(tester);
    expect(find.text('₹1,908'), findsOneWidget);
    expect(find.text('Check 2 entries'), findsOneWidget);
    expect(find.text('Uncategorised'), findsWidgets);

    await tapText(tester, 'Transactions');
    await tapText(tester, 'Sri Print Point');
    expect(find.text('What was this for?'), findsOneWidget);
    await tapText(tester, 'Education');
    await tapText(tester, 'Save category');
    await tapText(tester, 'Today');
    expect(find.text('₹1,908'), findsOneWidget);
    expect(find.text('Education'), findsOneWidget);
    expect(find.text('Uncategorised'), findsNothing);
    expect(find.text('Check 1 entry'), findsOneWidget);

    await tapText(tester, 'Undo');
    expect(find.text('Uncategorised'), findsWidgets);
    expect(find.text('Check 2 entries'), findsOneWidget);
    expect(requests, isEmpty);
  });

  testWidgets('duplicate review previews both totals before deciding', (tester) async {
    await start(tester);
    await tapText(tester, 'Check 1 entry');
    await tapText(tester, 'Neem Café');
    expect(find.text('One expense or two?'), findsOneWidget);
    expect(find.text('Week total ₹1,788'), findsOneWidget);
    expect(find.text('Week total ₹2,038'), findsOneWidget);
    await tapText(tester, 'Keep both expenses');
    expect(find.text('Nothing to check'), findsOneWidget);
    await tapText(tester, 'Undo');
    expect(find.text('Neem Café'), findsOneWidget);
  });

  testWidgets('the total opens as a sum, with what it leaves out and why', (tester) async {
    const s = Strings.english;
    await start(tester, size: const Size(392, 1400));
    await tapText(tester, s.howTotal);
    expect(find.text('16–22 Nov 2026'), findsOneWidget);
    for (final amount in ['₹1,808', '− ₹20', '₹1,788']) {
      expect(find.text(amount), findsOneWidget);
    }
    // Today is still there, behind this page, with rows of its own.
    final rows = find.descendant(
      of: find.byType(TotalScreen),
      matching: find.byType(EntryRow, skipOffstage: false),
      skipOffstage: false,
    );
    expect(rows, findsNWidgets(4));
    for (final why in [s.failed, s.pending]) {
      expect(find.text(why, skipOffstage: false), findsOneWidget);
    }
    // A decision made from here changes the sum.
    await tap(tester, find.textContaining(s.maybeDuplicate));
    await tapText(tester, 'Keep both expenses');
    expect(find.text('₹2,058'), findsOneWidget);
    expect(find.text('₹2,038'), findsOneWidget);
    expect(rows, findsNWidgets(3), reason: 'it is counted now');
    expect(requests, isEmpty);
  });

  testWidgets('there is no total to explain before anything is recorded', (tester) async {
    await start(tester, demo: false);
    expect(find.text(Strings.english.howTotal), findsNothing);
  });

  testWidgets('unclear payment asks what it was', (tester) async {
    await start(tester);
    await playAlert(tester);
    await playAlert(tester);
    expect(find.text('₹1,908'), findsOneWidget, reason: 'the unclear payment is not counted');
    await tapText(tester, 'Check 3 entries');
    await tapText(tester, 'Asha');
    await tapText(tester, 'It was a purchase');
    expect(controller.ledger.all.last.entry.merchant, isNotNull);
    expect(find.text('What was this for?'), findsOneWidget);
  });

  testWidgets('a disputed purchase uses the amount selected in Review', (tester) async {
    final at = DateTime.utc(2026, 11, 22, 4);
    Entry record(EntrySource source, int amount) => Entry(
      id: source.name,
      source: source,
      at: at,
      merchant: 'Fern Cafe',
      reference: '512345678901',
      amountPaise: amount,
      kind: EntryKind.expense,
      status: EntryStatus.settled,
    );
    await start(
      tester,
      demo: false,
      entries: [record(EntrySource.alert, 12000), record(EntrySource.statement, 120000)],
    );
    await tapText(tester, 'Transactions');
    await tapText(tester, 'Fern Cafe');
    expect(find.text('Payment alerts · ₹120'), findsOneWidget);
    expect(find.text(Strings.english.bought), findsNothing);
    await tapText(tester, 'Statements · ₹1,200');
    await tapText(tester, Strings.english.bought);
    expect(controller.ledger['alert']!.contributionPaise, 120000);
    expect(controller.ledger['statement']!.contributionPaise, 0);
  });

  for (final language in AppLanguage.values) {
    testWidgets('resolve conflicting directions and change type in ${language.name}', (
      tester,
    ) async {
      await start(tester, size: const Size(360, 740));
      await controller.chooseLanguage(language);
      final s = Strings.of(language);
      final entry = (await controller.captureAlert(
        source: 'sample.payments',
        texts: ['₹73 sent and received. UTR 720000000003'],
        receivedAt: controller.clock(),
      ))!;
      await tester.pumpAndSettle();
      await tapText(tester, s.transactions);
      await tapText(tester, s.partyUnknown);
      expect(find.text(s.conflictHelp), findsOneWidget);
      expect(find.text('${s.paymentRef} 720000000003'), findsOneWidget);
      expect(find.text(s.bought), findsOneWidget);
      await tapText(tester, s.gotMoney);
      expect(controller.ledger[entry.id]!.entry.userKind, EntryKind.income);
      await tapText(tester, s.partyUnknown);
      expect(find.text(s.receivedMoney), findsOneWidget);
      await tapText(tester, s.changeType);
      await tapText(tester, s.sentMoney);
      expect(controller.ledger[entry.id]!.contributionPaise, 0);
      await tapText(tester, s.partyUnknown);
      expect(find.text(s.transferMoney), findsOneWidget);
      await tapText(tester, s.changeType);
      await tapText(tester, s.bought);
      expect(controller.ledger[entry.id]!.contributionPaise, 7300);
      expect(requests, isEmpty);
    });
  }

  group('Ask Sarvam', () {
    Future<void> turnOn(WidgetTester tester) async {
      await tap(tester, find.byTooltip('Settings'));
      await tap(tester, find.byType(Switch));
      await tap(tester, find.byTooltip('Back'));
    }

    Future<void> previewWord(WidgetTester tester, String word) async {
      await tapText(tester, 'Ask Sarvam');
      expect(find.text('Send once'), findsNothing);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Preview message (0)'))
            .onPressed,
        isNull,
      );
      expect(
        tester.widgetList<FilterChip>(find.byType(FilterChip)).where((chip) => chip.selected),
        isEmpty,
      );
      expect(find.text('clinic'), findsNothing);
      await tester.ensureVisible(find.text(word));
      await tester.pumpAndSettle();
      await tapText(tester, word);
      await tapText(tester, 'Preview message (1)');
    }

    testWidgets('the catalog and preview scroll at double text size on a small phone', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester, size: const Size(320, 640));
      await controller.setAiEnabled(true);
      await openPrintShop(tester);
      await previewWord(tester, 'xerox');
      await tester.ensureVisible(find.text('Don’t send'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Don’t send');
      expect(requests, isEmpty);
    });

    testWidgets('is not offered while the assistant is off', (tester) async {
      await start(tester);
      await openPrintShop(tester);
      expect(find.text('Ask Sarvam'), findsNothing);
    });

    testWidgets('shows the exact words and sends nothing when declined', (tester) async {
      await start(tester);
      await turnOn(tester);
      await openPrintShop(tester);
      await previewWord(tester, 'print');
      expect(find.text('{"hints":["print"]}'), findsOneWidget);
      await tapText(tester, 'Don’t send');
      expect(requests, isEmpty);
    });

    testWidgets('manual Paid via and a merchant made of catalog words stay local', (tester) async {
      await start(tester, demo: false);
      await turnOn(tester);
      await tapText(tester, 'Add expense');
      await tester.enterText(find.byType(TextFormField).first, '125.50');
      await tester.enterText(find.byType(TextFormField).last, 'Mobile Repair Shop');
      await tapText(tester, 'Unknown');
      await tapText(tester, 'PhonePe');
      await tapText(tester, 'Save expense');
      final entry = controller.data.entries.single;
      expect(entry.source, EntrySource.manual);
      expect(entry.paymentPlatform, PaymentPlatform.phonePe);
      expect(controller.ledger.needsReview.single.entry.id, entry.id);
      await tapText(tester, 'Transactions');
      await tapText(tester, 'Mobile Repair Shop');
      expect(find.text('Paid via PhonePe'), findsOneWidget);
      expect(find.textContaining('Added by you'), findsOneWidget);
      await tapText(tester, 'Ask Sarvam');
      await tapText(tester, 'Cancel');
      expect(requests, isEmpty);
      await previewWord(tester, 'books');
      expect(find.text('{"hints":["books"]}'), findsOneWidget);
      expect(requests, isEmpty);
      await tapText(tester, 'Send once');
      expect(requests.single.body, '{"hints":["books"]}');
      expect(controller.ledger.needsReview.single.entry.userCategory, isNull);
    });

    testWidgets('turning off and on while previewing blocks Send once', (tester) async {
      await start(tester);
      await turnOn(tester);
      await openPrintShop(tester);
      await previewWord(tester, 'books');
      await controller.setAiEnabled(false);
      await controller.setAiEnabled(true);
      await tester.pumpAndSettle();
      await tapText(tester, 'Send once');
      expect(requests, isEmpty);
      expect(find.text('Ask Sarvam'), findsOneWidget);
    });

    testWidgets('suggests a category that still needs saving', (tester) async {
      await start(tester);
      await turnOn(tester);
      await openPrintShop(tester);
      await previewWord(tester, 'print');
      await tapText(tester, 'Send once');
      expect(requests.single.body, '{"hints":["print"]}');
      expect(find.text('Sarvam suggests Education'), findsOneWidget);
      expect(
        controller.ledger.needsReview.map((r) => r.entry.merchant),
        contains('Sri Print Point'),
      );
      await tapText(tester, 'Save category');
      expect(
        controller.ledger.all.firstWhere((r) => r.entry.merchant == 'Sri Print Point').category,
        Category.education,
      );
    });

    testWidgets('suggests a likely category that Sarvam wants checked', (tester) async {
      await start(tester);
      await turnOn(tester);
      await openPrintShop(tester);
      reply = () =>
          http.Response('{"category":"travel","reason":"likely_purpose","needs_review":true}', 200);
      await previewWord(tester, 'print');
      await tapText(tester, 'Send once');
      expect(find.text('Sarvam suggests Travel'), findsOneWidget);
      expect(find.text('Sarvam isn’t sure'), findsNothing);
      await tapText(tester, 'Save category');
      expect(
        controller.ledger.all.firstWhere((r) => r.entry.merchant == 'Sri Print Point').category,
        Category.travel,
      );
    });

    testWidgets('names an unsure guess without picking it', (tester) async {
      await start(tester);
      await turnOn(tester);
      await openPrintShop(tester);
      reply = () =>
          http.Response('{"category":"shopping","reason":"ambiguous","needs_review":true}', 200);
      await previewWord(tester, 'print');
      await tapText(tester, 'Send once');
      expect(find.text('Sarvam isn’t sure'), findsOneWidget);
      expect(find.textContaining('It may be Shopping.'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save category')).onPressed,
        isNull,
      );
    });

    testWidgets('an unsure retry clears a previous suggestion and waits for a manual choice', (
      tester,
    ) async {
      await start(tester);
      await turnOn(tester);
      await openPrintShop(tester);
      await previewWord(tester, 'print');
      await tapText(tester, 'Send once');
      expect(find.text('Sarvam suggests Education'), findsOneWidget);
      reply = () =>
          http.Response('{"category":"other","reason":"ambiguous","needs_review":true}', 200);
      await previewWord(tester, 'repair');
      await tapText(tester, 'Send once');
      expect(find.text('Sarvam isn’t sure'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save category')).onPressed,
        isNull,
      );
      await tapText(tester, 'Food');
      await tapText(tester, 'Save category');
      expect(
        controller.ledger.all.firstWhere((r) => r.entry.merchant == 'Sri Print Point').category,
        Category.food,
      );
      expect(requests, hasLength(2));
    });

    testWidgets('falls back to the person when it fails or is unsure', (tester) async {
      await start(tester);
      await turnOn(tester);
      await openPrintShop(tester);
      reply = () => http.Response(jsonEncode({'error': 'timeout'}), 504);
      await previewWord(tester, 'print');
      await tapText(tester, 'Send once');
      expect(find.textContaining('No answer came back'), findsOneWidget);
      reply = () =>
          http.Response('{"category":"shopping","reason":"ambiguous","needs_review":true}', 200);
      await previewWord(tester, 'print');
      await tapText(tester, 'Send once');
      expect(find.text('Sarvam isn’t sure'), findsOneWidget);
      expect(find.text('Food'), findsOneWidget);
    });
  });

  group('the box under the categories', () {
    Entry paid(String id, String merchant, {bool timeKnown = true, int paise = 14000}) => Entry(
      id: id,
      source: EntrySource.screenshot,
      at: DateTime.parse('2026-11-20T12:00:00+05:30'),
      merchant: merchant,
      amountPaise: paise,
      kind: EntryKind.expense,
      status: EntryStatus.settled,
      timeKnown: timeKnown,
    );

    testWidgets('says which payments it changes, and does that', (tester) async {
      await start(
        tester,
        demo: false,
        entries: [paid('a', 'Mira Fern'), paid('b', 'Mira Fern', paise: 9000)],
      );
      await tapText(tester, 'Transactions');
      await tap(tester, find.text('Mira Fern').first);
      expect(find.text('Always use this category for Mira Fern'), findsOneWidget);
      expect(
        find.text(
          'Also fills in their other payments, past and new, unless you picked a category yourself. '
          'Remembered only on this phone.',
        ),
        findsOneWidget,
      );
      await tapText(tester, 'Food');
      await tapText(tester, 'Always use this category for Mira Fern');
      await tapText(tester, 'Save category');
      expect(controller.ledger.all.map((r) => r.category), [Category.food, Category.food]);
    });

    testWidgets('is left out when nobody is named', (tester) async {
      await start(tester, demo: false, entries: [paid('a', unknownPayee)]);
      await tapText(tester, 'Transactions');
      await tap(tester, find.text(Strings.english.partyUnknown).first);
      expect(find.text('What was this for?'), findsOneWidget);
      expect(find.byType(CheckboxListTile), findsNothing);
    });

    testWidgets('a list shows no time when only the day is known', (tester) async {
      await start(tester, demo: false, entries: [paid('a', 'Mira Fern', timeKnown: false)]);
      await tapText(tester, 'Transactions');
      expect(find.text('Mira Fern'), findsOneWidget);
      expect(find.textContaining('12:00'), findsNothing);
      await start(tester, demo: false, entries: [paid('a', 'Mira Fern')]);
      await tapText(tester, 'Transactions');
      expect(find.textContaining('12:00'), findsOneWidget);
    });
  });

  testWidgets('Save recalculates as assumptions change and keeps the plan', (tester) async {
    await start(tester);
    await tapText(tester, 'Save');
    expect(find.text('₹200'), findsWidgets);
    expect(find.text('Potential savings in December 2026'), findsOneWidget);
    expect(find.textContaining('4 separate days'), findsOneWidget);
    await tap(tester, find.byTooltip('Fewer planned visits'));
    await tap(tester, find.byTooltip('Fewer planned visits'));
    expect(find.text('₹100'), findsOneWidget);
    expect(find.text('What if, in December 2026'), findsOneWidget);
    expect(find.textContaining('Nothing has been saved yet'), findsOneWidget);
    expect(controller.data.plan, isNull);
    await tapText(tester, 'Set this plan');
    expect(controller.data.plan!.projectedPaise, 10000);
    expect(controller.data.plan!.visits, 2);
  });

  testWidgets('search and filters narrow the list', (tester) async {
    await start(tester);
    await tapText(tester, 'Transactions');
    expect(find.text('₹850 spent'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'banyan');
    await tester.pumpAndSettle();
    expect(find.text('Neem Café'), findsNothing);
    expect(find.text('Banyan Basket'), findsWidgets);
    expect(find.textContaining(' spent'), findsNothing, reason: 'a filtered total would mislead');
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No matching transactions'), findsOneWidget);
  });

  testWidgets('a new ledger starts empty and takes a typed expense', (tester) async {
    await start(tester, demo: false);
    expect(find.text('No expenses recorded yet'), findsOneWidget);
    await tapText(tester, 'Add expense');
    await tapText(tester, 'Save expense');
    expect(find.text('Enter an amount like 250 or 99.50'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), '120.50');
    await tester.enterText(find.byType(TextFormField).at(1), 'Tea Stall');
    await tapText(tester, 'Save expense');
    expect(find.text('₹120.50'), findsWidgets);
    expect(controller.data.entries.single.amountPaise, 12050);
    expect(controller.data.entries.single.paymentPlatform, PaymentPlatform.unknown);
    expect(requests, isEmpty);
  });

  for (final (name, size, scale) in [
    ('a small phone at double text size', const Size(320, 640), 2.0),
    ('a tablet', const Size(900, 1200), 1.0),
  ]) {
    testWidgets('every screen fits $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester, size: size);
      await playAlert(tester);
      for (final tab in ['Transactions', 'Save', 'Today']) {
        await tapText(tester, tab);
      }
      await tapText(tester, 'Check 2 entries');
      await tapText(tester, 'Neem Café');
      await tap(tester, find.byTooltip('Back'));
      await tapText(tester, 'Sri Print Point');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('screens meet tap target, label and contrast guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await start(tester);
    for (final tab in ['Today', 'Transactions', 'Save']) {
      await tapText(tester, tab);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    }
    handle.dispose();
  });
}
