import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/domain/candidate.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/matching.dart';

import '../shared.dart';

DateTime ist(String at) => DateTime.parse('2026-12-${at.replaceFirst(' ', 'T')}:00+05:30');

/// A time such as `25 20:15`, or only a day such as `25`.
Candidate found(
  String when, {
  int? paise = 2000,
  String payee = 'Fern Tea',
  PaymentDirection direction = PaymentDirection.outgoing,
  String? reference,
  EntrySource source = EntrySource.screenshot,
  EntryStatus status = EntryStatus.settled,
  PaymentPlatform platform = PaymentPlatform.unknown,
  int page = 0,
}) {
  final timed = when.contains(' ');
  return Candidate(
    amountPaise: paise,
    direction: direction,
    at: ist(timed ? when : '$when 12:00'),
    timeKnown: timed,
    payee: payee,
    source: source,
    status: status,
    shaky: false,
    batch: 'b',
    reference: reference,
    platform: platform,
    page: page,
  );
}

Entry known(
  String when, {
  String id = 'k',
  int paise = 2000,
  String payee = 'Fern Tea',
  EntryKind kind = EntryKind.expense,
  PaymentDirection direction = PaymentDirection.unknown,
  String? reference,
  EntrySource source = EntrySource.alert,
  EntryStatus status = EntryStatus.settled,
  PaymentPlatform platform = PaymentPlatform.phonePe,
  String? maybe,
}) {
  final timed = when.contains(' ');
  return Entry(
    id: id,
    source: source,
    at: ist(timed ? when : '$when 12:00'),
    timeKnown: timed,
    merchant: payee,
    amountPaise: paise,
    kind: kind,
    direction: direction,
    status: status,
    reference: reference,
    paymentPlatform: platform,
    maybeSameAs: maybe,
  );
}

/// `new`, `same k`, `maybe k`, `repeat 0`, `maybe repeat 0` or `out`.
List<String> verdicts(List<Candidate> candidates, [List<Entry> ledger = const []]) => [
  for (final (_, match) in matchCandidates(
    candidates,
    Ledger.resolve(ledger, rules: const {}, hints: hints),
  ))
    switch (match) {
      NewPayment() => 'new',
      SamePayment(:final known) => 'same ${known.id}',
      MaybeSame(:final known) => 'maybe ${known.id}',
      Repeat(:final of, sure: true) => 'repeat $of',
      Repeat(:final of) => 'maybe repeat $of',
      Excluded() => 'out',
    },
];

String one(Candidate candidate, Entry entry) => verdicts([candidate], [entry]).single;

