import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/recorder.dart';
import 'package:paisapilot/capture/shared_intake.dart';
import 'package:paisapilot/demo/missed_page.dart';
import 'package:paisapilot/demo/samples.dart';
import 'package:paisapilot/domain/entry.dart';

import '../ai_doubles.dart';
import '../connected.dart';
import '../shared.dart';
import 'recap_screen_test.dart' show FakePlayer, FakeRecorder;

/// The page for judges, with a gateway behind it and without one.
void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  final now = DateTime.parse('2026-12-26T21:00:00+05:30');
  late Samples samples;
  late FakeInternet internet;
  late MissedPayments page;
  late FakePlayer player;
  late FakePlayer spoken;
  late List<RawFile> chosen;
  late Completer<http.Response> health;
  Map<String, Object?>? prepared;
  late bool opened;
  late bool refuseReading;

  LedgerController ledger() => page.controller;
  Iterable<String> sent() => internet.sent.map((r) => r.url.path).where((p) => p != '/health');
  Entry? entry(String merchant) =>
      ledger().data.entries.where((e) => e.merchant == merchant).firstOrNull;

  http.Response json(Object body, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status);

  Future<void> open(
    WidgetTester tester, {
    bool live = true,
    bool awake = true,
    bool samplesOpen = false,
    Size size = const Size(392, 3000),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async => samples = await Samples.load(rootBundle));
    internet = FakeInternet();
    health = Completer();
    opened = samplesOpen;
    if (awake) health.complete(json({'status': 'ok', if (opened) 'samples': 'open'}));
    prepared = null;
    refuseReading = false;
    internet.instead = (request) async => switch (request.url.path) {
      '/health' => await health.future,
      '/v1/status' => json({'assistant': 'ready'}),
      '/v1/extract' || '/v1/samples/extract' when prepared != null => json(prepared!),
      '/v1/samples/dictate' when prepared != null => json(prepared!),
      '/v1/dictate' => json({
        'text': 'chai bees, auto saath',
        'output': '{"expenses":[{"amount_inr":20,"what":"chai"},{"amount_inr":60,"what":"auto"}],"unclear":[]}',
        'degraded': null,
        'language_code': 'hi-IN',
      }),
      '/v1/tts' || '/v1/samples/tts' when !refuseReading => json({
        'format': 'mp3',
        'audio': base64Encode([1, 2, 3]),
      }),
      _ => json({'error': 'budget_reached'}, 429),
    };
    player = FakePlayer();
    spoken = FakePlayer();
    chosen = [];
    page = MissedPayments(
      samples: samples,
      hints: hints,
      strategies: strategies,
      now: () => now,
      player: player,
      live: live
          ? (
              assistant: internet.gateway(FakeCodeStore()),
              recap: RecapTools(recorder: FakeRecorder(), player: spoken),
              choose: () async => chosen,
            )
          : null,
    );
    addTearDown(page.dispose);
    await tester.pumpWidget(MissedApp(page));
    await tester.pump();
    if (awake) await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Finder inCard(String title, String button) => find.descendant(
    of: find.ancestor(of: find.text(title), matching: find.byType(SampleCard)),
    matching: find.text(button),
  );

  Future<void> connect(WidgetTester tester) async {
    await tap(tester, find.text('I have a code'));
    await tester.enterText(find.byType(TextField), accessCode);
    await tap(tester, find.text('Check and connect'));
  }

  Map<String, Object?> asAnswer(int index) => {
    'result': samples.images[index].saved.result,
    'annotations': samples.images[index].saved.annotations,
    'pages': samples.images[index].saved.pages,
  };

  testWidgets('there is no free trial here, because the app’s are few and a reload loses one', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('I have a code'), findsOneWidget);
    expect(find.textContaining('trial'), findsNothing);
  });

  testWidgets('a sample goes from the page to a saved entry, live', (tester) async {
    await open(tester);
    await connect(tester);
    prepared = asAnswer(0);
    await tap(tester, inCard('A receipt', 'Read it live'));
    await tap(tester, find.text('Read with Sarvam'));
    expect(sent(), ['/v1/status'], reason: 'Nothing goes to Sarvam before it is approved.');
    await tap(tester, find.text('Send once'));
    expect(sent(), ['/v1/status', '/v1/extract']);
    expect(find.text('Saved example, not live'), findsNothing);
    await tap(tester, find.text('Add 1'));

    expect(entry('Marigold Pharmacy')!.amountPaise, 11200);
    expect(find.text('Marigold Pharmacy'), findsOneWidget);
    expect(find.text('Screenshots'), findsWidgets);
  });

  testWidgets('a saved example says so, and sends nothing', (tester) async {
    await open(tester);
    await tap(tester, inCard('A payment list', 'Saved example'));
    expect(find.text('Saved example, not live'), findsOneWidget);
    expect(find.text('Already added, from a payment alert'), findsOneWidget);
    expect(find.text('On another screenshot too'), findsOneWidget);
    await tap(tester, find.textContaining(RegExp(r'^Add \d')));

    expect(entry('Banyan Basket')!.amountPaise, 30800);
    expect(entry('Neem Books'), isNull);
    expect(sent(), isEmpty);
    expect(
      find.textContaining(RegExp(r'^Check \d')),
      findsOneWidget,
      reason: 'R K Traders waits in Review.',
    );
  });

  testWidgets('spoken words become entries and are read back', (tester) async {
    await open(tester);
    await connect(tester);
    await tap(tester, find.text('Say what you spent'));
    await tester.tap(find.text('Start recording'));
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Read the list back to me'));
    await tap(tester, find.text('Send once'));
    expect(spoken.played, hasLength(1));
    await tap(tester, find.text('Confirm 2'));

    expect(ledger().data.entries.where((e) => e.source == EntrySource.voice), hasLength(2));
  });

  testWidgets('a saved recording can be played and added', (tester) async {
    await open(tester, live: false);
    final card = find.ancestor(of: find.text('Metro, in Hindi'), matching: find.byType(SampleCard));
    await tap(tester, find.descendant(of: card, matching: find.byTooltip('Play')));
    expect(player.played.single, samples.recordings.first.mp3);
    await tap(tester, inCard('Metro, in Hindi', 'Saved example'));
    expect(find.text('Saved example, not live'), findsOneWidget);
    expect(find.textContaining('मेट्रो'), findsOneWidget);
    // The ledger has a metro payment of the same amount from an alert that day.
    expect(find.text('Metro, Gulmohar Metro'), findsOneWidget);
    expect(find.textContaining('May be the same as Gulmohar Metro'), findsOneWidget);
  });

  testWidgets('the page wakes the server and says that it takes a while', (tester) async {
    await open(tester, awake: false);
    const waking = 'Waking up the server (up to a minute)';
    expect(internet.sent.single.url.path, '/health');
    expect(internet.sent.single.headers.keys, isNot(contains('authorization')));
    expect(find.text(waking), findsOneWidget);
    health.complete(json({'status': 'ok'}));
    await tester.pumpAndSettle();
    expect(find.text(waking), findsNothing);
    expect(find.text('The server is awake.'), findsOneWidget);
  });

  testWidgets('a server that doesn’t answer leaves the saved examples', (tester) async {
    await open(tester, awake: false);
    health.completeError(http.ClientException('down'));
    await tester.pumpAndSettle();
    expect(find.textContaining('The server didn’t answer.'), findsOneWidget);
    health = Completer()..complete(json({'status': 'ok'}));
    await tap(tester, find.text('Try again'));
    expect(find.text('The server is awake.'), findsOneWidget);
  });

  testWidgets('a spent budget offers the saved example', (tester) async {
    await open(tester);
    await connect(tester);
    await tap(tester, inCard('A receipt', 'Read it live'));
    await tap(tester, find.text('Read with Sarvam'));
    await tap(tester, find.text('Send once'));
    expect(find.textContaining('Nothing has been sent'), findsNothing, reason: 'It has.');
    await tap(tester, find.text('See the saved example instead'));
    expect(find.textContaining('Nothing was sent'), findsNothing);
    expect(find.text('Saved example, not live'), findsOneWidget);
    await tap(tester, find.text('Add 1'));
    expect(entry('Marigold Pharmacy'), isNotNull);
    expect(find.byType(SampleCard), findsWidgets, reason: 'Back on the page.');
  });

  testWidgets('each screenshot’s day can be told apart', (tester) async {
    await open(tester);
    await connect(tester);
    prepared = asAnswer(1);
    await tap(tester, inCard('A payment list', 'Read it live'));
    await tap(tester, find.text('Read with Sarvam'));
    await tap(tester, find.text('Send once'));
    expect(find.text('Screenshot 1 from 26 Dec'), findsOneWidget);
    expect(find.text('Screenshot 2 from 26 Dec'), findsOneWidget);
  });

  testWidgets('chosen and dropped images open the same check', (tester) async {
    await open(tester);
    await connect(tester);
    final image = samples.images[0].files.single.bytes;
    chosen = [(bytes: image, name: 'made-up.png', modifiedAt: null, tooBig: false)];
    await tap(tester, find.text('Choose images'));
    expect(find.text('Check before sending'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await page.drop(chosen);
    await tester.pumpAndSettle();
    expect(find.text('Check before sending'), findsOneWidget);
    expect(sent(), ['/v1/status']);
    // What was left behind before isn't added to the new ones.
    expect(find.byTooltip('Remove'), findsOneWidget);
  });

  testWidgets('a drop before connecting keeps nothing', (tester) async {
    await open(tester);
    final image = samples.images[0].files.single.bytes;
    await page.drop([(bytes: image, name: 'made-up.png', modifiedAt: null, tooBig: false)]);
    await tester.pumpAndSettle();
    expect(find.text('Connect first, then drop it again.'), findsOneWidget);
    expect(page.waiting.files, isEmpty);
    expect(sent(), isEmpty);
  });

  testWidgets('without a server there are only saved examples', (tester) async {
    await open(tester, live: false);
    expect(find.text('Read it live'), findsNothing);
    expect(find.text('Say what you spent'), findsNothing);
    expect(find.text('Choose images'), findsNothing);
    expect(find.textContaining('server'), findsNothing);
    expect(internet.sent, isEmpty);
    expect(find.text('Saved example'), findsNWidgets(5));
  });

  group('without a code, while the samples are open,', () {
    http.Request last() => internet.sent.last;

    Map<String, Object?> heard(int index) => {
      'text': samples.recordings[index].saved.text,
      'output': samples.recordings[index].saved.output,
      'degraded': null,
      'language_code': samples.recordings[index].saved.language,
    };

    testWidgets('an image goes from the page to a saved entry, live', (tester) async {
      await open(tester, samplesOpen: true);
      expect(find.textContaining('work live without a code'), findsOneWidget);
      expect(
        find.widgetWithText(FilledButton, 'I have a code'),
        findsNothing,
        reason: 'The samples are what to try first.',
      );
      prepared = asAnswer(0);
      await tap(tester, inCard('A receipt', 'Read it live'));
      expect(sent(), isEmpty, reason: 'Nothing goes before it is approved.');
      expect(find.text('{"sample":"receipt"}'), findsOneWidget, reason: 'All that would leave.');
      expect(find.textContaining('No code goes with it'), findsOneWidget);
      expect(
        find.textContaining(
          'can’t promise when Sarvam deletes this, or that it won’t be used to train',
        ),
        findsOneWidget,
      );
      await tap(tester, find.text('Send once'));

      expect(sent(), ['/v1/samples/extract']);
      expect(last().body, '{"sample":"receipt"}');
      expect(last().headers.keys, isNot(contains('authorization')));
      expect(find.text('Saved example, not live'), findsNothing);
      expect(find.textContaining('Read live by Sarvam'), findsOneWidget);
      await tap(tester, find.text('Add 1'));
      expect(entry('Marigold Pharmacy')!.amountPaise, 11200);
      expect(entry('Marigold Pharmacy')!.source, EntrySource.screenshot);
    });

    testWidgets('a payment list is compared with the ledger', (tester) async {
      await open(tester, samplesOpen: true);
      prepared = asAnswer(1);
      await tap(tester, inCard('A payment list', 'Read it live'));
      await tap(tester, find.text('Send once'));
      expect(find.text('Already added, from a payment alert'), findsOneWidget);
      expect(find.text('On another screenshot too'), findsOneWidget);
      expect(find.textContaining('Ask Sarvam about'), findsNothing, reason: 'Prism needs a code.');
    });

    for (final (index, title, said) in [
      (0, 'Metro, in Hindi', '1 kharcha: Metro, Gulmohar Metro ₹60. Sahi hai?'),
      (1, 'Café, in English', '1 expense: Café, Neem Café ₹240. Is that right?'),
    ]) {
      testWidgets('“$title” is written down and read back', (tester) async {
        await open(tester, samplesOpen: true);
        prepared = heard(index);
        await tap(tester, inCard(title, 'Write it down live'));
        expect(sent(), isEmpty);
        expect(find.textContaining('Bulbul'), findsOneWidget, reason: 'It approves that too.');
        await tap(tester, find.text('Send once'));

        final code = samples.recordings[index].code;
        expect(sent(), ['/v1/samples/dictate', '/v1/samples/tts']);
        expect(internet.sent[1].body, '{"sample":"$code"}');
        // The gateway's tests accept exactly this sentence.
        expect(jsonDecode(utf8.decode(last().bodyBytes)), {
          'sample': code,
          'text': said,
          'language_code': index == 0 ? 'hi-IN' : 'en-IN',
        });
        expect(spoken.played, hasLength(1));
        expect(find.text(said), findsOneWidget);
        await tap(tester, find.text('Confirm 1'));
        expect(ledger().data.entries.last.source, EntrySource.voice);
      });
    }

    testWidgets('a list the gateway won’t say is still on the screen', (tester) async {
      await open(tester, samplesOpen: true);
      prepared = heard(1);
      refuseReading = true;
      await tap(tester, inCard('Café, in English', 'Write it down live'));
      await tap(tester, find.text('Send once'));
      expect(spoken.played, isEmpty);
      expect(find.byTooltip('Play'), findsNothing);
      expect(find.text('Confirm 1'), findsOneWidget);
    });

    testWidgets('a spent budget says so and offers the saved example', (tester) async {
      await open(tester, samplesOpen: true);
      final usual = internet.instead!;
      internet.instead = (request) async => request.url.path == '/v1/samples/extract'
          ? json({'error': 'samples_used'}, 429)
          : usual(request);
      await tap(tester, inCard('A receipt', 'Read it live'));
      await tap(tester, find.text('Send once'));
      expect(find.textContaining('live budget'), findsOneWidget);
      await tap(tester, find.text('See the saved example instead'));
      expect(find.text('Saved example, not live'), findsOneWidget);
      await tap(tester, find.text('Add 1'));
      expect(find.byType(SampleCard), findsWidgets, reason: 'Back on the page.');
    });

    testWidgets('nothing found is said, not shown as an empty list', (tester) async {
      await open(tester, samplesOpen: true);
      prepared = {'text': '', 'output': '{"expenses":[],"unclear":[]}', 'degraded': null};
      await tap(tester, inCard('Metro, in Hindi', 'Write it down live'));
      await tap(tester, find.text('Send once'));
      expect(find.textContaining('didn’t find a payment'), findsOneWidget);
      expect(find.text('See the saved example instead'), findsOneWidget);
      expect(sent(), ['/v1/samples/dictate']);
    });

    testWidgets('saying no sends nothing', (tester) async {
      await open(tester, samplesOpen: true);
      await tap(tester, inCard('A receipt', 'Read it live'));
      await tap(tester, find.text('Don’t send'));
      expect(sent(), isEmpty);
      expect(find.byType(SampleCard), findsWidgets);
    });

    testWidgets('someone’s own image or voice still needs one', (tester) async {
      await open(tester, samplesOpen: true);
      Finder button(String label) =>
          find.ancestor(of: find.text(label), matching: find.bySubtype<ButtonStyleButton>());
      for (final label in ['Choose images', 'Say what you spent']) {
        expect(tester.widget<ButtonStyleButton>(button(label)).enabled, isFalse, reason: label);
      }
    });

    testWidgets('a code is used for the images once there is one', (tester) async {
      await open(tester, samplesOpen: true);
      await connect(tester);
      prepared = asAnswer(0);
      await tap(tester, inCard('A receipt', 'Read it live'));
      await tap(tester, find.text('Read with Sarvam'));
      await tap(tester, find.text('Send once'));
      expect(sent(), ['/v1/status', '/v1/extract']);
    });
  });

  testWidgets('while the samples are closed, only a code makes them live', (tester) async {
    await open(tester);
    await tester.ensureVisible(find.text('A receipt'));
    expect(find.text('Write it down live'), findsNothing);
    final live = find.ancestor(
      of: inCard('A receipt', 'Read it live'),
      matching: find.bySubtype<ButtonStyleButton>(),
    );
    expect(tester.widget<ButtonStyleButton>(live).enabled, isFalse);
    expect(find.textContaining('without a code'), findsNothing);
  });

  testWidgets('a wide window puts the ledger beside the samples', (tester) async {
    await open(tester, size: const Size(1280, 900));
    final samplesAt = tester.getRect(find.text('Screenshots'));
    final ledgerAt = tester.getRect(find.text('Made-up ledger'));
    expect(ledgerAt.left, greaterThan(samplesAt.right));
    expect(tester.takeException(), isNull);
  });
}
