import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/insights.dart';
import 'package:paisapilot/domain/ledger.dart';

import '../shared.dart';

final now = DateTime.parse('2026-12-16T21:00:00+05:30');
var _ids = 0;

Entry paid(
  String day,
  String merchant,
  int rupees, {
  PaymentPlatform via = PaymentPlatform.phonePe,
  String? app,
  EntryKind kind = EntryKind.expense,
  String? reference,
}) => Entry(
  id: 'e${++_ids}',
  source: EntrySource.statement,
  at: DateTime.parse('2026-${day}T12:00:00+05:30'),
  timeKnown: false,
  merchant: merchant,
  amountPaise: rupees * 100,
  kind: kind,
  status: EntryStatus.settled,
  paymentPlatform: via,
  paymentApp: app,
  reference: reference,
);

const rules = {
  'neem cafe': Category.food,
  'gulmohar books': Category.education,
  'fern metro': Category.travel,
  'reed mart': Category.shopping,
};

Insights look(List<Entry> entries, {Span span = Span.month, int back = 0}) => Insights.of(
  Ledger.resolve(entries, rules: rules, hints: hints),
  span,
  now: now,
  back: back,
);

void main() {
  test('the period before a week or a month is the one next to it', () {
    expect(
      Period.month(DateTime.parse('2026-01-15T12:00:00+05:30')).previous.label,
      'December 2025',
    );
    expect(Period.week(now).previous.label, '7–13 Dec 2026');
    expect(Period.month(now).previous.previous.label, 'October 2026');
  });

  test('spending is split by app and by category, largest first', () {
    final seen = look([
      paid('12-02', 'Neem Cafe', 200),
      paid('12-03', 'Neem Cafe', 100, via: PaymentPlatform.googlePay),
      paid('12-04', 'Gulmohar Books', 500, via: PaymentPlatform.otherUpi, app: 'Fern Pay'),
      paid('12-05', 'Fern Metro', 50),
      paid('11-30', 'Neem Cafe', 900),
    ]);
    expect(seen.totalPaise, 85000);
    expect(seen.byApp.map((s) => (s.name, s.paise, s.items.length)), [
      ('Fern Pay', 50000, 1),
      ('PhonePe', 25000, 2),
      ('Google Pay', 10000, 1),
    ]);
    expect(seen.byCategory.map((s) => (s.category, s.paise)), [
      (Category.education, 50000),
      (Category.food, 30000),
      (Category.travel, 5000),
    ]);
    expect(seen.places.map((s) => (s.name, s.items.length)), [
      ('Gulmohar Books', 1),
      ('Neem Cafe', 2),
      ('Fern Metro', 1),
    ]);
  });

  test('money back comes off the app that paid', () {
    final seen = look([
      paid('12-02', 'Reed Mart', 700, reference: '900000000001'),
      paid(
        '12-04',
        'Reed Mart',
        700,
        kind: EntryKind.refund,
        via: PaymentPlatform.unknown,
        reference: '900000000001',
      ),
      paid('12-05', 'Neem Cafe', 100, via: PaymentPlatform.cash),
    ]);
    expect(seen.totalPaise, 10000);
    expect(seen.byApp.map((s) => s.name), ['Cash']);
  });

  test('six periods end at this one, or go back in steps of six', () {
    final entries = [paid('12-02', 'Neem Cafe', 100), paid('10-02', 'Neem Cafe', 300)];
    final seen = look(entries);
    expect(seen.trend.map((t) => t.period.label.split(' ').first), [
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ]);
    expect(seen.trend.map((t) => t.paise), [0, 0, 0, 30000, 0, 10000]);
    expect((seen.hasEarlier, seen.soFar), (true, true));
    final october = look(entries, back: 2);
    expect((october.period.label, october.totalPaise), ('October 2026', 30000));
    expect((october.hasEarlier, october.soFar), (false, false));
    expect(look(entries, back: 7).trend.last.period.label, 'June 2026');
    expect(look(entries, span: Span.week).trend, hasLength(6));
  });

  group('compared with the period before', () {
    test('only the same number of days counts while it is running', () {
      final seen = look([
        paid('11-01', 'Neem Cafe', 100),
        paid('11-16', 'Neem Cafe', 100),
        paid('11-17', 'Neem Cafe', 5000),
        paid('12-01', 'Neem Cafe', 300),
      ]);
      expect(seen.beforePaise, 20000);
      expect(seen.byCategory.single.trend, Trend.up);
      expect(seen.riser, (category: Category.food, morePaise: 10000));
    });

    test('a finished period is compared with a whole one', () {
      final entries = [
        paid('10-01', 'Neem Cafe', 100),
        paid('10-31', 'Neem Cafe', 100),
        paid('11-30', 'Neem Cafe', 100),
      ];
      final seen = look(entries, back: 1);
      expect(seen.beforePaise, 20000);
      expect(seen.byCategory.single.trend, Trend.down);
      expect(seen.riser, isNull);
    });

    test('nothing is said if recording began in the middle of it', () {
      final seen = look([paid('11-20', 'Neem Cafe', 100), paid('12-01', 'Neem Cafe', 300)]);
      expect(seen.beforePaise, isNull);
      expect(seen.byCategory.single.trend, Trend.fresh);
      expect(seen.riser, isNull);
    });

    test('a small change is about the same', () {
      final seen = look([paid('11-01', 'Neem Cafe', 1000), paid('12-01', 'Neem Cafe', 1090)]);
      expect(seen.byCategory.single.trend, Trend.same);
      expect(seen.riser, isNull);
    });
  });

  group('the question for Sarvam', () {
    test('has only rounded shares and directions', () {
      final seen = look([
        paid('12-02', 'Neem Cafe', 412),
        paid('12-03', 'Gulmohar Books', 333),
        paid('12-04', 'Fern Metro', 247),
        // Rounds to nothing.
        paid('12-05', 'Reed Mart', 8),
        paid('12-06', 'Someone New', 0 + 1),
      ]);
      final question = strategies.insight(seen.shares)!;
      expect(jsonDecode(question.body), {
        'spending': [
          {'category': 'food', 'share': 40, 'trend': 'new'},
          {'category': 'education', 'share': 35, 'trend': 'new'},
          {'category': 'travel', 'share': 25, 'trend': 'new'},
        ],
      });
      for (final private in ['412', 'Neem', 'PhonePe', '2026']) {
        expect(question.body, isNot(contains(private)));
      }
    });

    test('isn’t asked if there is nothing to suggest', () {
      expect(strategies.insight(look([]).shares), isNull);
      expect(strategies.insight(look([paid('12-03', 'Gulmohar Books', 300)]).shares), isNull);
    });

    final contract = readShared('golden/insight_contract.json');
    List<({Category category, int share, Trend trend})> sharesIn(Object? body) => [
      for (final share in maps((body! as Map<String, dynamic>)['spending']))
        (
          category: Category.values.byName(share['category'] as String),
          share: share['share'] as int,
          trend: Trend.values.firstWhere((t) => t.code == share['trend']),
        ),
    ];

    test('is exactly what the gateway accepts', () {
      for (final example in maps(contract['valid_requests'])) {
        expect(
          jsonDecode(strategies.insight(sharesIn(example['body']))!.body),
          example['body'],
          reason: example['name'] as String,
        );
      }
    });

    final question = strategies.insight(sharesIn(contract['question']))!;
    test('gets one category, a reason and two steps', () {
      final answer = strategies.readInsight(
        question,
        maps(contract['valid_results']).first['body'],
      )!;
      expect(answer.focus, Category.food);
      expect(answer.reason, 'It takes more than it did before.');
      expect(answer.steps.map((s) => s.title), [
        'Have something ready',
        'Set a cap before you start',
      ]);
      expect(answer.steps.first.tradeoff, 'It takes a little time beforehand.');
    });

    test('an answer outside the contract is refused', () {
      for (final example in maps(contract['invalid_results'])) {
        if (example['body'] is! Map) continue;
        expect(
          strategies.readInsight(question, example['body']),
          isNull,
          reason: example['name'] as String,
        );
      }
      expect(strategies.readInsight(question, 'food'), isNull);
    });

    test('a reason that the numbers don’t bear out isn’t repeated', () {
      String? reason(String focus, String reason) => strategies.readInsight(question, {
        'focus': focus,
        'reason': reason,
        'steps': ['set_cap', 'fixed_days'],
      })!.reason;
      expect(reason('shopping', 'rising'), isNull);
      expect(reason('shopping', 'biggest'), isNull);
      expect(reason('shopping', 'easiest'), isNotNull);
      expect(reason('food', 'biggest'), isNotNull);
    });
  });

  group('small payments that repeat', () {
    test('three of ₹100 or less at one place in a month', () {
      final small = look([
        paid('12-01', 'Neem Cafe', 80),
        paid('12-08', 'NEEM CAFE', 100),
        paid('12-10', 'Neem Cafe', 90),
        paid('12-11', 'Neem Cafe', 101),
        paid('11-30', 'Neem Cafe', 50),
      ]).smallRepeat!;
      expect((small.items.length, small.paise), (3, 27000), reason: '₹101 and November are out');
    });

    test('two are not enough, and neither is a week', () {
      final two = [paid('12-14', 'Neem Cafe', 80), paid('12-15', 'Neem Cafe', 90)];
      expect(look(two).smallRepeat, isNull);
      final three = [...two, paid('12-16', 'Neem Cafe', 70)];
      expect(look(three).smallRepeat, isNotNull);
      expect(look(three, span: Span.week).smallRepeat, isNull);
    });

    test('money that came back is taken off, and a full refund is no payment', () {
      final bought = [
        paid('12-01', 'Neem Cafe', 80, reference: '720000000011'),
        paid('12-02', 'Neem Cafe', 90, reference: '720000000012'),
        paid('12-03', 'Neem Cafe', 70, reference: '720000000013'),
      ];
      Entry back(int rupees) =>
          paid('12-04', 'Neem Cafe', rupees, kind: EntryKind.refund, reference: '720000000013');
      expect(look([...bought, back(20)]).smallRepeat!.paise, 22000);
      expect(look([...bought, back(70)]).smallRepeat, isNull);
    });

    test('the place with the most spent this way is the one named', () {
      final small = look([
        for (final day in ['12-01', '12-02', '12-03']) paid(day, 'Neem Cafe', 20),
        for (final day in ['12-01', '12-02', '12-03']) paid(day, 'Reed Mart', 60),
      ]).smallRepeat!;
      expect(small.name, 'Reed Mart');
    });
  });
}