void main() {
  test('nothing to compare with is a new payment', () {
    expect(verdicts([found('25 09:05')]), ['new']);
  });

  group('failed and pending', () {
    for (final status in [EntryStatus.failed, EntryStatus.pending]) {
      test('$status is left out, even with the same reference', () {
        final c = found('25 09:05', status: status, reference: '900000000001');
        expect(one(c, known('25 09:05', reference: '900000000001')), 'out');
      });
    }

    test('a failed entry in the ledger matches nothing', () {
      expect(one(found('25 09:05'), known('25 09:05', status: EntryStatus.failed)), 'new');
      final corrected = known('25 09:05').withDecision(status: EntryStatus.failed);
      expect(one(found('25 09:05'), corrected), 'new');
    });
  });

  group('references', () {
    test('the same one is the same payment, whatever the name and time', () {
      final c = found('24', payee: 'Unrelated', reference: '900000000001');
      expect(one(c, known('25 09:05', reference: '900000000001')), 'same k');
    });

    test('two different ones are different payments', () {
      final c = found('25 09:05', reference: '900000000002');
      expect(one(c, known('25 09:05', reference: '900000000001')), 'new');
    });

    test('leading zeros on a statement don’t make another one', () {
      final c = found('24', payee: 'Unrelated', reference: '0000900000000001');
      expect(one(c, known('25 09:05', reference: '900000000001')), 'same k');
      expect(one(c, known('25 09:05', reference: '900000000002')), 'new');
    });

    test('two different kinds of number say nothing, so the time and name decide', () {
      for (final own in ['T2512251000123456789012', 'S83620417', 'CICAGOJQ9ZTXHG']) {
        final alert = known('25 09:05', reference: '900000000001');
        expect(one(found('25 09:07', reference: own), alert), 'same k', reason: own);
        expect(one(found('25', reference: own), alert), 'maybe k', reason: own);
        expect(one(found('25 11:07', reference: own), alert), 'new', reason: own);
      }
    });

    test('two different numbers of one kind are different payments', () {
      final alert = known('25 09:05', reference: 'T2512250905123456789012');
      expect(one(found('25 09:06', reference: 'T2512250906123456789012'), alert), 'new');
    });

    test('one missing falls back to the other rules', () {
      expect(one(found('25 09:05', reference: '900000000002'), known('25 09:05')), 'same k');
      expect(one(found('25 09:05'), known('25 09:05', reference: '900000000001')), 'same k');
    });

    test('money coming back under the same one is another event', () {
      final c = found('26 09:05', direction: PaymentDirection.incoming, reference: '900000000001');
      expect(one(c, known('25 09:05', reference: '900000000001')), 'new');
    });

    test('an unreadable amount can still be matched by one', () {
      final c = found('25', paise: null, reference: '900000000001');
      expect(one(c, known('25 09:05', reference: '900000000001')), 'same k');
      expect(one(found('25 09:05', paise: null), known('25 09:05')), 'new');
    });
  });

  group('a number on a statement', () {
    Candidate line(
      String when, {
      int paise = 500000,
      String reference = 'LN44556677',
      PaymentDirection direction = PaymentDirection.outgoing,
    }) => found(
      when,
      paise: paise,
      reference: reference,
      direction: direction,
      source: EntrySource.statement,
    );
    Entry before(String when, {int paise = 500000}) => known(
      when,
      paise: paise,
      reference: 'LN44556677',
      source: EntrySource.statement,
      platform: PaymentPlatform.unknown,
    );

    /// The reference each row keeps, since the ledger takes one reference for one payment.
    List<String?> kept(List<Candidate> rows, [List<Entry> ledger = const []]) => [
      for (final (c, _) in matchCandidates(
        rows,
        Ledger.resolve(ledger, rules: const {}, hints: hints),
      ))
        c.reference,
    ];

    test('that several payments share isn’t theirs', () {
      final instalments = [line('02'), line('24')];
      expect(verdicts(instalments), ['new', 'new']);
      expect(kept(instalments), [null, null]);
      final sameDay = [line('24'), line('24')];
      expect(verdicts(sameDay), ['new', 'new']);
      expect(kept(sameDay), [null, null]);
    });

    test('goes with the payment and not with its charge', () {
      final rows = [
        line('24', paise: 590, reference: '900000000001'),
        line('24', reference: '900000000001'),
      ];
      expect(verdicts(rows), ['new', 'new']);
      expect(kept(rows), [null, '900000000001']);
    });

    test('that an earlier statement had for another payment isn’t its own', () {
      for (final other in [before('02'), before('24', paise: 480000)]) {
        expect(one(line('24'), other), 'new');
        expect(kept([line('24')], [other]), [null]);
      }
      expect(one(line('24'), before('25')), 'same k');
    });

    test('stays on money that came back, and on a payment that is there twice', () {
      final back = line('24', reference: '900000000001', direction: PaymentDirection.incoming);
      final rows = [line('02', reference: '900000000001'), back];
      expect(verdicts(rows), ['new', 'new']);
      expect(kept(rows), ['900000000001', '900000000001']);
      final twice = [line('24', reference: '900000000001'), line('24', reference: '900000000001')];
      expect(verdicts(twice), ['new', 'repeat 0']);
    });
  });

  group('a statement that is added again', () {
    final line = found('24', source: EntrySource.statement);
    final numbered = found('24', source: EntrySource.statement, reference: '900000000001');

    test('finds a payment that was corrected before it was added', () {
      for (final row in [line, numbered]) {
        final fixed = row
            .fixed((amountPaise: 2500, payee: 'Neem Books', at: ist('20 09:00'), timeKnown: true))
            .paying((platform: PaymentPlatform.paytm, app: null))
            .toEntry('k');
        expect((fixed.amountPaise, fixed.recordedMerchant), (2500, 'Neem Books'));
        expect(one(row, fixed), 'same k');
        expect(one(row, Entry.fromJson(fixed.toJson())), 'same k');
      }
    });

    test('finds a payment that was corrected afterwards, whatever the person said about it', () {
      for (final row in [line, numbered]) {
        final entry = row.toEntry('k');
        for (final changed in [
          entry.checked(amountPaise: 2500, at: ist('20 12:00')),
          entry.checked(merchant: 'Neem Books').checked(amountPaise: 2500),
          entry.withDecision(kind: EntryKind.income),
          entry.withDecision(status: EntryStatus.failed),
          entry.withDecision(duplicate: DuplicateDecision.duplicate, merchant: 'Neem'),
          entry.alsoSeen(found('24 10:15')).withDecision(category: Category.food),
        ]) {
          expect(one(row, changed), 'same k', reason: '${changed.toJson()}');
          expect(one(row, Entry.fromJson(changed.toJson())), 'same k');
        }
      }
    });

    test('keeps nothing extra for a payment that wasn’t changed', () {
      expect(line.toEntry('k').toJson().containsKey('as_read'), isFalse);
      expect(
        line.toEntry('k').withDecision(merchant: 'Neem').toJson().containsKey('as_read'),
        isFalse,
      );
    });

    test('doesn’t take the corrected amount for another line', () {
      final entry = line.toEntry('k').checked(amountPaise: 2500);
      final other = found('24', paise: 2500, payee: 'Gulmohar', source: EntrySource.statement);
      expect(verdicts([line, other], [entry]), ['same k', 'new']);
    });
  });

  test('a long statement and a long ledger are compared quickly', () {
    final entries = [
      for (var i = 0; i < 4000; i++)
        known('${1 + i % 28}'.padLeft(2, '0'), id: '$i', paise: 100 + i, payee: 'Shop $i'),
    ];
    final ledger = Ledger.resolve(entries, rules: const {}, hints: hints);
    final rows = [
      for (var i = 0; i < 500; i++)
        found('24', paise: 100 + i, reference: 'S$i'.padRight(9, '0'), payee: 'Shop $i'),
    ];
    final watch = Stopwatch()..start();
    expect(matchCandidates(rows, ledger), hasLength(500));
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });

  group('amount and direction', () {
    test('one paisa apart is another payment', () {
      expect(one(found('25 09:05', paise: 2001), known('25 09:05')), 'new');
    });

    test('money in never matches money out', () {
      final c = found('25 09:05', direction: PaymentDirection.incoming);
      expect(one(c, known('25 09:05')), 'new');
      expect(one(c, known('25 09:05', kind: EntryKind.income)), 'same k');
      expect(one(c, known('25 09:05', kind: EntryKind.refund)), 'same k');
    });

    test('a bank debit nobody has sorted yet still matches', () {
      final bank = known(
        '25 09:05',
        kind: EntryKind.unknown,
        direction: PaymentDirection.outgoing,
        platform: PaymentPlatform.unknown,
      );
      expect(one(found('25 09:07'), bank), 'same k');
    });
  });

  group('both times known', () {
    test('up to 10 minutes apart is the same payment', () {
      expect(one(found('25 10:00'), known('25 10:10')), 'same k');
      expect(one(found('25 10:10'), known('25 10:00')), 'same k');
    });

    test('11 minutes apart is another payment', () {
      expect(one(found('25 10:00'), known('25 10:11')), 'new');
      expect(one(found('25 10:11'), known('25 10:00')), 'new');
    });

    test('across midnight still counts as minutes', () {
      expect(one(found('26 00:03'), known('25 23:58')), 'same k');
    });

    test('an unknown name on either side is no objection', () {
      expect(one(found('25 10:00', payee: unknownPayee), known('25 10:02')), 'same k');
      expect(one(found('25 10:00'), known('25 10:02', payee: unknownPayee)), 'same k');
    });

    test('two clearly different names are a question', () {
      expect(one(found('25 10:00', payee: 'Neem Books'), known('25 10:02')), 'maybe k');
    });
  });

  group('one time unknown', () {
    test('within 36 hours and a shared word is a question', () {
      expect(one(found('25'), known('26 23:59', payee: 'Fern Tea Room')), 'maybe k');
      expect(one(found('25'), known('27 00:00')), 'maybe k');
    });

    test('later than that is another payment', () {
      expect(one(found('25'), known('27 00:01')), 'new');
      expect(one(found('25'), known('23 23:59')), 'new');
    });

    test('no shared word is another payment if payment apps wrote both names', () {
      final c = found('25', payee: 'Neem Books', platform: PaymentPlatform.phonePe);
      expect(one(c, known('25 09:05')), 'new');
    });

    test('a bank’s name for a shop, or a person’s, can be anything', () {
      final app = found('25', payee: 'Sharma Tea Stall', platform: PaymentPlatform.phonePe);
      final statement = found('25', payee: 'Sharma Tea Stall', source: EntrySource.statement);
      final bank = known('25 10:00', payee: 'Ramesh Kirana', platform: PaymentPlatform.unknown);
      final typed = known('25 21:00', payee: 'Chai', source: EntrySource.manual);
      expect(one(app, bank), 'maybe k');
      expect(one(app, typed), 'maybe k');
      expect(one(statement, known('25 10:00')), 'maybe k');
      // A screenshot that doesn't say which app it is from may be a bank's.
      expect(one(found('25', payee: 'Sharma Tea Stall'), known('25 10:00')), 'maybe k');
      expect(one(app, known('24 10:00', payee: 'Ramesh Kirana')), 'new', reason: 'another day');
    });

    test('the same line on a later statement is the same payment', () {
      Candidate line(String when, {String payee = 'Fern Tea'}) =>
          found(when, payee: payee, source: EntrySource.statement);
      final before = known('25', source: EntrySource.statement, platform: PaymentPlatform.unknown);
      expect(one(line('25'), before), 'same k');
      // The later one has another tea from the same day.
      expect(verdicts([line('25'), line('25')], [before]), ['same k', 'new']);
      expect(one(line('24'), before), 'maybe k');
      expect(one(line('25', payee: 'Neem Books'), before), 'maybe k');
    });

    test('store, shop and upi don’t count as a shared word', () {
      for (final word in ['Store', 'Shop', 'UPI', 'Payment', 'The', 'Pvt Ltd']) {
        expect(
          one(
            found('25', payee: 'Neem $word', platform: PaymentPlatform.phonePe),
            known('25 09:05', payee: 'Gulmohar $word'),
          ),
          'new',
          reason: word,
        );
      }
    });

    test('an unknown name is a question only on the same day', () {
      expect(one(found('25', payee: unknownPayee), known('25 23:30')), 'maybe k');
      expect(one(found('25', payee: unknownPayee), known('26 09:00')), 'new');
    });

    test('names in Hindi can share a word too', () {
      expect(
        one(found('25', payee: 'शर्मा चाय'), known('25 09:05', payee: 'शर्मा स्टोर')),
        'maybe k',
      );
    });

    test('a hand-typed entry only says when it was typed', () {
      final typed = known(
        '25 21:00',
        source: EntrySource.manual,
        platform: PaymentPlatform.unknown,
      );
      expect(one(found('25 09:05'), typed), 'maybe k');
    });
  });

  group('voice', () {
    Candidate said(String day, String what, [PaymentPlatform by = PaymentPlatform.unknown]) =>
        found(day, payee: what, source: EntrySource.voice, platform: by);

    test('voice chai 20 asks about Sharma Tea Stall 20', () {
      expect(one(said('25', 'Chai'), known('25 09:05', payee: 'Sharma Tea Stall')), 'maybe k');
    });

    test('but not on another day', () {
      expect(one(said('25', 'Chai'), known('24 23:59', payee: 'Sharma Tea Stall')), 'new');
    });

    test('cash chai 20 does not', () {
      expect(one(said('25', 'Fern Tea', PaymentPlatform.cash), known('25 09:05')), 'new');
    });

    test('a card payment can be the one the bank reported, and never a UPI one', () {
      final bank = known('25 09:05', platform: PaymentPlatform.unknown);
      expect(one(said('25', 'Fern Tea', PaymentPlatform.card), bank), 'maybe k');
      expect(one(said('25', 'Fern Tea', PaymentPlatform.card), known('25 09:05')), 'new');
    });

    test('cash can be the entry typed by hand', () {
      final typed = known('25 21:00', source: EntrySource.manual, platform: PaymentPlatform.cash);
      expect(one(said('25', 'Fern Tea', PaymentPlatform.cash), typed), 'maybe k');
      expect(one(found('25 20:59'), typed), 'new', reason: 'a UPI screenshot isn’t cash');
    });
  });

  group('one entry, one match', () {
    test('two rows cannot both match one alert', () {
      expect(verdicts([found('25 09:05'), found('25 09:08')], [known('25 09:05')]), [
        'same k',
        'new',
      ]);
    });

    test('the nearest in time wins, whatever the order', () {
      expect(verdicts([found('25 09:12'), found('25 09:06')], [known('25 09:05')]), [
        'new',
        'same k',
      ]);
    });

    test('a reference wins over a nearer time', () {
      expect(
        verdicts(
          [found('25 09:05'), found('25 09:12', reference: '900000000001')],
          [known('25 09:05', reference: '900000000001')],
        ),
        ['new', 'same k'],
      );
    });

    test('a sure match wins over a possible one', () {
      expect(verdicts([found('25'), found('25 12:05')], [known('25 12:00')]), ['new', 'same k']);
    });

    test('each row takes its own entry', () {
      expect(
        verdicts(
          [found('25 09:05'), found('25 17:00')],
          [known('25 17:01', id: 'evening'), known('25 09:04', id: 'morning')],
        ),
        ['same morning', 'same evening'],
      );
    });
  });

  group('everyday repeats', () {
    test('chai at 9 and chai at 5 stay two payments', () {
      expect(verdicts([found('25 09:00'), found('25 17:00')]), ['new', 'new']);
      expect(verdicts([found('25'), found('25')]), ['new', 'new']);
      expect(verdicts([found('25 17:00')], [known('25 09:00')]), ['new']);
    });

    test('the same stall every morning is never questioned', () {
      final mornings = [
        for (var day = 20; day < 25; day++) known('$day 09:0${day - 20}', id: '$day'),
      ];
      expect(verdicts([found('25 09:02')], mornings), ['new']);
      expect(verdicts([for (var day = 20; day < 26; day++) found('$day 09:01')], mornings), [
        'same 20',
        'same 21',
        'same 22',
        'same 23',
        'same 24',
        'new',
      ]);
    });
  });

  group('one share', () {
    test('an overlapping screenshot row is one payment', () {
      expect(verdicts([found('25 09:05'), found('25 09:05', page: 1)]), ['new', 'repeat 0']);
    });

    test('identical rows on one image are two', () {
      expect(verdicts([found('25 09:05'), found('25 09:05')]), ['new', 'new']);
    });

    test('a minute, a name or an amount apart is another payment', () {
      expect(verdicts([found('25 09:05'), found('25 09:06', page: 1)]), ['new', 'new']);
      expect(verdicts([found('25 09:05'), found('25 09:05', page: 1, payee: 'Neem Tea')]), [
        'new',
        'new',
      ]);
      expect(verdicts([found('25 09:05'), found('25 09:05', page: 1, paise: 1)]), ['new', 'new']);
    });

    test('without times an overlap is a question', () {
      expect(verdicts([found('25'), found('25', page: 1)]), ['new', 'maybe repeat 0']);
    });

    test('two on the first image and three on the second leave one new', () {
      expect(
        verdicts([
          found('25 09:05'),
          found('25 09:05'),
          for (var i = 0; i < 3; i++) found('25 09:05', page: 1),
        ]),
        ['new', 'new', 'repeat 0', 'repeat 1', 'new'],
      );
    });

    test('a row on every image is still one payment', () {
      expect(verdicts([for (var i = 0; i < 4; i++) found('25 09:05', page: i)]), [
        'new',
        'repeat 0',
        'repeat 0',
        'repeat 0',
      ]);
      expect(
        verdicts([
          for (var i = 0; i < 3; i++) ...[found('25 09:05', page: i), found('25 09:05', page: i)],
        ]),
        ['new', 'new', 'repeat 0', 'repeat 1', 'repeat 0', 'repeat 1'],
      );
    });

    test('the same reference twice is one payment, even on one image', () {
      expect(
        verdicts([
          found('25 09:05', reference: '900000000001'),
          found('25 09:05', reference: '900000000001'),
        ]),
        ['new', 'repeat 0'],
      );
    });

    test('an overlap doesn’t use up another entry', () {
      expect(
        verdicts(
          [found('25 09:05'), found('25 09:05', page: 1)],
          [known('25 09:05'), known('25 09:09', id: 'other')],
        ),
        ['same k', 'repeat 0'],
      );
    });
  });

  test('a record that is already a duplicate isn’t matched again', () {
    final copy = known('25 09:05', id: 'copy').withDecision(duplicate: DuplicateDecision.duplicate);
    expect(verdicts([found('25 09:05')], [known('25 09:05'), copy]), ['same k']);
    expect(verdicts([found('25 09:05')], [copy]), ['new']);
  });

  group('two records of one payment', () {
    // The ledger asks whether these are one, and counts only the first.
    final bank = known(
      '25 09:05',
      id: 'bank',
      payee: 'Ramesh Kirana',
      platform: PaymentPlatform.unknown,
    );
    final app = known('25 09:06', id: 'app');

    test('match one row, so a second payment isn’t lost', () {
      expect(verdicts([found('25 09:06'), found('25 09:07')], [bank, app]), ['same app', 'new']);
    });

    test('with the same reference too', () {
      final records = [
        known('25 09:05', id: 'one', reference: '900000000001'),
        known('25 09:06', id: 'two', reference: '900000000001'),
      ];
      expect(verdicts([found('25 09:05'), found('25 09:06')], records), ['same one', 'new']);
    });

    test('can still both be found by their own references', () {
      final (a, b) = ('900000000001', '900000000002');
      expect(
        verdicts(
          [found('25 09:05', reference: a), found('25 09:06', reference: b)],
          [
            known('25 09:05', id: 'one', reference: a),
            known('25 09:06', id: 'two', reference: b, maybe: 'one'),
          ],
        ),
        ['same one', 'same two'],
      );
    });
  });

  group('what a match adds to the known entry', () {
    test('its source, and only what was missing', () {
      final bank = known('25 09:05', payee: unknownPayee, platform: PaymentPlatform.unknown);
      final both = bank.alsoSeen(
        found('25 09:06', reference: '900000000001', platform: PaymentPlatform.paytm),
      );
      expect((both.merchant, both.reference), ('Fern Tea', '900000000001'));
      expect(both.source, EntrySource.alert);
      expect(both.alsoFrom, {EntrySource.screenshot});
      expect(both.at, bank.at);
      final named = known(
        '25 09:05',
        reference: '900000000002',
      ).alsoSeen(found('25 09:06', payee: 'Neem', paise: 9900, reference: '900000000001'));
      expect((named.merchant, named.reference), ('Fern Tea', '900000000002'));
      expect(named.amountPaise, 2000);
    });

    test('which app paid, unless a bank reported it', () {
      // The ledger compares a bank's alert with the payment app's own one.
      final bank = known('25 09:05', platform: PaymentPlatform.unknown);
      final heard = known('25', source: EntrySource.voice, platform: PaymentPlatform.unknown);
      final read = found('25 09:06', platform: PaymentPlatform.paytm);
      expect(bank.alsoSeen(read).isBankAlert, isTrue);
      expect(heard.alsoSeen(read).paymentPlatform, PaymentPlatform.paytm);
    });

    test('a pending payment that went through', () {
      final pending = known('25 09:05', status: EntryStatus.pending);
      expect(pending.alsoSeen(found('25 09:05')).status, EntryStatus.settled);
    });

    test('a day-only entry gets its time', () {
      final e = known('25', source: EntrySource.voice).alsoSeen(found('25 09:05'));
      expect((e.timeKnown, e.at), (true, ist('25 09:05')));
    });
  });
  test('a name or Paid via the person changed never hides that a payment is already there', () {
    Entry changed(Entry e) =>
        e.withDecision(merchant: 'Didi', paidVia: (platform: PaymentPlatform.cash, app: null));
    expect(verdicts([found('25 20:15')], [changed(known('25 20:15'))]), ['same k']);
    for (final source in [EntrySource.screenshot, EntrySource.statement]) {
      final before = known('25', source: source, platform: PaymentPlatform.unknown);
      expect(
        verdicts([found('25')], [changed(before)]),
        verdicts([found('25')], [before]),
        reason: source.name,
      );
    }
  });

  test('the name the person gave also counts as a name', () {
    final e = known('25 20:15', payee: 'MF0042').withDecision(merchant: 'Fern Tea');
    expect(verdicts([found('25 20:15')], [e]), ['same k']);
  });
}
