import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/shared_intake.dart';
import 'package:paisapilot/capture/waiting_files.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/ai_route.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/ui/app.dart';
import 'package:paisapilot/ui/entry_screen.dart';
import 'package:paisapilot/ui/strings.dart';
import 'package:paisapilot/ui/widgets.dart';

import '../ai_doubles.dart';
import '../connected.dart';
import '../multipart.dart';
import '../shared.dart';

/// One made-up pixel, and enough after it to show a size.
final pixel = Uint8List.fromList([
  ...base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
  ),
  ...List.filled(120 * 1024, 0),
]);
final csv = Uint8List.fromList(
  utf8.encode(
    'Date,Details,Debit,Credit\n'
    '25/12/2026,NEEM CAFE,80.00,\n'
    '24/12/2026,GULMOHAR BOOKS,420.00,\n'
    '24/12/2026,FERN TEA,not clear,\n',
  ),
);
final pdf = Uint8List.fromList(latin1.encode('%PDF-1.7 made up'));
final lockedPdf = Uint8List.fromList(latin1.encode('%PDF-1.7 trailer <</Encrypt 5 0 R>>'));
final now = DateTime.parse('2026-12-26T21:00:00+05:30');

Map<String, Object?> mark(double confidence, {int file = 1}) => {
  'confidence': confidence,
  'sources': [
    {
      'filename': '$file.png',
      'page_num': 1,
      'bbox_norm': [0.6, 0.4, 0.9, 0.5],
    },
  ],
};

Map<String, Object?> line(String payee, num? amount, {String date = 'Today', String? status}) => {
  'payee_name': payee,
  'amount_inr': amount,
  'direction': 'debit',
  'date': date,
  'time': '09:05',
  'status': status,
};

