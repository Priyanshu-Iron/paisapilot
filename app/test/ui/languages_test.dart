import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/demo/demo.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/goal.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/ui/app.dart';
import 'package:paisapilot/ui/reading_editor.dart';
import 'package:paisapilot/ui/strings.dart';
import 'package:paisapilot/ui/widgets.dart';

import '../everyday_texts.dart';
import '../shared.dart';

/// The letters of each language's own script.
const _script = {
  AppLanguage.hindi: '\u0900-\u097f',
  AppLanguage.bengali: '\u0980-\u09ff',
  AppLanguage.marathi: '\u0900-\u097f',
  AppLanguage.telugu: '\u0c00-\u0c7f',
  AppLanguage.tamil: '\u0b80-\u0bff',
  AppLanguage.gujarati: '\u0a80-\u0aff',
  AppLanguage.kannada: '\u0c80-\u0cff',
  AppLanguage.malayalam: '\u0d00-\u0d7f',
  AppLanguage.punjabi: '\u0a00-\u0a7f',
  AppLanguage.odia: '\u0b00-\u0b7f',
};

/// Hindi has every text. In the others, a warning about consent, keys or erasing stays English.
final _others = AppLanguage.values.where((l) => l != AppLanguage.english && l != AppLanguage.hindi);

final _name = RegExp(r'^  (?:[\w<>]+ get (\w+)|[\w<>]+ (\w+)\(.*\));$', multiLine: true);

/// What `strings.dart` asks every language for.
Set<String> _asked() {
  final file = File('lib/ui/strings.dart').readAsStringSync();
  final base = file.substring(0, file.indexOf('class _English'));
  return {
    for (final m in _name.allMatches(base))
      if (!m[0]!.contains('=>') && m[1] != 'Strings' && m[2] != 'Strings') (m[1] ?? m[2])!,
  };
}

/// What stays in English until someone who reads the language has checked it.
Map<String, String> _safety() => {
  for (final m in RegExp(
    r'^  [\w<>]+ (?:get )?(\w+)(?:\([^)]*\))? =>\s*Strings\.english\.(\w+)',
    multiLine: true,
    dotAll: true,
  ).allMatches(File('lib/ui/languages/safety_in_english.dart').readAsStringSync()))
    m[1]!: m[2]!,
};

/// The demo's made-up week, with a payment that isn't clear and one of each kind of question.
LedgerController _controller(AppLanguage language) {
  final week = Demo.fromJson(canonicalWeek);
  var ids = 0;
  return LedgerController(
    store: MemoryLedgerStore(
      LedgerData(
        entries: [
          ...week.entries,
          Entry(
            id: 'unclear',
            source: EntrySource.statement,
            at: DateTime.parse('2026-11-19T12:00:00+05:30'),
            merchant: 'Fern Repairs',
            amountPaise: 41000,
            kind: EntryKind.expense,
            status: EntryStatus.settled,
            paymentPlatform: PaymentPlatform.bankTransfer,
          ),
        ],
        language: language,
        setup: SetupStage.done,
        goal: SavingsGoal(
          name: 'Fern Fund',
          targetPaise: 1200000,
          aside: [SetAside(at: week.now, paise: 50000)],
        ),
      ),
    ),
    hints: hints,
    strategies: strategies,
    clock: () => week.now,
    newId: () => 'new-${++ids}',
  );
}

/// Letters that belong to a shop, an app or a name the app keeps.
final _kept = RegExp(
  [
    for (final e in Demo.fromJson(canonicalWeek).entries) RegExp.escape(e.merchant),
    for (final p in PaymentPlatform.values) RegExp.escape(p.label),
    'Fern Repairs',
    'Fern Fund',
    'PaisaPilot',
    'UPI',
    'Sarvam',
    'PDF',
    'CSV',
    'Excel',
    'Send once', //
  ].join('|'),
);

