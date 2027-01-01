import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/main_sms_lab.dart' as lab;
import 'package:paisapilot/sms_lab/session.dart';

import '../shared.dart';

void main() {
  final start = DateTime.utc(2027, 1, 12, 8);
  var now = start;
  late SmsSession session;
  const paid = '₹160 spent on your credit card XX4321 at Sample Cafe';
  const ref = '. Ref 820000000001';
  const returned = 'Refund of ₹160 from Sample Cafe credited to your credit card XX4321';
  SampleSms sms(String text, {DateTime? at, Issuer issuer = Issuer.card}) =>
      (sender: issuer.header, at: at ?? now, body: () => text);
  void follow() =>
      session.approve(issuers: Issuer.values.toSet(), history: History.off, future: true);
  setUp(() {
    now = start;
    session = SmsSession(() => now, hints);
  });

  test('all Android manifest variants remain free of SMS permissions and receivers', () {
    final manifests = Directory('android/app/src')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('AndroidManifest.xml'))
        .toList();
    expect(manifests.length, greaterThanOrEqualTo(4));
    for (final file in manifests) {
      expect(
        file.readAsStringSync(),
        isNot(matches(RegExp('SMS|RECEIVE_MMS|WAP_PUSH'))),
        reason: file.path,
      );
    }
  });

  test('issuer and consent checks precede reading, including paused and stale events', () {
    String reject() => throw StateError('read outside consent');
    SampleSms blocked(String sender) => (sender: sender, at: now, body: reject);
    session.receive(blocked('LABCARD'));
    session.approve(issuers: {Issuer.card}, history: History.off, future: true);
    for (final sender in ['LABBANK', 'LABCARDX', '+910000000000', '']) {
      session.receive(blocked(sender));
    }
    session.pause();
    final old = blocked('LABCARD');
    session.receive(old);
    now = now.add(const Duration(minutes: 3));
    session.resume();
    session.receive(old);
    session.receive(sms(paid));
    expect(session.preview().all.single.contributionPaise, 16000);
    session.revoke();
    session.receive(blocked('LABCARD'));
    expect(session.preview().all, isEmpty);
    expect(session.issuers, isEmpty);
    expect(session.following, isFalse);
  });

  test('history is a one-time half-open interval and cannot enable future alerts', () {
    final from = now.subtract(const Duration(days: 7));
    String reject() => throw StateError('unexpected body read');
    session.approve(
      issuers: {Issuer.card},
      history: History.week,
      future: false,
      samples: [
        (sender: 'LABCARD', at: from.subtract(const Duration(seconds: 1)), body: reject),
        (sender: 'LABBANK', at: from, body: reject),
        (sender: 'LABCARD', at: now, body: reject),
        sms('$paid$ref', at: from),
      ],
    );
    session.receive((sender: 'LABCARD', at: now, body: reject));
    final e = session.preview().all.single.entry;
    expect(e.at, from);
    expect(session.reporter(e.id), Issuer.card);
    expect((e.instrument, e.actualApp, e.alertSource), (PaymentInstrument.card, null, null));
    expect(e.reference, '820000000001');
    expect(jsonEncode(e.toJson()), isNot(matches(RegExp('4321|LABCARD|spent on|XX'))));
  });

  test('drop codes, conversations, limits, offers, failed and unconfirmed payments', () {
    follow();
    for (final text in [
      'Your OTP is 654321. $paid',
      '$paid. Never share this code',
      'Are you free?',
      'I paid ₹160 at Sample Cafe',
      '₹160 voucher received',
      'Payment pending for ₹160',
      'Your limit is ₹160',
      'Card bill due ₹160',
      '$paid failed',
      '$paid. Offer',
      '₹160 spent on your credit card XX4321 at Sample Cafe XX1234',
      '$paid. Ref 1234567890123456',
      '$paid. Ref 765432. OTP 432165',
    ]) {
      session.receive(sms(text));
    }
    expect(session.preview().all, isEmpty);
  });

  test('bank debit, income and both sides of a card bill stay distinct', () {
    follow();
    for (final text in [
      '₹20 debited from a/c XX9876 to Sample Bike Service Centre',
      '₹140 credited to your account XX9876 by Sample Ltd',
      '₹160 debited from a/c XX9876 towards credit card bill',
      'Payment of ₹160 received towards your credit card XX4321',
    ]) {
      session.receive(sms(text, issuer: text.startsWith('Payment') ? Issuer.card : Issuer.bank));
    }
    final ledger = session.preview();
    expect(ledger.all.map((r) => r.entry.kind), [
      EntryKind.expense,
      EntryKind.income,
      EntryKind.transfer,
      EntryKind.transfer,
    ]);
    expect(ledger.needsReview, isEmpty);
    expect(ledger.summary(Period.month(now)).netPaise, 2000);
    expect(directionOf(ledger.all.last.entry), PaymentDirection.incoming);
    expect(
      jsonEncode(ledger.all.map((r) => r.entry.toJson()).toList()),
      isNot(matches(RegExp('9876|4321|XX|debited|credited'))),
    );
  });

  test('a card purchase reported three ways, its refund and a repurchase count once', () {
    follow();
    session.receive(sms('$paid$ref'));
    session.receive(sms('$paid$ref'));
    final alert = AlertParser(
      allowedSources: AlertParser.sources,
      newId: () => 'alert',
    ).parse(source: AlertParser.bankApps.keys.first, text: '$paid$ref', receivedAt: now)!;
    final statement = Entry(
      id: 'statement',
      source: EntrySource.statement,
      at: now,
      merchant: 'Sample Cafe',
      amountPaise: 16000,
      kind: EntryKind.expense,
      status: EntryStatus.settled,
      direction: PaymentDirection.outgoing,
      reference: '00820000000001',
    );
    now = now.add(const Duration(minutes: 1));
    session.receive(sms('$returned$ref'));
    now = now.add(const Duration(minutes: 1));
    session.receive(sms('$paid. Ref 820000000002'));
    final ledger = session.preview([alert, statement]);
    expect(ledger.needsReview, isEmpty);
    expect(ledger.all.where((r) => r.state == EntryState.merged), hasLength(3));
    final summary = ledger.summary(Period.month(now));
    expect((summary.grossPaise, summary.refundPaise, summary.netPaise), (32000, 16000, 16000));
  });

  test('conflicting amount and uncertain repeats are held in either arrival order', () {
    follow();
    session.receive(sms('$paid$ref'));
    for (final source in [EntrySource.alert, EntrySource.statement]) {
      for (final offset in [-1, 1]) {
        for (final conflict in [true, false]) {
          final other = Entry(
            id: 'other',
            source: source,
            at: now.add(Duration(minutes: offset)),
            merchant: 'Different Name',
            amountPaise: conflict ? 15500 : 16000,
            kind: EntryKind.expense,
            status: EntryStatus.settled,
            direction: PaymentDirection.outgoing,
            reference: conflict ? '820000000001' : null,
            userCategory: Category.food,
          );
          final ledger = session.preview([other]);
          expect(ledger.needsReview.map((r) => r.review), [
            conflict ? ReviewReason.conflictingDetails : ReviewReason.possibleDuplicate,
          ]);
          expect(ledger.summary(Period.month(now)).netPaise, conflict ? 0 : 16000);
        }
      }
    }
  });

  test('a day-only statement never double-counts a timed message', () {
    follow();
    session.receive(sms(paid));
    final statement = Entry(
      id: 'statement',
      source: EntrySource.statement,
      at: IstDay.of(now).noon,
      timeKnown: false,
      merchant: 'Sample Cafe',
      amountPaise: 16000,
      kind: EntryKind.expense,
      status: EntryStatus.settled,
      direction: PaymentDirection.outgoing,
    );
    final ledger = session.preview([statement]);
    expect(ledger.needsReview.single.review, ReviewReason.possibleDuplicate);
    expect(ledger.summary(Period.month(now)).netPaise, 16000);
  });

  testWidgets('opt in separately, pause, resume, revoke and start again with both off', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(392, 1500)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    if (lab.enabled) {
      await tester.runAsync(lab.main);
      await tester.pumpAndSettle();
    } else {
      await expectLater(lab.main(), throwsUnsupportedError);
      await tester.pumpWidget(MaterialApp(home: lab.SmsLab(hints)));
    }
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    await tap('Not now');
    await tap('Review options');
    await tap('Sample Card');
    await tap('7 days');
    await tap('Future alerts');
    await tap('Start preview');
    expect(find.text('Sample Cafe'), findsOneWidget);
    expect(find.text('Sample Bike Service Centre'), findsNothing);
    await tap('Pause');
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    await tap('Resume');
    await tap('Simulate new payments');
    expect(find.text('Sample Cinema'), findsOneWidget);
    await tap('Revoke and clear');
    expect(find.text('Sample Cinema'), findsNothing);
    await tap('Sample Bank');
    await tap('30 days');
    await tap('Start preview');
    expect(find.text('Sample Bike Service Centre'), findsOneWidget);
    expect(find.text('Import complete'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(MaterialApp(home: lab.SmsLab(hints)));
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isFalse);
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Off')).selected, isTrue);
    expect(find.text('Sample Bike Service Centre'), findsNothing);
  });
}
