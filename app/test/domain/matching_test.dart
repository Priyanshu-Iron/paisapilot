import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/domain/candidate.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/matching.dart';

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
  );
}

/// `new`, `same k`, `maybe k`, `repeat 0`, `maybe repeat 0` or `out`.
List<String> verdicts(List<Candidate> candidates, [List<Entry> ledger = const []]) => [
  for (final (_, match) in matchCandidates(candidates, ledger))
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

    test('no shared word is another payment', () {
      expect(one(found('25', payee: 'Neem Books'), known('25 09:05')), 'new');
    });

    test('store, shop and upi don’t count as a shared word', () {
      for (final word in ['Store', 'Shop', 'UPI', 'Payment', 'The', 'Pvt Ltd']) {
        expect(
          one(found('25', payee: 'Neem $word'), known('25 09:05', payee: 'Gulmohar $word')),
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

  group('what a match adds to the known entry', () {
    test('its source, and only what was missing', () {
      final bank = known('25 09:05', payee: unknownPayee, platform: PaymentPlatform.unknown);
      final both = bank.alsoSeen(
        found('25 09:06', reference: '900000000001', platform: PaymentPlatform.paytm),
      );
      expect((both.merchant, both.reference), ('Fern Tea', '900000000001'));
      expect(both.source, EntrySource.alert);
      expect(both.alsoFrom, {EntrySource.screenshot});
      expect((both.paymentPlatform, both.at), (PaymentPlatform.paytm, bank.at));
      final named = known(
        '25 09:05',
        reference: '900000000002',
      ).alsoSeen(found('25 09:06', payee: 'Neem', paise: 9900, reference: '900000000001'));
      expect((named.merchant, named.reference), ('Fern Tea', '900000000002'));
      expect(named.amountPaise, 2000);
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
}
