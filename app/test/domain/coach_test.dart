import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/domain/coach.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/goal.dart';
import 'package:paisapilot/domain/insights.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/strategy.dart';

import '../shared.dart';
import 'insights_test.dart' show now, paid, rules;

final contract = readShared('golden/coach_contract.json');

MoneyPicture picture(
  List<Entry> entries, {
  Set<Category> leaveAlone = const {},
  SavingsGoal? goal,
  int back = 0,
  Map<String, Category> also = const {},
}) {
  final ledger = Ledger.resolve(entries, rules: {...rules, ...also}, hints: hints);
  return MoneyPicture.of(
    ledger,
    Insights.of(ledger, Span.month, now: now, back: back),
    now: now,
    canChange: strategies.canChange,
    leaveAlone: leaveAlone,
    goal: goal,
  );
}

SavingsGoal goalWith(int asideRupees) => SavingsGoal.tryParse({
  'name': 'Fern Fund',
  'target_paise': 1200000,
  'aside': [
    if (asideRupees > 0) {'at': '2026-12-01T10:00:00+05:30', 'paise': asideRupees * 100},
  ],
})!;

Map<String, dynamic> bodyOf(CoachRequest? request) =>
    jsonDecode(request!.body) as Map<String, dynamic>;

Entry marking(Entry e, {required bool oneOff}) =>
    Entry.fromJson({...e.toJson(), 'one_off': oneOff});

OpenCategory food(MoneyPicture p) => p.open.firstWhere((c) => c.category == Category.food);

/// Four visits to one café, one other food payment, and a big one-off elsewhere.
List<Entry> month() => [
  paid('11-02', 'Neem Cafe', 100),
  paid('12-02', 'Neem Cafe', 200),
  paid('12-04', 'Neem Cafe', 200),
  paid('12-08', 'Neem Cafe', 200),
  paid('12-10', 'Gulmohar Books', 300),
  paid('12-12', 'Reed Mart', 100),
];