/// Opens every everyday screen, reads each from top to bottom, and fails if something doesn't
/// fit or is still in English.
Future<void> _walk(WidgetTester tester, AppLanguage language, Size size) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final s = Strings.of(language);
  final letters = _script[language];
  final controller = _controller(language);
  await controller.load();
  await tester.pumpWidget(PaisaPilotApp(controller: controller));
  await tester.pumpAndSettle();
  final english = <String>{};
  final cut = <String>{};

  void read() {
    expect(tester.takeException(), isNull, reason: language.name);
    for (final text in tester.widgetList<RichText>(find.byType(RichText).hitTestable())) {
      final words = text.text.toPlainText();
      if (RegExp('[A-Za-z]{3}').hasMatch(words.replaceAll(_kept, ''))) english.add(words);
      final drawn = tester.renderObject<RenderParagraph>(find.byWidget(text));
      if (drawn.didExceedMaxLines) cut.add(words);
    }
    // What a screen reader says, such as the name of an icon or a bar.
    for (final node in tester.semantics.simulatedAccessibilityTraversal()) {
      for (final words in [node.label, node.tooltip, node.hint, node.value]) {
        if (RegExp('[A-Za-z]{3}').hasMatch(words.replaceAll(_kept, ''))) {
          english.add('said: $words');
        }
      }
    }
  }

  /// The page itself, not a text field in it.
  final pages = find.byWidgetPredicate((w) => w is ListView || w is SingleChildScrollView);

  Future<void> scroll({Finder? to}) async {
    read();
    for (final step in [-160.0, 160.0]) {
      for (var i = 0; i < 60; i++) {
        if (to != null && to.hitTestable().evaluate().isNotEmpty) return;
        if (pages.evaluate().isEmpty) return;
        final page = tester.state<ScrollableState>(
          find.descendant(of: pages.last, matching: find.byType(Scrollable)).first,
        );
        final before = page.position.pixels;
        page.position.jumpTo(
          (before - step).clamp(page.position.minScrollExtent, page.position.maxScrollExtent),
        );
        await tester.pumpAndSettle();
        read();
        if (page.position.pixels == before) break;
      }
      if (to == null) return;
    }
  }

  Future<void> tap(Finder target) async {
    await scroll(to: target);
    await tester.tap(target.hitTestable().last);
    await tester.pumpAndSettle();
    read();
  }

  Future<void> back() async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  // Today, and adding an expense from there.
  await scroll();
  await tap(find.text(s.addExpense));
  await scroll();
  await tap(find.text(s.saveExpense));
  expect(find.text(s.amountError), findsOneWidget);
  expect(find.text(s.whereError), findsOneWidget);
  await back();

  // How the total was worked out, for a month with something left out of it.
  await tap(find.text(s.month));
  await tap(find.text(s.howTotal));
  await scroll(to: find.text(s.notInTotal));
  expect(find.text(s.notInTotal), findsOneWidget);
  await scroll();
  await back();

  // The goal, and what was put aside for it.
  await tap(find.text('Fern Fund'));
  await scroll();
  await tap(find.text(s.addAside));
  expect(find.text(s.goalAmountError), findsOneWidget);
  await back();

  // Transactions, then one entry that has no category, and changing it.
  await tap(find.byIcon(Icons.receipt_long_outlined));
  await scroll();
  await back();
  await tap(find.byIcon(Icons.receipt_long_outlined));
  await tap(find.text('Fern Repairs'));
  expect(find.text(s.whatFor, skipOffstage: false), findsOneWidget);
  await scroll();
  await back();
  await tap(find.text('Fern Repairs'));
  await tap(find.text(s.edit));
  await scroll();
  // The calendar is Flutter's own, in the same language.
  await tap(find.byIcon(Icons.event_outlined));
  await scroll();
  await back();
  await back();
  await back();

  // The two records of one payment.
  await tap(find.text('Neem Café'));
  await scroll();
  await back();

  await tap(find.byIcon(Icons.insights_outlined));
  await scroll();
  // What goes to Sarvam is explained in English, as the language choice says.
  english.removeWhere(
    (text) => text.contains('Where should you start?') || text.contains('Sarvam '),
  );

  expect(english, isEmpty, reason: '${language.name} still has English');

  // At an ordinary text size nothing is cut short, and a tab's name isn't broken in two.
  if (tester.platformDispatcher.textScaleFactor > 1) return;
  expect(cut, isEmpty, reason: '${language.name} is cut short');
  final names = find.descendant(of: find.byType(NavigationBar), matching: find.byType(RichText));
  for (final name in tester.renderObjectList<RenderParagraph>(names)) {
    final text = name.text.toPlainText();
    if (RegExp('[$letters]').hasMatch(text)) {
      expect(name.size.height, lessThan(24), reason: '$text is on two lines');
    }
  }
}

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;

  test('ten Indian languages and English, each in its own script', () {
    expect(AppLanguage.values, hasLength(11));
    expect({for (final l in AppLanguage.values) l.code}, hasLength(11));
    expect({for (final l in AppLanguage.values) l.label}, hasLength(11));
    for (final MapEntry(key: language, value: letters) in _script.entries) {
      expect(language.label, matches(RegExp('^[$letters\u200d]+\$')));
      expect(Strings.of(language).language, language);
    }
  });

  test('every text is either translated everywhere or kept in English on purpose', () {
    final everyday = {for (final (name, _, _) in everydayTexts) name};
    final safety = _safety();
    expect(everyday.intersection(safety.keys.toSet()), isEmpty);
    expect(everyday.union(safety.keys.toSet()), _asked().difference({'language', 'dates'}));
    for (final MapEntry(:key, :value) in safety.entries) {
      expect(value, key, reason: 'a warning must be the one that was meant');
    }
    expect(
      safety.keys,
      containsAll([
        'bankConsentBody', 'broadAccess', 'keyCaution', 'keyEraseDetail', 'eraseDetail', //
        'eraseAndroid', 'aiPromise', 'openDetail', 'alertsDecision',
      ]),
    );
  });

  for (final MapEntry(key: language, value: letters) in _script.entries) {
    group(language.name, () {
      final s = Strings.of(language);

      test('has every everyday text in its own script, with its values', () {
        final own = RegExp('[$letters]');
        // Anything else in a text would be a slip from another script.
        final strange = RegExp('[^$letters\u0964\u0965\u200c\u200d\\sA-Za-z0-9.,:;!?%₹()“”‘’·/–-]');
        for (final (name, read, values) in everydayTexts) {
          final text = read(s);
          expect(text.trim(), text, reason: name);
          expect(text, isNot(contains(strange)), reason: name);
          for (final value in values) {
            expect(text, contains(value), reason: name);
          }
          if (name == 'step' || name == 'optionalLabel') continue;
          expect(text, isNot(read(Strings.english)), reason: name);
          expect(text, contains(own), reason: name);
        }
      });

      test('names things that stand side by side differently', () {
        expect(s.categories.toSet(), hasLength(Category.values.length));
        for (final group in [
          [s.all, s.review, s.expenses, s.refunds],
          [s.today, s.transactions, s.insights, s.save],
          [s.week, s.month],
          [s.earlierPeriod, s.laterPeriod],
          [s.gotMoney, s.sentMoney, s.bought],
          [s.shakyRight, s.shakyFix, s.shakyRemove],
          [s.recorded, s.refundType, s.samePayment, s.duplicate, s.pending, s.failed, s.review],
          [for (final way in PaymentPlatform.values) s.platform(way)],
        ]) {
          expect(group.toSet(), hasLength(group.length), reason: '$group');
        }
      });

      test('says dates its own way and keeps the digits', () {
        expect(s.dates.months.toSet(), hasLength(12));
        expect(s.dates.short.toSet(), hasLength(12));
        expect(s.dates.weekdays.toSet(), hasLength(7));
        final day = IstDay.tryDate(2026, 12, 5)!;
        expect(s.shortDate(day), '5 ${s.dates.short.last}');
        expect(s.dayLabel(day), contains(s.dates.weekdays[5]));
        expect(
          s.periodLabel(Period.month(DateTime.parse('2026-12-05T10:00:00+05:30'))),
          '${s.dates.months.last} 2026',
        );
      });

      testWidgets('its screens fit a small phone at 200% text', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _walk(tester, language, const Size(320, 640));
      });

      testWidgets('its screens fit an ordinary phone', (tester) async {
        await _walk(tester, language, const Size(360, 780));
      });
    });
  }

  test('an entry says how it was paid', () {
    expect(Strings.english.paidVia('Paytm'), 'Paid via Paytm');
    expect(Strings.hindi.paidVia('Paytm'), 'भुगतान का तरीका: Paytm');
  });

  for (final language in _others) {
    test('${language.name} says what is still in English', () {
      final s = Strings.of(language);
      expect(s.bankConsentBody, Strings.english.bankConsentBody);
      expect(s.keyCaution, Strings.english.keyCaution);
      expect(s.eraseDetail, Strings.english.eraseDetail);
      expect(s.safety.language, AppLanguage.english, reason: 'read out with an English voice');
      expect(s.languageCoverage, contains('Sarvam'));
    });
  }

  testWidgets('a statement date before April 2016 opens and stays selected', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    final original = IstDay.tryDate(2015, 12, 1)!;
    final picked = pickDay(
      tester.element(find.byType(Scaffold)),
      original,
      now: DateTime.utc(2026, 12, 27),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();
    expect(await picked, original);
  });

  testWidgets('a typed date is day first, or typing isn’t offered', (tester) async {
    for (final language in AppLanguage.values) {
      final controller = _controller(language);
      await controller.load();
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(language),
          builder: (_, page) => FlutterWords(controller, child: page!),
          home: const Scaffold(),
        ),
      );
      final picked = pickDay(
        tester.element(find.byType(Scaffold)),
        IstDay.tryDate(2026, 11, 20)!,
        now: DateTime.parse('2026-12-27T10:00:00+05:30'),
      );
      await tester.pumpAndSettle();
      final typing = find.byIcon(Icons.edit_outlined);
      if (typing.evaluate().isEmpty) continue;
      await tester.tap(typing);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), '05/12/2026');
      await tester.tap(find.byType(TextButton).last);
      await tester.pumpAndSettle();
      expect((await picked).toString(), '2026-12-05', reason: language.name);
    }
  });

  testWidgets('any language can be picked, by name, and is kept', (tester) async {
    final controller = _controller(AppLanguage.english);
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(PaisaPilotApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    final handle = tester.ensureSemantics();
    for (final language in [...AppLanguage.values.skip(1), AppLanguage.english]) {
      final choice = find.widgetWithText(TextButton, language.label);
      expect(tester.getSize(choice).height, greaterThanOrEqualTo(48));
      await tester.ensureVisible(choice);
      await tester.pumpAndSettle();
      await tester.tap(choice);
      await tester.pumpAndSettle();
      expect(controller.data.language, language);
      expect(find.text(Strings.of(language).languageCoverage), findsOneWidget);
      expect(LedgerData.fromJson(controller.data.toJson()).language, language);
      final said = tester.getSemantics(choice).getSemanticsData();
      expect(said.label, language.label);
      expect(said.flagsCollection.isSelected.toBoolOrNull(), isTrue);
    }
    handle.dispose();
  });
}
