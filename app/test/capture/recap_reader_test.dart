import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/capture/recap_reader.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';

void main() {
  final now = DateTime.parse('2026-12-26T21:30:00+05:30');

  Recap read(String? output) => readRecap(output, now: now, batch: 'b');
  Recap items(List<Map<String, Object?>> expenses, [List<Object?> unclear = const []]) =>
      read(jsonEncode({'expenses': expenses, 'unclear': unclear}));
  Map<String, Object?> item(Object? amount, String? what, {Object? when, String? by, String? to}) =>
      {'amount_inr': amount, 'what': what, 'payee': to, 'when': when, 'paid_by': by};
  List<(String, int?)> pairs(Recap r) => [for (final c in r.candidates) (c.payee, c.amountPaise)];

  test('three expenses, in the speaker’s words', () {
    final r = items([item(20, 'chai'), item(60, 'auto'), item(140.5, 'sabzi')]);
    expect(pairs(r), [('Chai', 2000), ('Auto', 6000), ('Sabzi', 14050)]);
    expect(r.failed, isFalse);
    final c = r.candidates.first;
    expect((c.source, c.direction), (EntrySource.voice, PaymentDirection.outgoing));
    expect((c.timeKnown, c.shaky, c.batch), (false, false, 'b'));
    expect(IstDay.of(c.at).toString(), '2026-12-26');
  });

  test('two teas are two expenses', () {
    expect(items([item(10, 'chai'), item(10, 'chai')]).candidates, hasLength(2));
  });

  test('the shop is kept beside what was bought', () {
    expect(items([item(20, 'chai', to: 'Sharma')]).candidates.single.payee, 'Chai, Sharma');
    expect(items([item(20, 'Sharma', to: 'sharma')]).candidates.single.payee, 'Sharma');
    expect(items([item(20, null, to: 'Sharma')]).candidates.single.payee, 'Sharma');
  });

  test('JSON is found in a code fence and with prose around it', () {
    const json = '{"expenses":[{"amount_inr":20,"what":"chai"}],"unclear":[]}';
    for (final output in [
      '```json\n$json\n```',
      'Here you go: $json Hope that helps!',
      ' $json\n',
    ]) {
      expect(pairs(read(output)), [('Chai', 2000)], reason: output);
    }
  });

  test('cut-off, empty, missing or other JSON has failed, and gives no expenses', () {
    for (final output in [
      null,
      '',
      'chai 20',
      '{"expenses":[{"amount_inr":20,"what":"ch',
      '[1,2]',
      '{"items":[]}',
      '{"expenses":"none"}',
    ]) {
      final r = read(output);
      expect((r.failed, r.candidates.length), (true, 0), reason: '$output');
    }
  });

  test('an empty list hasn’t failed', () {
    final r = items([]);
    expect(r.failed, isFalse);
    expect(r.candidates, isEmpty);
  });

  test('an amount written as text is read only if it’s clearly one', () {
    expect(pairs(items([item('₹20', 'chai')])), [('Chai', 2000)]);
    for (final amount in ['twenty', '20-30', null, -20, 0, 1e9, 20.123, true]) {
      final r = items([item(amount, 'chai')]);
      expect(r.candidates, isEmpty, reason: '$amount');
      expect(r.unclear, ['chai'], reason: '$amount');
    }
  });

  test('what Sarvam couldn’t make out is passed on', () {
    expect(items([item(20, 'chai')], ['petrol', 3, '  ']).unclear, ['petrol']);
  });

  test('yesterday and dates count back from now, and an unknown day needs a check', () {
    String day(Object? when) =>
        IstDay.of(items([item(20, 'chai', when: when)]).candidates.single.at).toString();
    expect(day('yesterday'), '2026-12-25');
    expect(day('2026-12-20'), '2026-12-20');
    expect(day('Friday'), '2026-12-25');
    expect(day('aaj subah'), '2026-12-26');
    expect(day('kal raat'), '2026-12-25');
    expect(day('parson'), '2026-12-24');
    expect(day(null), '2026-12-26');
    for (final when in ['last month', '2027-01-05']) {
      expect(day(when), '2026-12-26');
      expect(items([item(20, 'chai', when: when)]).candidates.single.shaky, isTrue, reason: when);
    }
    expect(items([item(20, 'chai', when: 'today')]).candidates.single.shaky, isFalse);
  });

  test('cash and card are kept, and UPI doesn’t name an app', () {
    PaymentPlatform by(String? how) =>
        items([item(20, 'chai', by: how)]).candidates.single.platform;
    expect(by('cash'), PaymentPlatform.cash);
    expect(by('card'), PaymentPlatform.card);
    expect(by('upi'), PaymentPlatform.unknown);
    expect(by(null), PaymentPlatform.unknown);
  });

  test('Hindi stays as it was said', () {
    expect(pairs(items([item(20, 'चाय')])), [('चाय', 2000)]);
  });

  test('something without a name is still an amount', () {
    expect(pairs(items([item(20, null)])), [(unknownPayee, 2000)]);
  });

  group('typed or corrected words', () {
    List<(String, int?)> typed(String text) => pairs(readTyped(text, now: now, batch: 'b'));

    test('give one expense for each amount', () {
      expect(typed('chai 20, auto ₹60, sabzi 140.50'), [
        ('Chai', 2000),
        ('Auto', 6000),
        ('Sabzi', 14050),
      ]);
      expect(typed('chai 20 aur auto 60 rupaye'), [('Chai', 2000), ('Auto', 6000)]);
      expect(typed('चाय ₹२० और ऑटो ₹६०'), [('चाय', 2000), ('ऑटो', 6000)]);
      expect(typed('চা ₹২০, বাস ১৫.৫০'), [('চা', 2000), ('বাস', 1550)]);
      expect(amountIn('₹২৫০.০০'), 25000);
      expect(typed('tea 1,240 and bus 15'), [('Tea', 124000), ('Bus', 1500)]);
      expect(typed('20 chai\n60 auto'), [('Chai', 2000), ('Auto', 6000)]);
    });

    test('need no second check once the person has confirmed the list', () {
      expect(readTyped('chai 20', now: now, batch: 'b').candidates.single.shaky, isFalse);
    });

    test('a part with no amount or two is left for the person', () {
      final r = readTyped('chai 20, petrol, 2 samosa 30', now: now, batch: 'b');
      expect(pairs(r), [('Chai', 2000)]);
      expect(r.unclear, ['petrol', '2 samosa 30']);
      expect(readTyped(' ', now: now, batch: 'b').candidates, isEmpty);
    });
  });

  group('the read-back', () {
    test('names every expense and asks', () {
      final r = items([item(20, 'chai'), item(60, 'auto'), item(140, 'sabzi')]);
      expect(readBackOf(r.candidates, hindi: true), (
        text: '3 kharche: Chai ₹20, Auto ₹60, Sabzi ₹140. Sahi hai?',
        language: 'hi-IN',
      ));
      expect(readBackOf(r.candidates.take(1).toList(), hindi: false), (
        text: '1 expense: Chai ₹20. Is that right?',
        language: 'en-IN',
      ));
    });

    test('stays within what Sarvam accepts', () {
      final many = items([for (var i = 0; i < 40; i++) item(20, 'a rather long name for tea $i')]);
      final said = readBackOf(many.candidates, hindi: false).text;
      expect(said.length, lessThanOrEqualTo(500));
      expect(said, startsWith('40 expenses: '));
      expect(said, matches(r', and \d+ more\. Is that right\?$'));
    });
  });
}