void main() {
  group('what repeats', () {
    test('is spending at a place paid on three separate days', () {
      final p = picture(month());
      expect((food(p).paise, food(p).repeatingPaise), (60000, 60000));
      expect(food(p).repeatPlaces, ['Neem Cafe']);
      expect(p.open.last.repeatingPaise, 0, reason: 'one visit is no habit');
    });

    test('isn’t three payments on one day', () {
      final p = picture([for (var i = 0; i < 3; i++) paid('12-02', 'Neem Cafe', 100 + i)]);
      expect(food(p).repeatingPaise, 0);
    });

    test('leaves out a refunded visit, so two are left', () {
      final p = picture([
        paid('12-02', 'Neem Cafe', 200),
        paid('12-04', 'Neem Cafe', 210),
        paid('12-08', 'Neem Cafe', 220, reference: '900000000001'),
        paid('12-08', 'Neem Cafe', 220, kind: EntryKind.refund, reference: '900000000001'),
      ]);
      expect((food(p).paise, food(p).repeatingPaise), (41000, 0));
      expect(p.refunded.paise, 22000);
      expect(p.grossPaise - p.refunded.paise, p.seen.totalPaise);
    });

    test('never includes a one-off, whether found or marked', () {
      final odd = paid('12-09', 'Neem Cafe', 5000);
      final found = picture([...month(), odd]);
      expect((food(found).repeatingPaise, food(found).oneOffPaise), (60000, 500000));

      final kept = picture([...month(), marking(odd, oneOff: false)]);
      expect((food(kept).repeatingPaise, food(kept).oneOffPaise), (560000, 0));

      final marked = [for (final e in month()) e];
      marked[1] = marking(marked[1], oneOff: true);
      expect(food(picture(marked)).oneOffPaise, 20000);
    });
  });

  test('transfers, money in and what waits are in no share', () {
    final p = picture([
      ...month(),
      paid('12-13', 'Asha', 9000, kind: EntryKind.transfer),
      paid('12-14', 'Fern Works', 40000, kind: EntryKind.income),
      paid('12-15', 'Rowan', 400, kind: EntryKind.unknown),
    ]);
    expect(p.seen.totalPaise, 100000);
    expect((p.notSpending.paise, p.waiting.paise), (4900000, 40000));
    final facts = maps(bodyOf(strategies.coach(MoneyQuestion.start, p))['facts']);
    expect(facts, contains(equals({'fact': 'waiting', 'share': 40})));
    expect(facts.map((f) => f['fact']), isNot(contains('transfer')));
  });

  test('money back that waits for an answer counts as unsure', () {
    final p = picture([...month(), paid('12-08', 'Neem Cafe', 200, kind: EntryKind.income)]);
    expect(p.waiting.paise, 20000);
  });

  group('what goes out', () {
    test('is rounded, and names only what can be changed', () {
      final body = bodyOf(strategies.coach(MoneyQuestion.start, picture(month())));
      expect(body, {
        'question': 'start',
        'spending': [
          {'category': 'food', 'share': 60, 'trend': 'up', 'repeats': 'most', 'one_off': 'none'},
          {
            'category': 'shopping',
            'share': 10,
            'trend': 'new',
            'repeats': 'none',
            'one_off': 'none',
          },
        ],
        'facts': [
          {'fact': 'fixed', 'share': 30},
        ],
      });
    });

    test('a category that is left alone loses its name, and can’t be picked', () {
      final p = picture(month(), leaveAlone: {Category.food, Category.health});
      final body = bodyOf(strategies.coach(MoneyQuestion.start, p));
      expect(maps(body['spending']).map((s) => s['category']), ['shopping']);
      expect(body['facts'], [
        {'fact': 'fixed', 'share': 90},
      ]);
      expect(p.leftAlone, [Category.food], reason: 'nobody is asked to change health');
    });

    test('a goal is only a rounded share, and full only when it is', () {
      Object? shared(int rupees) => maps(
        bodyOf(
          strategies.coach(MoneyQuestion.start, picture(month(), goal: goalWith(rupees))),
        )['facts'],
      ).last;
      expect(shared(0), {'fact': 'goal', 'share': 0});
      expect(shared(3100), {'fact': 'goal', 'share': 25});
      expect(shared(11990), {'fact': 'goal', 'share': 95});
      expect(shared(12000), {'fact': 'goal', 'share': 100});
    });

    test('is nothing at all when no answer could be true', () {
      expect(strategies.coach(MoneyQuestion.total, picture(month())), isNull);
      expect(strategies.coach(MoneyQuestion.start, picture([])), isNull);
      expect(strategies.coach(MoneyQuestion.goal, picture(month())), isNull);
      expect(strategies.coach(MoneyQuestion.goal, picture(month(), goal: goalWith(12000))), isNull);
      expect(
        strategies.coach(MoneyQuestion.repeats, picture([paid('12-02', 'Neem Cafe', 200)])),
        isNull,
      );
      expect(
        strategies.coach(MoneyQuestion.start, picture([paid('12-03', 'Gulmohar Books', 300)])),
        isNull,
      );
    });

    test('never holds anything private, whatever is in the ledger', () {
      final random = Random(7);
      const shops = ['Neem Cafe', 'Reed Mart', 'Fern Metro', 'Gulmohar Books', 'Asha 9876501234'];
      // Listed codes and whole steps of 5. Anything else would show up here.
      final allowed = RegExp(
        r'^\{"question":"[a-z]+","spending":\[('
        r'\{"category":"(food|travel|groceries|shopping|entertainment)","share":\d{1,2}[05]?,'
        r'"trend":"(up|down|same|new)","repeats":"(none|some|most)",'
        r'"one_off":"(none|some|most)"\},?)+\],"facts":\[('
        r'\{"fact":"(fixed|unsorted|waiting|refunded|goal)","share":\d{1,3}\},?)*\]\}$',
      );
      var sent = 0;
      for (var i = 0; i < 400; i++) {
        final p = picture(
          [
            for (var n = random.nextInt(14); n >= 0; n--)
              paid(
                '${11 + random.nextInt(2)}-${'${1 + random.nextInt(16)}'.padLeft(2, '0')}',
                shops[random.nextInt(shops.length)],
                1 + random.nextInt(9000),
                app: 'Secret Pay',
                reference: random.nextBool() ? null : '51234567${1000 + random.nextInt(9000)}',
                kind: random.nextInt(3) > 0
                    ? EntryKind.expense
                    : EntryKind.values[random.nextInt(EntryKind.values.length)],
              ),
          ],
          goal: random.nextBool() ? goalWith(random.nextInt(12001)) : null,
          leaveAlone: random.nextBool() ? {Category.values[random.nextInt(9)]} : const {},
        );
        for (final question in MoneyQuestion.values) {
          final request = strategies.coach(question, p);
          if (request == null) continue;
          sent++;
          expect(request.body, matches(allowed));
          for (final m in RegExp(r'"share":(\d+)').allMatches(request.body)) {
            expect(int.parse(m[1]!) % 5, 0);
            expect(int.parse(m[1]!), lessThanOrEqualTo(100));
          }
          // The app's own answer passes the same check as Sarvam's.
          final local = strategies.localCoach(request, p);
          expect(p.open.map((c) => c.category), contains(local.focus));
          expect(local.steps, hasLength(2));
        }
      }
      expect(sent, greaterThan(400));
    });
  });

  group('the answer on this device', () {
    CoachAnswer local(MoneyQuestion question, List<Entry> entries, {SavingsGoal? goal}) {
      final p = picture(entries, goal: goal);
      return strategies.localCoach(strategies.coach(question, p)!, p);
    }

    test('starts with what repeats, even if something else is larger', () {
      final answer = local(MoneyQuestion.start, [...month(), paid('12-13', 'Reed Mart', 3000)]);
      expect((answer.focus, answer.finding), (Category.food, 'repeats'));
      expect(answer.steps.map((s) => s.title), [
        'Do it a little less often',
        'Pick fixed days for it',
      ]);
    });

    test('falls back to the largest', () {
      final answer = local(MoneyQuestion.start, [paid('12-13', 'Reed Mart', 3000)]);
      expect((answer.focus, answer.finding), (Category.shopping, 'largest'));
    });

    test('an estimate needs visits, and is only for a month that isn’t over', () {
      expect(food(picture(month())).idea!.projectedPaise, 12000);
      expect(food(picture([paid('12-02', 'Neem Cafe', 200)])).idea, isNull);
      expect(food(picture(month(), back: 1)).idea, isNull);
    });
  });

  group('an answer from Sarvam', () {
    /// Entries that make exactly the shared question.
    final p = picture(
      [
        paid('11-01', 'Neem Cafe', 100),
        paid('11-02', 'Reed Mart', 100),
        paid('11-03', 'Fern Metro', 100),
        for (final day in ['12-02', '12-04', '12-08', '12-10']) paid(day, 'Neem Cafe', 100),
        marking(paid('12-05', 'Reed Mart', 200), oneOff: true),
        paid('12-06', 'Reed Mart', 100),
        for (final day in ['12-01', '12-02', '12-03']) paid(day, 'Fern Metro', 10),
        paid('12-07', 'Fern Cabs', 70),
        paid('12-07', 'Gulmohar Books', 200),
        paid('12-08', 'Rowan', 100, kind: EntryKind.unknown),
      ],
      goal: goalWith(3000),
      also: {'fern cabs': Category.travel},
    );
    CoachRequest request() => strategies.coach(MoneyQuestion.start, p)!;

    test('is about exactly the shared question', () {
      expect(bodyOf(request()), contract['question']);
    });

    test('the same findings are true here as at the gateway', () {
      final rules = readShared('strategies.json')['coach'] as Map<String, dynamic>;
      for (final MapEntry(key: question, value: choices)
          in (contract['choices'] as Map<String, dynamic>).entries) {
        expect(
          StrategyCatalog.choicesIn(rules, {
            ...contract['question'] as Map<String, dynamic>,
            'question': question,
          }),
          choices,
          reason: question,
        );
      }
    });

    for (final example in maps(contract['valid_results'])) {
      test('is read with ${example['name']}', () {
        final answer = strategies.readCoach(request(), example['body'])!;
        final body = example['body'] as Map<String, dynamic>;
        expect(answer.focus?.name, body['focus']);
        expect(answer.evidence, body['evidence']);
        final shown = '${answer.text} ${answer.steps.map((s) => '${s.title} ${s.detail}')}';
        expect(shown, isNot(matches(RegExp('[0-9₹_]'))), reason: 'no figure comes with it');
      });
    }

    for (final example in maps(contract['invalid_results'])) {
      test('is refused: ${example['name']}', () {
        expect(strategies.readCoach(request(), example['body']), isNull);
      });
    }
  });
}