http.Response answer(List<(Map<String, Object?>, double)> rows, {String? from}) =>
    http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'result': {
            'source': ?from,
            'rows': [for (final (row, _) in rows) row],
          },
          'annotations': {
            'rows': [
              for (final (_, confidence) in rows) {'amount_inr': mark(confidence), 'date': mark(1)},
            ],
          },
          'pages': 1,
        }),
      ),
      200,
    );

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  late FakeInternet internet;
  late LedgerController controller;
  late SharedIntake intake;
  late List<RawFile> picked;
  late List<RawFile> chosen;
  var ids = 0;

  RawFile raw(Uint8List bytes, {String? name}) =>
      (bytes: bytes, name: name, modifiedAt: null, tooBig: false);

  Iterable<http.Request> uploads() => internet.sent.where((r) => r.url.path != '/health');

  Future<void> start(
    WidgetTester tester, {
    bool on = true,
    AiRoute route = AiRoute.gateway,
    List<Entry> entries = const [],
  }) async {
    tester.view
      ..physicalSize = const Size(392, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    internet = FakeInternet();
    picked = [];
    chosen = [];
    final waiting = WaitingFiles(null, clock: () => now, newId: () => 'f${++ids}');
    controller = LedgerController(
      store: MemoryLedgerStore(LedgerData(aiEnabled: on, aiRoute: route, entries: entries)),
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'e${++ids}',
      assistant: internet.gateway(FakeCodeStore(accessCode)),
      ownKey: internet.ownKey(FakeCodeStore(fakeKey)),
      waiting: waiting,
    );
    intake = SharedIntake(
      waiting,
      clock: () => now,
      picker: () async => picked,
      chooser: () async => chosen,
      unlocker: (_, password) async => password == 'FERN0112' ? pdf : null,
    );
    addTearDown(intake.dispose);
    await controller.load();
    await tester.pumpWidget(PaisaPilotApp(controller: controller, intake: intake));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    final target = find.text(text);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> share(WidgetTester tester, List<RawFile> files) async {
    await intake.add(files);
    await tester.pumpAndSettle();
  }

  Future<void> read(
    WidgetTester tester,
    List<(Map<String, Object?>, double)> rows, {
    String? from,
  }) async {
    internet.instead = (request) async => request.url.path == '/health'
        ? http.Response('{"status":"ok"}', 200)
        : answer(rows, from: from);
    // The answers below are lists.
    if (find.text('Payment list').evaluate().isNotEmpty) await tap(tester, 'Payment list');
    await tap(tester, 'Read with Sarvam');
    await tap(tester, 'Send once');
  }

  group('before sending', () {
    testWidgets('a share opens the screen, and the sheet shows each image and its size', (
      tester,
    ) async {
      await start(tester);
      await share(tester, [raw(pixel), raw(pixel), raw(pixel)]);
      expect(find.text('Check before sending'), findsOneWidget);
      await tap(tester, 'Read with Sarvam');
      expect(find.text('Will send 3 images to Sarvam Vision once.'), findsOneWidget);
      final sheet = find.byType(BottomSheet);
      expect(find.descendant(of: sheet, matching: find.byType(Image)), findsNWidgets(3));
      expect(find.descendant(of: sheet, matching: find.text('120 KB')), findsNWidgets(3));
      expect(
        find.textContaining(
          'can’t promise when Sarvam deletes this, or that it won’t be used to train',
        ),
        findsOneWidget,
      );
      expect(uploads(), isEmpty);
    });

    testWidgets('closing the sheet sends nothing and keeps the files', (tester) async {
      await start(tester);
      await share(tester, [raw(pixel)]);
      await tap(tester, 'Read with Sarvam');
      await tap(tester, 'Don’t send');
      expect(uploads(), isEmpty);
      expect(controller.waiting!.files, hasLength(1));
    });

    testWidgets('one image is a receipt, several are a list, and a PDF is a statement', (
      tester,
    ) async {
      for (final (files, kind, said) in [
        ([raw(pixel)], 'receipt', 'Will send 1 image to Sarvam Vision once.'),
        ([raw(pixel), raw(pixel)], 'history', 'Will send 2 images to Sarvam Vision once.'),
        ([raw(pdf)], 'statement', 'Will send 1 PDF to Sarvam Vision once.'),
        ([raw(pixel), raw(pdf)], 'statement', 'Will send 2 files to Sarvam Vision once.'),
      ]) {
        await start(tester);
        await share(tester, files);
        await tap(tester, 'Read with Sarvam');
        expect(find.text(said), findsOneWidget);
        internet.instead = (_) async => http.Response('{"error":"unreadable"}', 502);
        await tap(tester, 'Send once');
        expect(textOf(partsOf(uploads().single)['kind']!.single), kind);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a single image can be marked as a list', (tester) async {
      await start(tester);
      await share(tester, [raw(pixel)]);
      await tap(tester, 'Payment list');
      await read(tester, [(line('Fern Tea', 20), 1)]);
      expect(textOf(partsOf(uploads().single)['kind']!.single), 'history');
    });

    testWidgets('an image can be taken out first', (tester) async {
      await start(tester);
      await share(tester, [raw(pixel), raw(pixel)]);
      await tester.tap(find.byTooltip('Remove').first);
      await tester.pumpAndSettle();
      expect(controller.waiting!.files, hasLength(1));
      expect(find.byTooltip('Remove'), findsOneWidget);
    });

    testWidgets('says when the server is waking up, and asks it nothing about the person', (
      tester,
    ) async {
      await start(tester);
      final awake = Completer<http.Response>();
      internet.instead = (_) => awake.future;
      await intake.add([raw(pixel)]);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('Waking up the server'), findsOneWidget);
      final asked = internet.sent.single;
      expect((asked.method, asked.url.path, asked.body), ('GET', '/health', ''));
      expect(asked.headers, isNot(contains('authorization')));
      awake.complete(http.Response('{"status":"ok"}', 200));
      await tester.pumpAndSettle();
      expect(find.textContaining('Waking up the server'), findsNothing);
    });

    testWidgets('a host that says 502 while it starts is still waking up', (tester) async {
      await start(tester);
      final statuses = [502, 503, 200];
      internet.instead = (_) async => http.Response('starting', statuses.removeAt(0));
      await intake.add([raw(pixel)]);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('Waking up the server'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      expect(find.textContaining('Waking up the server'), findsNothing);
      expect(statuses, isEmpty);
      expect(internet.sent.map((r) => r.url.path).toSet(), {'/health'});
    });

    testWidgets('a host that keeps failing is given up on', (tester) async {
      await start(tester);
      internet.instead = (_) async => http.Response('down', 502);
      await intake.add([raw(pixel)]);
      await tester.pump();
      for (var second = 0; second < 90; second++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(find.textContaining('Waking up the server'), findsNothing);
    });

    testWidgets('offline, the files wait and nothing is asked', (tester) async {
      await start(tester, on: false);
      await share(tester, [raw(pixel)]);
      expect(find.text('Read with Sarvam'), findsNothing);
      expect(find.textContaining('for up to 7 days'), findsOneWidget);
      expect(internet.sent, isEmpty);
      await tap(tester, 'Type it in');
      expect(find.text('New expense'), findsOneWidget);
    });

    testWidgets('the own key route shows the fixed instructions and wakes nothing', (tester) async {
      await start(tester, route: AiRoute.ownKey);
      await share(tester, [raw(pixel)]);
      expect(internet.sent, isEmpty);
      await tap(tester, 'Read with Sarvam');
      expect(find.textContaining('straight from this phone'), findsOneWidget);
      await tap(tester, 'Fixed instructions sent with it');
      expect(find.textContaining('screenshot of an Indian UPI payment receipt'), findsOneWidget);
    });

    testWidgets('says why a file was left out', (tester) async {
      await start(tester);
      await share(tester, [raw(Uint8List.fromList(latin1.encode('GIF89a')))]);
      expect(
        find.text(
          'That kind of file can’t be read. Use a PNG or JPEG image, a PDF, or a CSV or Excel file.',
        ),
        findsOneWidget,
      );
    });
  });

  group('found payments', () {
    testWidgets('nothing is added before Add, and undo removes the whole batch', (tester) async {
      await start(tester);
      await share(tester, [raw(pixel)]);
      await read(tester, [(line('Fern Tea', 20), 1), (line('Neem Books', 140.5), 1)]);
      expect(find.text('2 payments found'), findsOneWidget);
      expect(find.text('₹140.50'), findsOneWidget);
      expect(controller.data.entries, isEmpty);
      await tap(tester, 'Add 2');
      expect(controller.data.entries, hasLength(2));
      expect(find.text('Added 2 payments.'), findsOneWidget);
      await tap(tester, 'Undo');
      expect(controller.data.entries, isEmpty);
    });

    testWidgets('Paid via is asked once for all of them when the screenshot doesn’t say', (
      tester,
    ) async {
      await start(tester);
      await share(tester, [raw(pixel)]);
      await read(tester, [
        (line('Fern Tea', 20), 1),
        (line('Neem Books', 140), 1),
        ({...line('Asha Reed', 50), 'direction': 'credit'}, 1),
      ]);
      expect(find.text('Paid via, for all of these'), findsOneWidget);
      await tap(tester, 'Unknown');
      await tester.tap(find.text('Paytm').hitTestable().last);
      await tester.pumpAndSettle();
      await tap(tester, 'Add 3');
      expect(
        {for (final e in controller.data.entries) e.merchant: e.paidVia},
        {'Fern Tea': 'Paytm', 'Neem Books': 'Paytm', 'Asha Reed': 'Unknown'},
      );
      expect(
        controller.data.entries.map((e) => e.recordedPlatform),
        everyElement(PaymentPlatform.unknown),
        reason: 'the screenshot still didn’t say',
      );
    });

    testWidgets('Paid via is filled in when the screenshot names the app', (tester) async {
      await start(tester);
      await share(tester, [raw(pixel)]);
      await read(tester, [(line('Fern Tea', 20), 1)], from: 'PhonePe');
      expect(find.text('PhonePe'), findsOneWidget);
      await tap(tester, 'Add 1');
      expect(controller.data.entries.single.recordedPlatform, PaymentPlatform.phonePe);
      expect(controller.data.entries.single.userPaidVia, isNull);
    });

    testWidgets('a receipt from another app is paid via that app', (tester) async {
      await start(tester);
      await share(tester, [raw(pixel)]);
      internet.instead = (request) async => request.url.path == '/health'
          ? http.Response('{"status":"ok"}', 200)
          : http.Response.bytes(
              utf8.encode(
                jsonEncode({
                  'result': {...line('Fern Tea', 20), 'app_name': 'Fern Pay', 'status': 'Paid'},
                  'annotations': {'amount_inr': mark(1), 'date': mark(1)},
                  'pages': 1,
                }),
              ),
              200,
            );
      await tap(tester, 'Read with Sarvam');
      await tap(tester, 'Send once');
      expect(find.text('Fern Pay'), findsOneWidget);
      await tap(tester, 'Add 1');
      expect(controller.data.entries.single.paidVia, 'Fern Pay');
      expect(controller.data.entries.single.paymentPlatform, PaymentPlatform.otherUpi);
    });

    testWidgets('Add takes only ticked rows', (tester) async {
      await start(tester);
      await share(tester, [raw(pixel)]);
      await read(tester, [(line('Fern Tea', 20), 1), (line('Neem Books', 140), 1)]);
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      await tap(tester, 'Add 1');
      expect(controller.data.entries.single.merchant, 'Neem Books');
    });

    testWidgets('a weak amount is highlighted, and waits in Review unless it is confirmed', (
      tester,
    ) async {
      await start(tester);
      await share(tester, [raw(pixel)]);
      await read(tester, [(line('Fern Tea', 20), 1), (line('Neem Books', 140), 0.4)]);
      expect(find.text('Not clear. Tap to check it.'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Where this was on the screenshot')), findsOneWidget);
      expect(find.text('1 will wait in Review until you check it.'), findsOneWidget);
      await tap(tester, 'Add 2');
      final states = controller.ledger.all.map((r) => (r.entry.merchant, r.review)).toMap();
      expect(states['Neem Books'], ReviewReason.shakyReading);
      expect(states['Fern Tea'], isNot(ReviewReason.shakyReading));
      expect(controller.ledger.all.map((r) => r.contributionPaise).reduce((a, b) => a + b), 2000);
    });

    testWidgets('correcting a weak amount settles it', (tester) async {
      await start(tester);
      await share(tester, [raw(pixel)]);
      await read(tester, [(line('Neem Books', 140), 0.4)]);
      await tap(tester, 'Neem Books');
      await tester.enterText(find.widgetWithText(TextFormField, 'Amount in rupees'), '149.50');
      await tap(tester, 'Use this');
      expect(find.text('Not clear. Tap to check it.'), findsNothing);
      await tap(tester, 'Add 1');
      expect(controller.ledger.all.single.contributionPaise, 14950);
    });

    testWidgets('a row without an amount can’t be added until it has one', (tester) async {
      await start(tester);
      await share(tester, [raw(pixel)]);
      await read(tester, [(line('Neem Books', null), 0)]);
      expect(find.text('Add an amount'), findsOneWidget);
      expect(find.text('Add 0'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Add 0')).enabled,
        isFalse,
      );
    });

    testWidgets('a failed payment starts unticked', (tester) async {
      await start(tester);
      await share(tester, [raw(pixel)]);
      await read(tester, [
        (line('Fern Tea', 20, status: 'Failed'), 1),
        (line('Neem Books', 140), 1),
      ]);
      expect(find.text('Add 1'), findsOneWidget);
      expect(find.textContaining('Failed'), findsOneWidget);
    });

    testWidgets('the screenshot date can be changed and moves the rows', (tester) async {
      await start(tester);
      await share(tester, [raw(pixel, name: 'Screenshot_20261220-100000.png')]);
      await read(tester, [
        (line('Fern Tea', 20, date: 'Yesterday'), 1),
        (line('Neem Books', 30, date: '2026-12-10'), 1),
      ]);
      expect(find.textContaining('19 Dec'), findsOneWidget);
      await tap(tester, 'Screenshot from 20 Dec');
      await tap(tester, '22');
      await tap(tester, 'OK');
      expect(find.text('Screenshot from 22 Dec'), findsOneWidget);
      await tap(tester, 'Add 2');
      expect(controller.data.entries.map((e) => IstDay.of(e.at).toString()), [
        '2026-12-21',
        '2026-12-10',
      ]);
    });

    testWidgets('a corrected row still moves with its screenshot, unless its day was chosen', (
      tester,
    ) async {
      await start(tester);
      await share(tester, [raw(pixel, name: 'Screenshot_20261220-100000.png')]);
      await read(tester, [
        (line('Fern Tea', 20, date: 'Yesterday'), 1),
        (line('Neem Books', 30, date: 'Yesterday'), 1),
      ]);
      await tap(tester, 'Fern Tea');
      await tester.enterText(find.widgetWithText(TextFormField, 'Amount in rupees'), '25');
      await tap(tester, 'Use this');
      await tap(tester, 'Neem Books');
      await tap(tester, 'Sat, 19 Dec 2026');
      await tap(tester, '17');
      await tap(tester, 'OK');
      await tap(tester, 'Use this');
      await tap(tester, 'Screenshot from 20 Dec');
      await tap(tester, '22');
      await tap(tester, 'OK');
      await tap(tester, 'Add 2');
      expect(controller.data.entries.map((e) => (e.amountPaise, '${IstDay.of(e.at)}')), [
        (2500, '2026-12-21'),
        (3000, '2026-12-17'),
      ]);
    });

    testWidgets('a day that is only a guess says so', (tester) async {
      await start(tester);
      await share(tester, [raw(pixel)]);
      await read(tester, [(line('Fern Tea', 20), 1)]);
      expect(find.textContaining('No date on this screenshot, so we used 26 Dec'), findsOneWidget);
      await tap(tester, 'No date on this screenshot, so we used 26 Dec. Change it');
      await tap(tester, '22');
      await tap(tester, 'OK');
      expect(find.text('Screenshot from 22 Dec'), findsOneWidget);
    });

    testWidgets('another year is always shown', (tester) async {
      await start(tester);
      await share(tester, [raw(pixel)]);
      await read(tester, [
        (line('Fern Tea', 20, date: '2025-12-26'), 1),
        (line('Neem Books', 30, date: '2026-12-26'), 1),
      ]);
      expect(find.textContaining('Fri, 26 Dec 2025'), findsOneWidget);
      expect(find.textContaining('Sat, 26 Dec · '), findsOneWidget);
      await tap(tester, 'Add 2');
      unawaited(
        openEntry(
          tester.element(find.byType(Scaffold).first),
          controller,
          controller.data.entries.first.id,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Fri, 26 Dec 2025'), findsOneWidget);
    });

    testWidgets('nothing found is said plainly', (tester) async {
      await start(tester);
      await share(tester, [raw(pixel)]);
      await read(tester, []);
      expect(find.text('No payments found'), findsOneWidget);
    });

    testWidgets('a failure keeps the files and says what happened', (tester) async {
      await start(tester);
      await share(tester, [raw(pixel)]);
      internet.instead = (_) async => http.Response('{"error":"locked_pdf"}', 422);
      await tap(tester, 'Read with Sarvam');
      await tap(tester, 'Send once');
      expect(find.textContaining('That PDF has a password'), findsOneWidget);
      expect(find.text('Read with Sarvam'), findsOneWidget);
      expect(controller.waiting!.files, hasLength(1));
      // It was sent, and stays sent after the screen is closed.
      expect(find.textContaining('Nothing has been sent'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('1 file waiting'), findsOneWidget);
      expect(find.textContaining('Nothing has been sent'), findsNothing);
    });
  });

  group('payments that are already known', () {
    Entry alert(String merchant) => Entry(
      id: 'k',
      source: EntrySource.alert,
      at: DateTime.parse('2026-12-26T09:03:00+05:30'),
      merchant: merchant,
      amountPaise: 2000,
      kind: EntryKind.expense,
      status: EntryStatus.settled,
      paymentPlatform: PaymentPlatform.phonePe,
    );

    testWidgets('start unticked, and Done adds nothing', (tester) async {
      await start(tester, entries: [alert('Fern Tea')]);
      await share(tester, [raw(pixel)]);
      await read(tester, [(line('Fern Tea', 20), 1)]);
      expect(find.text('Already added, from a payment alert'), findsOneWidget);
      await tap(tester, 'Done');
      expect(controller.data.entries.single.alsoFrom, {EntrySource.screenshot});
    });

    testWidgets('an unclear pair shows the exact message before Sarvam is asked', (tester) async {
      await start(tester, entries: [alert('Neem Books')]);
      await share(tester, [raw(pixel)]);
      await read(tester, [(line('Fern Tea', 20), 1)]);
      expect(find.text('May be the same as Neem Books, 26 Dec 09:03'), findsOneWidget);
      expect(find.text('1 will wait in Review until you check it.'), findsOneWidget);
      internet.sent.clear();
      await tap(tester, 'Ask Sarvam about 1 unclear pair');
      expect(find.textContaining('"payee":"Fern Tea"'), findsOneWidget);
      expect(internet.sent, isEmpty);
      internet.instead = (_) async => http.Response('{"same":[0.95]}', 200);
      await tap(tester, 'Send once');
      expect(internet.sent, hasLength(1));
      expect(find.text('Already added, from a payment alert'), findsOneWidget);
      await tap(tester, 'Done');
      expect(controller.data.entries, hasLength(1));
      await tap(tester, 'Undo');
      expect(controller.data.entries.single.alsoFrom, isEmpty);
    });

    testWidgets('an unsure answer leaves it for Review', (tester) async {
      await start(tester, entries: [alert('Neem Books')]);
      await share(tester, [raw(pixel)]);
      await read(tester, [(line('Fern Tea', 20), 1)]);
      internet.instead = (_) async => http.Response('{"same":[0.89]}', 200);
      await tap(tester, 'Ask Sarvam about 1 unclear pair');
      await tap(tester, 'Send once');
      expect(find.textContaining('Ask Sarvam about'), findsNothing);
      expect(find.textContaining('Sarvam couldn’t tell'), findsOneWidget);
      await tap(tester, 'Add 1');
      expect(controller.ledger.needsReview.first.review, ReviewReason.possibleDuplicate);
    });
  });

  group('Today', () {
    testWidgets('Add from screenshot opens the picker, then the screen', (tester) async {
      await start(tester);
      picked = [raw(pixel)];
      await tap(tester, Strings.english.addScreenshot);
      expect(find.text('Check before sending'), findsOneWidget);
      expect(uploads(), isEmpty);
    });

    testWidgets('a PDF can be chosen, and waits to be approved', (tester) async {
      await start(tester);
      chosen = [raw(pdf)];
      await tap(tester, Strings.english.addFile);
      expect(find.text('Check before sending'), findsOneWidget);
      expect(find.text('Read with Sarvam'), findsOneWidget);
      expect(uploads(), isEmpty);
    });

    testWidgets('waiting files can be found again', (tester) async {
      await start(tester);
      await share(tester, [raw(pixel), raw(pixel)]);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap(tester, '2 files waiting');
      expect(find.text('Check before sending'), findsOneWidget);
    });
  });

  group('a CSV or Excel statement', () {
    testWidgets('is read on the phone and added without Sarvam', (tester) async {
      await start(tester, on: false);
      chosen = [raw(csv, name: 'statement.csv')];
      await tap(tester, Strings.english.addFile);
      expect(find.text('Found payments'), findsOneWidget);
      expect(find.text('2 payments found'), findsOneWidget);
      expect(find.text('Read on this device. The file isn’t sent anywhere.'), findsOneWidget);
      expect(find.text('1 line couldn’t be read for certain, so it was left out.'), findsOneWidget);
      await tap(tester, 'Paid via, for all of these');
      await tester.tap(find.text('PhonePe').last);
      await tester.pumpAndSettle();
      await tap(tester, 'Add 2');
      expect(internet.sent, isEmpty);
      expect(
        controller.data.entries.map(
          (e) => (e.merchant, e.amountPaise, e.source, e.paymentPlatform),
        ),
        unorderedEquals([
          ('Neem Cafe', 8000, EntrySource.statement, PaymentPlatform.phonePe),
          ('Gulmohar Books', 42000, EntrySource.statement, PaymentPlatform.phonePe),
        ]),
      );
      expect(intake.statement, isNull);

      // The same file again finds nothing new.
      await tap(tester, Strings.english.addFile);
      expect(find.text('Already added, from a statement'), findsNWidgets(2));
      await tap(tester, 'Done');
      expect(controller.data.entries, hasLength(2));
    });

    testWidgets('bounded recovery compares the whole statement and writes only the selected gaps', (
      tester,
    ) async {
      await start(tester, on: false);
      final file = raw(
        utf8.encode(
          'Date,Details,Ref No,Debit,Credit\n'
          '27/12/2026,FUTURE CAFE,612345678900,25,\n'
          '26/12/2026,NEEM CAFE,612345678901,20,\n'
          '26/12/2026,NEEM CAFE,612345678902,,10\n'
          '25/12/2026,CREDIT CARD BILL PAYMENT,612345678903,500,\n'
          '25/12/2026,ASHA TEA,612345678906,150,\n'
          '20/12/2026,SAMPLE GARAGE,612345678904,20,\n'
          '19/12/2026,OLD CAFE,612345678905,50,\n',
        ),
      );
      await share(tester, [file]);
      await tap(tester, 'Last 30 days');
      expect(find.textContaining('3 possibly missing'), findsOneWidget);
      await tap(tester, 'Last 7 days');
      expect(find.textContaining('2 possibly missing · 0 matched · 3 to check'), findsOneWidget);
      expect(find.textContaining('Possible gaps'), findsOneWidget);
      expect(controller.data.entries, isEmpty);
      await tap(tester, 'Add 2');
      expect(controller.data.entries, hasLength(2));
      expect(controller.ledger.summary(Period.month(now)).netPaise, 4000);
      await tap(tester, 'Undo');
      expect(controller.data.entries, isEmpty);
      await share(tester, [file]);
      await tap(tester, 'Last 7 days');
      await tap(tester, 'Add 2');
      await share(tester, [file]);
      await tap(tester, 'Last 7 days');
      expect(find.textContaining('0 possibly missing · 2 matched · 3 to check'), findsOneWidget);
      expect(find.textContaining('Already recorded · Statements 2'), findsOneWidget);
      expect(controller.data.entries, hasLength(2));
      expect(internet.sent, isEmpty);
    });

    testWidgets('money back in it can be taken off what was spent', (tester) async {
      await start(tester, on: false);
      await share(tester, [
        raw(
          utf8.encode(
            'Date,Details,Ref No,Debit,Credit\n'
            '25/12/2026,NEEM CAFE,612345678901,80.00,\n'
            '25/12/2026,NEEM CAFE,612345678999,,80.00\n',
          ),
        ),
      ]);
      await tap(tester, 'Add 2');
      int net() => controller.ledger.summary(Period.month(now)).netPaise;
      expect(net(), 8000);

      final back = controller.data.entries.singleWhere((e) => e.kind == EntryKind.income);
      await tap(tester, 'Transactions');
      await tester.tap(find.byWidgetPredicate((w) => w is EntryRow && w.item.entry.id == back.id));
      await tester.pumpAndSettle();
      await tap(tester, 'Refund');
      expect(controller.ledger[back.id]!.state, EntryState.refunded);
      expect(net(), 0);
      await tap(tester, 'Undo');
      expect(net(), 8000);
    });

    testWidgets('that is all in the ledger already is left without a question', (tester) async {
      await start(tester);
      for (var time = 0; time < 2; time++) {
        await share(tester, [raw(csv)]);
        if (time == 0) await tap(tester, 'Add 2');
      }
      expect(find.text('Already added, from a statement'), findsNWidgets(2));
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Leave without adding?'), findsNothing);
      expect(find.text('Found payments'), findsNothing);
      expect(intake.statement, isNull);
    });

    testWidgets('never says that nothing was sent, since a pair can be', (tester) async {
      await start(
        tester,
        entries: [
          Entry(
            id: 'a',
            source: EntrySource.alert,
            at: DateTime.parse('2026-12-25T09:03:00+05:30'),
            merchant: 'Mira Fern',
            amountPaise: 8000,
            kind: EntryKind.expense,
            status: EntryStatus.settled,
            paymentPlatform: PaymentPlatform.phonePe,
          ),
        ],
      );
      await share(tester, [raw(csv)]);
      internet.instead = (_) async => http.Response('{"same":[0.95]}', 200);
      await tap(tester, 'Ask Sarvam about 1 unclear pair');
      await tap(tester, 'Send once');
      expect(uploads(), hasLength(1));
      expect(find.textContaining('Nothing was sent'), findsNothing);
      expect(find.textContaining('Read on this device'), findsOneWidget);
    });

    testWidgets('leaving says the file can be read again, and forgets it', (tester) async {
      await start(tester);
      await share(tester, [raw(csv)]);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.textContaining('uses another request'), findsNothing);
      expect(find.text('You can choose the same file again later.'), findsOneWidget);
      await tap(tester, 'Leave');
      expect(find.text('Found payments'), findsNothing);
      expect(intake.statement, isNull);
    });

    testWidgets('a screenshot shared with it still waits', (tester) async {
      await start(tester);
      await share(tester, [raw(csv), raw(pixel)]);
      expect(find.text('2 payments found'), findsOneWidget);
      await tap(tester, 'Add 2');
      expect(find.text('1 file waiting'), findsOneWidget);
      expect(uploads(), isEmpty);
    });

    testWidgets('with no payments in it says so', (tester) async {
      await start(tester);
      await share(tester, [raw(Uint8List.fromList(utf8.encode('Date,Details,Debit,Credit\n')))]);
      expect(find.text('No payments found'), findsOneWidget);
      expect(find.textContaining('Sarvam didn’t see'), findsNothing);
    });

    testWidgets('that can’t be read says what to do', (tester) async {
      await start(tester);
      await share(tester, [raw(Uint8List.fromList(utf8.encode('Name,Town\n')), name: 'a.csv')]);
      expect(find.textContaining('no column for the day and the amount'), findsOneWidget);
      chosen = [raw(csv)];
      await tap(tester, 'Choose a file');
      expect(find.text('2 payments found'), findsOneWidget);
    });
  });

  group('a statement with a password', () {
    testWidgets('is opened on the phone, and then waits to be approved', (tester) async {
      await start(tester);
      await share(tester, [raw(lockedPdf)]);
      expect(find.text('This statement has a password'), findsOneWidget);
      expect(find.text('Read with Sarvam'), findsNothing);
      expect(find.textContaining('never saved or sent'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'nope');
      await tap(tester, 'Unlock');
      expect(find.text('That password didn’t open it.'), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isTrue);

      await tester.enterText(find.byType(TextField), 'FERN0112');
      await tap(tester, 'Unlock');
      expect(find.text('Check before sending'), findsOneWidget);
      expect(intake.waiting.files.single.file.bytes, pdf);
      expect(uploads(), isEmpty);
    });

    testWidgets('that comes after another one asks under its own title', (tester) async {
      await start(tester);
      await share(tester, [raw(csv), raw(lockedPdf)]);
      expect(find.text('This statement has a password'), findsOneWidget);
      expect(find.text('Found payments'), findsNothing);
      await tap(tester, 'Skip it');
      expect(find.text('Found payments'), findsOneWidget);
      expect(find.text('2 payments found'), findsOneWidget);
    });

    testWidgets('can be skipped', (tester) async {
      await start(tester);
      await share(tester, [raw(lockedPdf), raw(pixel)]);
      await tap(tester, 'Skip it');
      expect(find.text('Check before sending'), findsOneWidget);
      expect(intake.waiting.files, hasLength(1));
    });

    testWidgets('is forgotten when the person leaves', (tester) async {
      await start(tester);
      await share(tester, [raw(lockedPdf)]);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(intake.locked, 0);
      expect(find.text('This statement has a password'), findsNothing);
    });
  });

  testWidgets('a statement that arrives over an answer from Sarvam is shown after it', (
    tester,
  ) async {
    await start(tester);
    await share(tester, [raw(pixel)]);
    await read(tester, [(line('Fern Tea', 20), 1)]);
    await share(tester, [raw(csv)]);
    expect(find.text('1 payment found'), findsOneWidget);
    await tap(tester, 'Add 1');
    expect(find.text('2 payments found'), findsOneWidget);
    await tap(tester, 'Add 2');
    expect(controller.data.entries, hasLength(3));
  });

  testWidgets('money in that may already be there is left out unless it is ticked', (tester) async {
    final received = Entry(
      id: 'k',
      source: EntrySource.alert,
      at: DateTime.parse('2026-12-26T09:03:00+05:30'),
      merchant: 'Someone else',
      amountPaise: 2000,
      kind: EntryKind.income,
      status: EntryStatus.settled,
      paymentPlatform: PaymentPlatform.phonePe,
    );
    await start(tester, entries: [received]);
    await share(tester, [raw(pixel)]);
    await read(tester, [
      ({...line('Fern Tea', 20), 'direction': 'credit'}, 1),
    ]);
    expect(find.textContaining('May be the same as Someone else'), findsOneWidget);
    expect(find.text('Add 0'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Add Fern Tea'));
    await tester.pumpAndSettle();
    expect(find.text('Add 1'), findsOneWidget);
    // Review only asks about spending.
    expect(find.textContaining('will wait in Review'), findsNothing);
  });

  group('an entry that was read or heard', () {
    final s = Strings.english;
    Entry counted(EntrySource source, {bool timeKnown = true}) => Entry(
      id: 'a',
      source: source,
      at: IstDay.of(now).noon,
      timeKnown: timeKnown,
      merchant: 'Neem Books',
      amountPaise: 14000,
      kind: EntryKind.expense,
      status: EntryStatus.settled,
    );
    Future<void> open(WidgetTester tester, Entry entry) async {
      await start(tester, entries: [entry]);
      unawaited(openEntry(tester.element(find.byType(Scaffold).first), controller, 'a'));
      await tester.pumpAndSettle();
    }

    for (final source in [EntrySource.screenshot, EntrySource.statement, EntrySource.voice]) {
      testWidgets('from a ${source.name} can be made a transfer, or removed', (tester) async {
        await open(tester, counted(source));
        await tap(tester, s.changeType);
        await tap(tester, s.sentMoney);
        expect(controller.ledger['a']!.state, EntryState.notSpending);
        await tester.pumpWidget(const SizedBox());
        await open(tester, counted(source));
        await tap(tester, s.shakyRemove);
        expect(controller.data.entries, isEmpty);
        expect(find.text('Undo'), findsOneWidget);
      });
    }

    testWidgets('without a time doesn’t show one', (tester) async {
      await open(tester, counted(EntrySource.screenshot, timeKnown: false));
      expect(find.textContaining('Sat, 26 Dec'), findsOneWidget);
      expect(find.textContaining('12:00'), findsNothing);
    });
  });

  testWidgets('Review asks about an unclear reading, and can count, change or remove it', (
    tester,
  ) async {
    Entry shaky(String id) => Entry(
      id: id,
      source: EntrySource.screenshot,
      at: now,
      merchant: 'Neem Books',
      amountPaise: 14000,
      kind: EntryKind.expense,
      status: EntryStatus.settled,
      needsCheck: true,
    );
    final s = Strings.english;
    for (final (choice, paise) in [(s.shakyRight, 14000), (s.shakyRemove, null)]) {
      await start(tester, entries: [shaky('a')]);
      await tap(tester, 'Check 1 entry');
      await tester.tap(find.text('Neem Books'));
      await tester.pumpAndSettle();
      expect(find.text(s.shakyTitle), findsOneWidget);
      await tap(tester, choice);
      expect(controller.ledger['a']?.contributionPaise, paise);
      await tester.pumpWidget(const SizedBox());
    }
  });
}

extension<K, V> on Iterable<(K, V)> {
  Map<K, V> toMap() => {for (final (key, value) in this) key: value};
}
