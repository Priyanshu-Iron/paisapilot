import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';

import '../shared.dart';

final now = DateTime.parse(canonicalWeek['now'] as String);

Entry fixture(String key) => Entry.fromJson(canonicalWeek[key] as Map<String, dynamic>);

Entry entry(
  String id, {
  String at = '2026-11-22T10:00:00+05:30',
  String merchant = 'Neem Café',
  int paise = 10000,
  EntryKind kind = EntryKind.expense,
  EntryStatus status = EntryStatus.settled,
  String? reference,
}) => Entry(
  id: id,
  source: EntrySource.alert,
  at: DateTime.parse(at),
  merchant: merchant,
  amountPaise: paise,
  kind: kind,
  status: status,
  reference: reference,
);

Ledger resolve(List<Entry> entries, {Map<String, Category> rules = const {}}) =>
    Ledger.resolve(entries, rules: rules, hints: hints);

Summary week(Ledger ledger) => ledger.summary(Period.week(now));

void main() {
  group('golden scenarios', () {
    for (final scenario in maps(canonicalWeek['scenarios'])) {
      test(scenario['name'] as String, () {
        var entries = maps(canonicalWeek['entries']).map(Entry.fromJson).toList();
        var before = entries;
        for (final step in maps(scenario['steps'])) {
          final previous = entries;
          List<Entry> change(Entry Function(Entry) edit) => [
            for (final e in entries) e.id == step['id'] ? edit(e) : e,
          ];
          entries = switch (step['do']) {
            'add' => [...entries, fixture(step['entry'] as String)],
            'remove' => entries.where((e) => e.id != step['id']).toList(),
            'duplicate' => change((e) => e.withDecision(duplicate: DuplicateDecision.duplicate)),
            'separate' => change((e) => e.withDecision(duplicate: DuplicateDecision.separate)),
            'category' => change(
              (e) => e.withDecision(category: Category.values.byName(step['category'] as String)),
            ),
            'kind' => change(
              (e) => e.withDecision(kind: EntryKind.values.byName(step['kind'] as String)),
            ),
            'undo' => before,
            _ => throw StateError('unknown step ${step['do']}'),
          };
          before = previous;
        }

        final expected = scenario['expect'] as Map<String, dynamic>;
        for (final period in [Period.week(now), Period.month(now)]) {
          final summary = resolve(entries).summary(period);
          expect(summary.grossPaise, expected['gross']);
          expect(summary.refundPaise, expected['refunds']);
          expect(summary.netPaise, expected['net']);
          expect({
            for (final e in summary.byCategory.entries) e.key.name: e.value,
          }, expected['categories']);
          if (expected['days'] case final Map<String, dynamic> days) {
            expect({
              for (final e in summary.byDay.entries)
                if (e.value != 0) '${e.key}': e.value,
            }, days);
          }
        }
        expect(
          resolve(entries).needsReview.map((r) => r.entry.id).toSet(),
          (expected['review'] as List<dynamic>).toSet(),
        );
      });
    }
  });

  group('payment references', () {
    test('two alerts for one payment count once', () {
      final ledger = resolve([
        entry('a', reference: '111'),
        entry('b', reference: '111', at: '2026-11-22T10:01:00+05:30'),
      ]);
      expect(week(ledger).netPaise, 10000);
      expect(ledger.needsReview, isEmpty);
      expect(ledger['b']!.state, EntryState.merged);
    });

    test('a pending payment that later succeeds counts once', () {
      final ledger = resolve([
        entry('a', reference: '111', status: EntryStatus.pending),
        entry('b', reference: '111', at: '2026-11-22T10:05:00+05:30'),
      ]);
      expect(week(ledger).netPaise, 10000);
    });

    test('a late replay of the pending alert does not undo the success', () {
      final ledger = resolve([
        entry('a', reference: '111'),
        entry('b', reference: '111', status: EntryStatus.pending, at: '2026-11-22T10:05:00+05:30'),
      ]);
      expect(week(ledger).netPaise, 10000);
    });

    test('different known merchants for one reference conflict after normalization', () {
      final ledger = resolve([
        entry('a', reference: '111'),
        entry('b', merchant: 'Tea Stall', reference: '111'),
      ]);
      expect(ledger['a']!.review, ReviewReason.conflictingDetails);
      expect(week(ledger).netPaise, 0);
    });

    test('equal purchases with different references both count', () {
      final ledger = resolve([
        entry('a', reference: '111'),
        entry('b', reference: '222', at: '2026-11-22T10:01:00+05:30'),
      ]);
      expect(week(ledger).netPaise, 20000);
      expect(ledger.needsReview, isEmpty);
    });

    test('conflicting details for one payment wait for the person', () {
      final byAmount = resolve([
        entry('a', reference: '111'),
        entry('b', reference: '111', paise: 20000),
      ]);
      final byStatus = resolve([
        entry('a', reference: '111'),
        entry('b', reference: '111', status: EntryStatus.failed, at: '2026-11-22T10:05:00+05:30'),
      ]);
      for (final ledger in [byAmount, byStatus]) {
        expect(week(ledger).netPaise, 0);
        expect(ledger['a']!.review, ReviewReason.conflictingDetails);
      }
    });

    test('a decision about a payment still holds when a later update becomes the first', () {
      final ledger = resolve([
        entry('a', reference: '111').withDecision(category: Category.other),
        entry('b', reference: '111', at: '2026-11-22T09:59:00+05:30'),
      ]);
      expect(week(ledger).byCategory, {Category.other: 10000});
    });
  });

  group('possible duplicates', () {
    test('need the same merchant, amount and nearly the same time', () {
      final ledger = resolve([
        entry('a'),
        entry('later', at: '2026-11-22T10:11:00+05:30'),
        entry('amount', paise: 10100, at: '2026-11-22T10:01:00+05:30'),
        entry('merchant', merchant: 'Kadam Canteen', at: '2026-11-22T10:01:00+05:30'),
      ]);
      expect(ledger.needsReview, isEmpty);
      expect(week(ledger).netPaise, 40100);
    });

    test('point at the entry they match', () {
      final ledger = resolve([entry('a'), entry('b', at: '2026-11-22T10:10:00+05:30')]);
      expect(ledger['b']!.review, ReviewReason.possibleDuplicate);
      expect(ledger['b']!.relatedId, 'a');
      expect(ledger['b']!.contributionPaise, 0);
    });

    test('are counted again if the entry they matched stops counting', () {
      final ledger = resolve([
        entry('a').withDecision(kind: EntryKind.transfer),
        entry(
          'b',
          at: '2026-11-22T10:01:00+05:30',
        ).withDecision(duplicate: DuplicateDecision.duplicate),
      ]);
      expect(week(ledger).netPaise, 10000);
    });
  });

  group('refunds', () {
    Entry refund(String id, int paise, {String at = '2026-11-22T12:00:00+05:30'}) =>
        entry(id, paise: paise, kind: EntryKind.refund, at: at);

    test('reference selects the original category and never spills to a newer purchase', () {
      final earlier = entry(
        'original',
        reference: '123456',
      ).withDecision(category: Category.shopping);
      final recent = entry(
        'recent',
        at: '2026-11-22T11:00:00+05:30',
        reference: '654321',
        paise: 20000,
      ).withDecision(category: Category.food);
      Ledger credit(int paise, String? ref) => resolve([
        earlier,
        recent,
        entry(
          'r',
          kind: EntryKind.refund,
          paise: paise,
          at: '2026-11-22T12:00:00+05:30',
          reference: ref,
        ),
      ]);
      final matched = credit(4000, '123456');
      expect(matched['r']!.relatedId, 'original');
      expect(week(matched).byCategory, {Category.shopping: 6000, Category.food: 20000});
      for (final held in [credit(10001, '123456'), credit(4000, null), credit(4000, '999999')]) {
        expect(held['r']!.review, ReviewReason.unmatchedRefund);
        expect(week(held).netPaise, 30000);
      }
    });

    test('two nearby copies of a partial refund only credit once until confirmed', () {
      final records = [
        entry('buy'),
        refund('r1', 2000),
        refund('r2', 2000, at: '2026-11-22T12:01:00+05:30'),
      ];
      final ledger = resolve(records);
      expect(ledger['r2']!.review, ReviewReason.possibleDuplicate);
      expect(week(ledger).refundPaise, 2000);
      records[2] = records[2].withDecision(duplicate: DuplicateDecision.separate);
      expect(week(resolve(records)).refundPaise, 4000);
    });

    test('never exceed the purchase they belong to', () {
      final ledger = resolve([
        entry('buy'),
        refund('r1', 6000),
        refund('r2', 6000, at: '2026-11-22T13:00:00+05:30'),
      ]);
      expect(week(ledger).netPaise, 4000);
      expect(ledger['r2']!.review, ReviewReason.unmatchedRefund);
    });

    test('follow the purchase when its category is corrected', () {
      final ledger = resolve([
        entry('buy').withDecision(category: Category.entertainment),
        refund('r1', 4000),
      ]);
      expect(week(ledger).byCategory, {Category.entertainment: 6000});
    });

    test('cannot match a purchase that failed or came later', () {
      final ledger = resolve([
        entry('failed', status: EntryStatus.failed),
        entry('later', at: '2026-11-22T14:00:00+05:30'),
        refund('r1', 4000),
      ]);
      expect(ledger['r1']!.review, ReviewReason.unmatchedRefund);
      expect(week(ledger).netPaise, 10000);
    });

    group('on the day of the purchase', () {
      Entry record(
        String id,
        EntryKind kind, {
        String at = '2026-11-22T12:00:00+05:30',
        bool timeKnown = false,
        String? reference,
      }) => Entry(
        id: id,
        source: EntrySource.statement,
        at: DateTime.parse(at),
        merchant: 'Neem Café',
        amountPaise: 10000,
        kind: kind,
        direction: kind == EntryKind.expense
            ? PaymentDirection.outgoing
            : PaymentDirection.incoming,
        status: EntryStatus.settled,
        timeKnown: timeKnown,
        reference: reference,
      );

      // A statement with days only puts both at noon, and IDs are random.
      for (final (buy, back) in [('a', 'b'), ('b', 'a')]) {
        test('are matched when neither has a time, with IDs $buy and $back', () {
          final ledger = resolve([
            record(buy, EntryKind.expense),
            record(back, EntryKind.income).withDecision(kind: EntryKind.refund),
          ]);
          expect(ledger[back]!.relatedId, buy);
          expect(week(ledger).netPaise, 0);
        });
      }

      test('are matched when only one of them has a time', () {
        for (final (buyAt, refundAt) in [
          (null, '2026-11-22T10:30:00+05:30'),
          ('2026-11-22T15:00:00+05:30', null),
        ]) {
          final ledger = resolve([
            record(
              'buy',
              EntryKind.expense,
              at: buyAt ?? '2026-11-22T12:00:00+05:30',
              timeKnown: buyAt != null,
            ),
            record(
              'back',
              EntryKind.refund,
              at: refundAt ?? '2026-11-22T12:00:00+05:30',
              timeKnown: refundAt != null,
            ),
          ]);
          expect(ledger['back']!.relatedId, 'buy');
        }
      });

      test('are not matched to a purchase on a later day', () {
        final ledger = resolve([
          record('back', EntryKind.refund),
          record('buy', EntryKind.expense, at: '2026-11-23T12:00:00+05:30'),
        ]);
        expect(ledger['back']!.review, ReviewReason.unmatchedRefund);
      });

      test('are matched by name when the credit has a reference of its own', () {
        final ledger = resolve([
          record('buy', EntryKind.expense, reference: '612345678901'),
          record(
            'back',
            EntryKind.income,
            reference: '612345678999',
          ).withDecision(kind: EntryKind.refund),
        ]);
        expect(ledger['back']!.relatedId, 'buy');
        expect(week(ledger).netPaise, 0);
      });
    });

    test('can leave a period with a net credit', () {
      final ledger = resolve([entry('buy', at: '2026-11-10T10:00:00+05:30'), refund('r1', 10000)]);
      expect(week(ledger).netPaise, -10000);
    });
  });

  test('years of payments are worked out without a pause', () {
    // The ledger is worked out after every change, so this has to stay quick. Comparing every
    // payment with every other took 16 seconds here.
    final many = [
      for (var i = 0; i < 5000; i++)
        Entry(
          id: 'e$i',
          source: EntrySource.alert,
          at: DateTime.utc(2025).add(Duration(hours: 3 * i)),
          merchant: 'Shop ${i % 60}',
          amountPaise: 1000 + i % 90,
          kind: i % 20 == 19 ? EntryKind.refund : EntryKind.expense,
          status: EntryStatus.settled,
        ),
    ];
    final watch = Stopwatch()..start();
    expect(resolve(many).all, hasLength(5000));
    expect(watch.elapsed, lessThan(const Duration(seconds: 3)));
  });

  group('categories', () {
    test('the person beats a remembered rule, which beats the word list', () {
      final e = entry('a', merchant: 'Gulmohar Metro');
      final rules = {'gulmohar metro': Category.other};
      expect(resolve([e])['a']!.category, Category.travel);
      expect(resolve([e], rules: rules)['a']!.category, Category.other);
      expect(
        resolve([e.withDecision(category: Category.food)], rules: rules)['a']!.category,
        Category.food,
      );
    });

    test('a remembered rule settles other unknown entries from that merchant', () {
      final ledger = resolve(
        [entry('a', merchant: 'Sri Print Point')],
        rules: {'sri print point': Category.education},
      );
      expect(ledger['a']!.categoryFrom, CategorySource.rememberedRule);
      expect(ledger.needsReview, isEmpty);
    });
  });

  test('an unknown status waits for the person and does not count', () {
    final ledger = resolve([entry('a', status: EntryStatus.unknown)]);
    expect(ledger['a']!.review, ReviewReason.unclearStatus);
    expect(week(ledger).netPaise, 0);
    final confirmed = resolve([
      entry('a', status: EntryStatus.unknown).withDecision(status: EntryStatus.settled),
    ]);
    expect(week(confirmed).netPaise, 10000);
  });

  test('money in, transfers and top-ups are not spending', () {
    final ledger = resolve([
      entry('a', kind: EntryKind.income),
      entry('b', kind: EntryKind.transfer),
      entry('c', kind: EntryKind.topUp),
    ]);
    expect(week(ledger).netPaise, 0);
    expect(ledger.needsReview, isEmpty);
  });

  test('entry order does not change the result', () {
    final entries = maps(canonicalWeek['entries']).map(Entry.fromJson).toList();
    expect(week(resolve(entries.reversed.toList())).netPaise, 178800);
  });

  test('entries survive a round trip through storage', () {
    final e = entry('a', reference: '111').withDecision(
      category: Category.food,
      kind: EntryKind.expense,
      status: EntryStatus.settled,
      duplicate: DuplicateDecision.separate,
    );
    expect(Entry.fromJson(e.toJson()).toJson(), e.toJson());
  });

  group('needsCheck', () {
    Entry read(
      String id, {
      bool needsCheck = true,
      EntrySource source = EntrySource.screenshot,
      EntryStatus status = EntryStatus.settled,
      EntryKind kind = EntryKind.expense,
      String? reference,
      int paise = 10000,
    }) => Entry(
      id: id,
      source: source,
      at: DateTime.parse('2026-11-22T10:00:00+05:30'),
      merchant: 'Neem Café',
      amountPaise: paise,
      kind: kind,
      status: status,
      reference: reference,
      needsCheck: needsCheck,
    );

    test('holds an entry until the person confirms it', () {
      final held = resolve([read('a')]);
      expect((held['a']!.state, held['a']!.review), (EntryState.held, ReviewReason.shakyReading));
      expect(week(held).netPaise, 0);
      final sure = resolve([read('a').checked()]);
      expect(sure['a']!.state, EntryState.counted);
      expect(week(sure).netPaise, 10000);
    });

    test('holds money in too, because it can change a balance', () {
      expect(resolve([read('a', kind: EntryKind.income)])['a']!.review, ReviewReason.shakyReading);
    });

    test('has nothing to ask about a payment that failed', () {
      final ledger = resolve([read('a', status: EntryStatus.failed)]);
      expect((ledger['a']!.state, ledger['a']!.review), (EntryState.failed, null));
    });

    test('is settled by a clear record of the same payment', () {
      for (final order in [
        [
          read('a', reference: '900000000001'),
          read('b', reference: '900000000001', needsCheck: false),
        ],
        [
          read('a', reference: '900000000001', needsCheck: false),
          read('b', reference: '900000000001'),
        ],
      ]) {
        final ledger = resolve(order);
        expect(ledger['a']!.state, EntryState.counted);
        expect(week(ledger).netPaise, 10000);
      }
      final both = resolve([
        read('a', reference: '900000000001'),
        read('b', reference: '900000000001'),
      ]);
      expect(both['a']!.review, ReviewReason.shakyReading);
    });

    test('a corrected reading keeps everything else', () {
      final fixed = read('a', status: EntryStatus.unknown).checked(
        amountPaise: 14050,
        merchant: 'Fern Tea',
        at: DateTime.parse('2026-11-21T12:00:00+05:30'),
        timeKnown: false,
      );
      expect((fixed.amountPaise, fixed.merchant, fixed.timeKnown), (14050, 'Fern Tea', false));
      expect((fixed.needsCheck, fixed.source, fixed.id), (false, EntrySource.screenshot, 'a'));
      // Confirming a reading says the money left.
      expect(resolve([fixed])['a']!.state, EntryState.counted);
    });
  });

  group('records from different places', () {
    Entry record(
      String id, {
      EntrySource source = EntrySource.alert,
      PaymentPlatform platform = PaymentPlatform.phonePe,
      String merchant = 'Fern Tea',
      String at = '09:00',
      String? reference,
    }) => Entry(
      id: id,
      source: source,
      paymentPlatform: platform,
      at: DateTime.parse('2026-11-22T$at:00+05:30'),
      merchant: merchant,
      amountPaise: 2000,
      kind: EntryKind.expense,
      status: EntryStatus.settled,
      reference: reference,
    );

    test('a statement’s leading zeros are the same reference', () {
      final ledger = resolve([
        record('a', reference: '900000000001'),
        record('b', source: EntrySource.statement, at: '12:00', reference: '0000900000000001'),
      ]);
      expect(ledger['b']!.state, EntryState.merged);
      expect(week(ledger).netPaise, 2000);
    });

    test('two kinds of reference are no proof of two payments', () {
      Ledger withOther(String other) => resolve([
        record('a', reference: '900000000001'),
        record('b', at: '09:04', reference: other),
      ]);
      expect(withOther('S83620417')['b']!.review, ReviewReason.possibleDuplicate);
      expect(week(withOther('S83620417')).netPaise, 2000);
      expect(week(withOther('900000000002')).netPaise, 4000);
    });

    test('a screenshot of the bank’s payment doesn’t count the app’s alert too', () {
      final ledger = resolve([
        record('bank', platform: PaymentPlatform.unknown, reference: '1', merchant: 'Ramesh'),
        record('shot', source: EntrySource.screenshot, reference: '1', merchant: 'Ramesh'),
        record('app', at: '09:01'),
      ]);
      expect(ledger['app']!.review, ReviewReason.possibleDuplicate);
      expect(week(ledger).netPaise, 2000);
    });
  });

  group('one batch', () {
    Entry read(String id, String at, {String? batch = 'b', String? maybe}) => Entry(
      id: id,
      source: EntrySource.screenshot,
      at: DateTime.parse('2026-11-22T$at:00+05:30'),
      merchant: 'Fern Tea',
      amountPaise: 2000,
      kind: EntryKind.expense,
      status: EntryStatus.settled,
      batch: batch,
      maybeSameAs: maybe,
    );

    test('two teas in one list aren’t questioned, because the list showed both', () {
      expect(week(resolve([read('a', '09:00'), read('b', '09:05')])).netPaise, 4000);
      final apart = resolve([read('a', '09:00'), read('b', '09:05', batch: 'c')]);
      expect(apart['b']!.review, ReviewReason.possibleDuplicate);
    });

    test('a marked one still is', () {
      final ledger = resolve([read('a', '09:00'), read('b', '09:00', maybe: 'a')]);
      expect(ledger['b']!.review, ReviewReason.possibleDuplicate);
    });

    test('a possible copy of a debit nobody has sorted waits too', () {
      final bank = Entry(
        id: 'bank',
        source: EntrySource.alert,
        at: DateTime.parse('2026-11-22T09:00:00+05:30'),
        merchant: unknownPayee,
        amountPaise: 2000,
        kind: EntryKind.unknown,
        direction: PaymentDirection.outgoing,
        status: EntryStatus.settled,
      );
      final ledger = resolve([bank, read('a', '12:00', maybe: 'bank')]);
      expect(ledger['a']!.review, ReviewReason.possibleDuplicate);
      expect(ledger['a']!.relatedId, 'bank');
    });

    test('a possible copy of a transfer waits, and of money in doesn’t', () {
      for (final (kind, state) in [
        (EntryKind.transfer, EntryState.held),
        (EntryKind.topUp, EntryState.held),
        (EntryKind.income, EntryState.counted),
      ]) {
        final sent = entry('sent', at: '2026-11-22T09:00:00+05:30', paise: 2000, kind: kind);
        final ledger = resolve([sent, read('a', '12:00', maybe: 'sent')]);
        expect(ledger['a']!.state, state, reason: '$kind');
      }
    });
  });
  group('a name or Paid via that the person changed', () {
    const phonePe = (platform: PaymentPlatform.phonePe, app: null);
    Entry named(Entry e, String name) => e.withDecision(merchant: name);

    test('is shown, and what was recorded is kept', () {
      final e = entry('a').withDecision(merchant: 'Chai Stall', paidVia: phonePe);
      expect((e.merchant, e.merchantKey, e.paidVia), ('Chai Stall', 'chai stall', 'PhonePe'));
      expect((e.recordedMerchant, e.recordedKey), ('Neem Café', 'neem café'));
      expect(e.recordedPlatform, PaymentPlatform.unknown);
      final saved = Entry.fromJson(jsonDecode(jsonEncode(e.toJson())) as Map<String, dynamic>);
      expect((saved.merchant, saved.recordedMerchant), ('Chai Stall', 'Neem Café'));
      expect((saved.paidVia, saved.recordedPlatform), ('PhonePe', PaymentPlatform.unknown));
      final other = e.withDecision(paidVia: (platform: PaymentPlatform.otherUpi, app: 'Fern Bank'));
      expect(Entry.fromJson(other.toJson()).paidVia, 'Fern Bank');
      expect(entry('a').toJson().keys, isNot(contains(startsWith('user_'))));
    });

    test('from a newer version is ignored if it can’t be read', () {
      final json = entry('a').toJson()
        ..['user_merchant'] = 7
        ..['user_platform'] = 'crypto';
      expect(Entry.fromJson(json).merchant, 'Neem Café');
      expect(Entry.fromJson(json).paymentPlatform, PaymentPlatform.unknown);
    });

    test('belongs to the payment, whichever of its records was changed', () {
      for (final changed in ['a', 'b']) {
        final ledger = resolve([
          for (final e in [
            entry('a', reference: '111'),
            entry('b', reference: '111', at: '2026-11-22T10:01:00+05:30'),
          ])
            e.id == changed ? e.withDecision(merchant: 'Chai Stall', paidVia: phonePe) : e,
        ]);
        expect(ledger.needsReview.map((r) => r.review), isNot(contains(isNotNull)));
        expect(week(ledger).netPaise, 10000);
        expect(
          (ledger['a']!.entry.merchant, ledger['a']!.entry.paidVia),
          ('Chai Stall', 'PhonePe'),
        );
        expect(ledger['b']!.state, EntryState.merged);
      }
    });

    test('never decides whether two records are one payment', () {
      final again = entry('b', at: '2026-11-22T10:01:00+05:30');
      for (final entries in [
        [named(entry('a'), 'Chai Stall'), again],
        [entry('a'), named(again, 'Chai Stall')],
      ]) {
        expect(resolve(entries)['b']!.review, ReviewReason.possibleDuplicate);
      }
      // Two autos within ten minutes stay two, even after both are called Auto.
      final apart = resolve([
        named(entry('a', merchant: 'Mira Fern'), 'Auto'),
        named(entry('b', merchant: 'Asha Reed', at: '2026-11-22T10:01:00+05:30'), 'Auto'),
      ]);
      expect(week(apart).netPaise, 20000);
      expect(apart.needsReview, isEmpty);
    });

    test('leaves a bank alert one that the UPI app may repeat', () {
      Entry alert(String id, PaymentPlatform platform, String merchant) => Entry(
        id: id,
        source: EntrySource.alert,
        paymentPlatform: platform,
        at: now.subtract(const Duration(hours: 1)),
        merchant: merchant,
        amountPaise: 7300,
        kind: EntryKind.expense,
        status: EntryStatus.settled,
      );
      final bank = alert('a', PaymentPlatform.unknown, 'Mira').withDecision(paidVia: phonePe);
      expect(bank.isBankAlert, isTrue);
      final ledger = resolve([bank, alert('b', PaymentPlatform.phonePe, 'Neem Café')]);
      expect(ledger['b']!.review, ReviewReason.possibleDuplicate);
    });

    test('still lets a refund find its purchase', () {
      final ledger = resolve([
        named(entry('a'), 'Chai Stall'),
        entry('r', kind: EntryKind.refund, paise: 4000, at: '2026-11-22T11:00:00+05:30'),
      ]);
      expect(week(ledger).netPaise, 6000);
    });

    test('can bring a category, but never loses one', () {
      final cafe = entry('a', merchant: 'Neem Cafe');
      expect(
        resolve([named(entry('a', merchant: 'Mira Fern'), 'Petrol')])['a']!.category,
        Category.travel,
      );
      expect(resolve([named(cafe, 'Mira')])['a']!.category, Category.food);
      final rules = {'mira fern': Category.education};
      final fern = entry('a', merchant: 'Mira Fern');
      expect(resolve([named(fern, 'Chai Stall')], rules: rules)['a']!.category, Category.education);
      expect(
        resolve(
          [named(fern, 'Classes')],
          rules: {...rules, 'classes': Category.other},
        )['a']!.category,
        Category.other,
        reason: 'the newer name decides first',
      );
    });
  });
}
