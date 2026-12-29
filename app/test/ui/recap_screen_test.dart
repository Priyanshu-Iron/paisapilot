import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/capture/recorder.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/demo/clip_player.dart';
import 'package:paisapilot/domain/ai_route.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/media.dart';
import 'package:paisapilot/domain/setup.dart';
import 'package:paisapilot/ui/app.dart';
import 'package:paisapilot/ui/privacy.dart';
import 'package:paisapilot/ui/strings.dart';

import '../ai_doubles.dart';
import '../connected.dart';
import '../multipart.dart';
import '../shared.dart';

final now = DateTime.parse('2026-12-26T21:30:00+05:30');
final clip = MediaFile.tryReadAudio(
  Uint8List.fromList([0, 0, 0, 24, ...latin1.encode('ftypM4A '), ...List.filled(23 * 1024, 0)]),
)!;

class FakeRecorder implements Recorder {
  var allowed = true;
  MediaFile? result = clip;
  final log = <String>[];

  @override
  Future<bool> start() async {
    log.add('start');
    return allowed;
  }

  @override
  Future<MediaFile?> stop() async {
    log.add('stop');
    return result;
  }

  @override
  Future<void> cancel() async => log.add('cancel');
}

class FakePlayer implements ClipPlayer {
  @override
  final ValueNotifier<Object?> playing = ValueNotifier(null);
  final played = <Uint8List>[];

  @override
  Future<void> play(Object clip, Uint8List mp3) async {
    played.add(mp3);
    playing.value = clip;
  }

  @override
  void stop() => playing.value = null;
}

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  late FakeInternet internet;
  late LedgerController controller;
  late FakeRecorder recorder;
  late FakePlayer player;
  var ids = 0;

  Iterable<http.Request> sentTo(String path) => internet.sent.where((r) => r.url.path == path);

  Future<void> start(
    WidgetTester tester, {
    bool on = true,
    AiRoute route = AiRoute.gateway,
    AppLanguage language = AppLanguage.english,
    List<Entry> entries = const [],
  }) async {
    tester.view
      ..physicalSize = const Size(392, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    internet = FakeInternet();
    recorder = FakeRecorder();
    player = FakePlayer();
    controller = LedgerController(
      store: MemoryLedgerStore(
        LedgerData(aiEnabled: on, aiRoute: route, language: language, entries: entries),
      ),
      hints: hints,
      strategies: strategies,
      clock: () => now,
      newId: () => 'e${++ids}',
      assistant: internet.gateway(FakeCodeStore(accessCode)),
      ownKey: internet.ownKey(FakeCodeStore(fakeKey)),
    );
    await controller.load();
    await tester.pumpWidget(
      PaisaPilotApp(
        controller: controller,
        recap: RecapTools(recorder: recorder, player: player),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    final target = find.text(text);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  /// Records for [seconds] and stops, which opens the approval sheet.
  Future<void> record(WidgetTester tester, {int seconds = 7}) async {
    await tap(tester, 'Add by voice');
    await tester.tap(find.text('Start recording'));
    await tester.pump();
    for (var i = 0; i < seconds; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
  }

  const three =
      '{"expenses":[{"amount_inr":20,"what":"chai"},{"amount_inr":60,"what":"auto"},'
      '{"amount_inr":140,"what":"sabzi"}],"unclear":[]}';

  void answer({
    String? output = three,
    String text = 'chai bees, auto saath, sabzi ek sau chalees',
    String? degraded,
    String? language = 'hi-IN',
    http.Response? speech,
  }) => internet.instead = (request) async => switch (request.url.path) {
    '/health' => http.Response('{"status":"ok"}', 200),
    '/v1/tts' =>
      speech ??
          http.Response(
            jsonEncode({
              'format': 'mp3',
              'audio': base64Encode([1, 2, 3]),
            }),
            200,
          ),
    _ => http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'text': text,
          'transcript': text,
          'degraded': degraded,
          'output': output,
          'language_code': language,
          'seconds': 7.1,
        }),
      ),
      200,
    ),
  };

  group('recording', () {
    testWidgets('counts up, and the sheet shows the length and size before anything is sent', (
      tester,
    ) async {
      await start(tester);
      await tap(tester, 'Add by voice');
      expect(recorder.log, isEmpty, reason: 'opening the screen records nothing');
      await tester.tap(find.text('Start recording'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 7));
      expect(find.text('0:07'), findsOneWidget);
      await tester.tap(find.text('Stop'));
      await tester.pumpAndSettle();
      expect(
        find.text('Will send a 7-second recording (23 KB) to Sarvam Dictate once.'),
        findsOneWidget,
      );
      expect(find.text('Read the list back to me'), findsOneWidget);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
        reason: 'it is a second request, so the person turns it on',
      );
      expect(sentTo('/v1/dictate'), isEmpty);
    });

    testWidgets('stops by itself just before 30 seconds', (tester) async {
      await start(tester);
      await tap(tester, 'Add by voice');
      await tester.tap(find.text('Start recording'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 29));
      expect(recorder.log, ['start']);
      await tester.pump(const Duration(milliseconds: 500));
      expect(recorder.log, ['start', 'stop']);
      await tester.pumpAndSettle();
      expect(find.textContaining('30-second recording'), findsOneWidget);
    });

    testWidgets('can be thrown away, and leaving throws it away too', (tester) async {
      await start(tester);
      await tap(tester, 'Add by voice');
      await tester.tap(find.text('Start recording'));
      await tester.pump(const Duration(seconds: 2));
      await tap(tester, 'Discard');
      expect(recorder.log, ['start', 'cancel']);
      expect(find.text('Start recording'), findsOneWidget);
      await tester.tap(find.text('Start recording'));
      await tester.pump(const Duration(seconds: 2));
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(recorder.log, ['start', 'cancel', 'start', 'cancel']);
      expect(internet.sent.where((r) => r.url.path != '/health'), isEmpty);
    });

    testWidgets('going to another app stops it', (tester) async {
      await start(tester);
      await tap(tester, 'Add by voice');
      await tester.tap(find.text('Start recording'));
      await tester.pump(const Duration(seconds: 3));
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      expect(recorder.log, ['start', 'stop']);
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
    });

    testWidgets('not sending keeps it on the screen, to send later or replace', (tester) async {
      await start(tester);
      await record(tester);
      await tap(tester, 'Don’t send');
      expect(find.text('Recorded 7 seconds'), findsOneWidget);
      expect(sentTo('/v1/dictate'), isEmpty);
      answer();
      await tap(tester, 'Check and send');
      await tap(tester, 'Send once');
      expect(sentTo('/v1/dictate'), hasLength(1));
    });

    testWidgets('the sheet leads to the policy, and says in Hindi that it is in English', (
      tester,
    ) async {
      await start(tester, language: AppLanguage.hindi);
      await tap(tester, Strings.hindi.addVoice);
      await tester.tap(find.text('Start recording'));
      await tester.pump(const Duration(seconds: 2));
      await tester.tap(find.text('Stop'));
      await tester.pumpAndSettle();
      expect(find.text(Strings.hindi.inEnglish), findsOneWidget);
      await tester.ensureVisible(find.text('Privacy policy'));
      await tap(tester, 'Privacy policy');
      expect(find.byType(PrivacyScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Send once'), findsOneWidget, reason: 'nothing was answered');
      expect(sentTo('/v1/dictate'), isEmpty);
    });

    testWidgets('without the microphone the person can type', (tester) async {
      await start(tester);
      recorder.allowed = false;
      await tap(tester, 'Add by voice');
      await tap(tester, 'Start recording');
      expect(find.textContaining('can’t use the microphone'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'chai 20, auto 60');
      await tap(tester, 'Find expenses');
      await tap(tester, 'Confirm 2');
      expect(controller.data.entries.map((e) => (e.merchant, e.amountPaise)), [
        ('Chai', 2000),
        ('Auto', 6000),
      ]);
    });

    testWidgets('an empty recording says so', (tester) async {
      await start(tester);
      recorder.result = null;
      await record(tester);
      expect(find.textContaining('Nothing was recorded'), findsOneWidget);
      expect(find.text('Start recording'), findsOneWidget);
    });
  });

  group('the list', () {
    testWidgets('from open to saved, read back once in Hindi if that was turned on', (
      tester,
    ) async {
      await start(tester);
      answer();
      // Add by voice, Start recording, Stop.
      await record(tester);
      await tap(tester, 'Read the list back to me');
      await tap(tester, 'Send once');
      const said = '3 kharche: Chai ₹20, Auto ₹60, Sabzi ₹140. Sahi hai?';
      expect(find.text(said), findsOneWidget);
      expect(partsOf(sentTo('/v1/dictate').single)['file']!.single.bytes, clip.bytes);
      expect(jsonDecode(sentTo('/v1/tts').single.body), {'text': said, 'language_code': 'hi-IN'});
      expect(player.played.single, [1, 2, 3]);
      expect(controller.data.entries, isEmpty);
      await tap(tester, 'Confirm 3');
      expect(controller.data.entries.map((e) => (e.source, e.amountPaise)), [
        (EntrySource.voice, 2000),
        (EntrySource.voice, 6000),
        (EntrySource.voice, 14000),
      ]);
      expect(controller.ledger.summary(Period.week(now)).netPaise, 22000);
      expect(player.playing.value, isNull, reason: 'it stops talking when the list is confirmed');
    });

    testWidgets('is not sent to be read aloud unless the person turns that on', (tester) async {
      await start(tester);
      answer();
      await record(tester);
      await tap(tester, 'Send once');
      expect(sentTo('/v1/tts'), isEmpty);
      expect(find.textContaining('3 kharche:'), findsOneWidget);
    });

    testWidgets('an edit changes the words, and the old recording can’t be played', (tester) async {
      await start(tester);
      answer();
      await record(tester);
      await tap(tester, 'Read the list back to me');
      await tap(tester, 'Send once');
      player.stop();
      await tester.pump();
      expect(find.byTooltip('Play'), findsOneWidget);
      await tap(tester, 'Auto');
      await tester.enterText(find.byType(TextField).first, '80');
      await tap(tester, 'Use this');
      expect(find.text('3 kharche: Chai ₹20, Auto ₹80, Sabzi ₹140. Sahi hai?'), findsOneWidget);
      expect(find.byTooltip('Play'), findsNothing);
      expect(sentTo('/v1/tts'), hasLength(1), reason: 'only one read-back was approved');
    });

    testWidgets('English gets an English read-back, and an unknown language the app’s', (
      tester,
    ) async {
      await start(tester);
      answer(language: 'en-IN');
      await record(tester);
      await tap(tester, 'Send once');
      expect(find.textContaining('3 expenses: Chai ₹20'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());

      await start(tester, language: AppLanguage.hindi);
      answer(language: null);
      await tester.tap(find.text('बोलकर जोड़ें'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start recording'));
      await tester.pump(const Duration(seconds: 2));
      await tester.tap(find.text('Stop'));
      await tester.pumpAndSettle();
      await tap(tester, 'Send once');
      expect(find.textContaining('3 kharche:'), findsOneWidget);
    });

    testWidgets('a failed read-back doesn’t get in the way', (tester) async {
      await start(tester);
      answer(speech: http.Response('{"error":"unavailable"}', 503));
      await record(tester);
      await tap(tester, 'Send once');
      expect(player.played, isEmpty);
      await tap(tester, 'Confirm 3');
      expect(controller.data.entries, hasLength(3));
    });

    testWidgets('what had no price is named and left out', (tester) async {
      await start(tester);
      answer(output: '{"expenses":[{"amount_inr":20,"what":"chai"}],"unclear":["petrol"]}');
      await record(tester);
      await tap(tester, 'Send once');
      expect(find.textContaining('No price for “petrol”'), findsOneWidget);
      await tap(tester, 'Confirm 1');
      expect(controller.data.entries, hasLength(1));
    });

    testWidgets('one that an alert may have caught already waits in Review', (tester) async {
      await start(
        tester,
        entries: [
          Entry(
            id: 'k',
            source: EntrySource.alert,
            at: DateTime.parse('2026-12-26T09:03:00+05:30'),
            merchant: 'Sharma Tea Stall',
            amountPaise: 2000,
            kind: EntryKind.expense,
            status: EntryStatus.settled,
            paymentPlatform: PaymentPlatform.phonePe,
          ),
        ],
      );
      answer();
      await record(tester);
      await tap(tester, 'Send once');
      expect(find.text('May be the same as Sharma Tea Stall, 26 Dec 09:03'), findsOneWidget);
      await tap(tester, 'Confirm 3');
      expect(
        controller.ledger.needsReview.map((r) => r.review),
        contains(ReviewReason.possibleDuplicate),
      );
      expect(controller.ledger.summary(Period.week(now)).netPaise, 22000);
    });
  });

  group('when there is no list', () {
    testWidgets('a degraded answer shows the raw words to correct', (tester) async {
      await start(tester);
      answer(degraded: 'llm_timeout', output: three, text: 'chai bees auto 60');
      await record(tester);
      await tap(tester, 'Send once');
      expect(find.text('Check the words'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'chai bees auto 60'), findsOneWidget);
      expect(sentTo('/v1/tts'), isEmpty);
      await tester.enterText(find.byType(TextField), 'chai 20, auto 60');
      await tap(tester, 'Find expenses');
      await tap(tester, 'Confirm 2');
      expect(controller.data.entries.map((e) => e.source).toSet(), {EntrySource.voice});
    });

    testWidgets('broken JSON does too', (tester) async {
      await start(tester);
      answer(output: '{"expenses":[{"amou', text: 'chai 20');
      await record(tester);
      await tap(tester, 'Send once');
      expect(find.widgetWithText(TextField, 'chai 20'), findsOneWidget);
    });

    testWidgets('silence says nothing was heard', (tester) async {
      await start(tester);
      answer(output: '{"expenses":[],"unclear":[]}', text: '');
      await record(tester);
      await tap(tester, 'Send once');
      expect(find.textContaining('Sarvam didn’t hear any expenses'), findsOneWidget);
    });

    testWidgets('words without a price are asked about', (tester) async {
      await start(tester);
      await tap(tester, 'Add by voice');
      await tap(tester, 'Type it instead');
      await tester.enterText(find.byType(TextField), 'chai');
      await tap(tester, 'Find expenses');
      expect(find.textContaining('No price for “chai”'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('a refusal keeps the recording, to try again', (tester) async {
      await start(tester);
      internet.instead = (request) async => request.url.path == '/health'
          ? http.Response('{"status":"ok"}', 200)
          : http.Response('{"error":"unavailable"}', 503);
      await record(tester);
      await tap(tester, 'Send once');
      expect(find.text('Recorded 7 seconds'), findsOneWidget);
      expect(find.text('Check and send'), findsOneWidget);
    });
  });

  testWidgets('with Sarvam off nothing records, and typing works', (tester) async {
    await start(tester, on: false);
    await tap(tester, 'Add by voice');
    expect(find.text('Start recording'), findsNothing);
    expect(find.textContaining('Sarvam is off'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'chai 20');
    await tap(tester, 'Find expenses');
    await tap(tester, 'Confirm 1');
    expect(controller.data.entries.single.merchant, 'Chai');
    expect(internet.sent, isEmpty);
  });

  testWidgets('with the person’s own key it goes straight to Sarvam', (tester) async {
    await start(tester, route: AiRoute.ownKey);
    internet.instead = (request) async => http.Response(
      jsonEncode(
        request.url.path == '/text-to-speech'
            ? {
                'audios': [
                  base64Encode([9]),
                ],
              }
            : {
                'text': 'Chai 20',
                'transcript': 'Chai 20',
                'language_code': 'en-IN',
                'degraded': null,
                'output': {'text': three, 'degraded': null},
              },
      ),
      200,
    );
    await record(tester);
    expect(find.textContaining('not through PaisaPilot'), findsOneWidget);
    expect(find.textContaining('settings of your Sarvam account'), findsOneWidget);
    await tap(tester, 'Read the list back to me');
    await tap(tester, 'Send once');
    expect(internet.toGateway, isEmpty);
    expect(internet.toSarvam.map((r) => r.url.path), ['/v2/dictate', '/text-to-speech']);
    expect(player.played.single, [9]);
  });

  testWidgets('Today has no voice button where nothing can record', (tester) async {
    await start(tester);
    await tester.pumpWidget(PaisaPilotApp(key: UniqueKey(), controller: controller));
    await tester.pumpAndSettle();
    expect(find.text('Add by voice'), findsNothing);
  });

  testWidgets('an earlier message doesn’t cover Discard', (tester) async {
    await start(tester);
    answer();
    await record(tester);
    await tap(tester, 'Send once');
    await tap(tester, 'Confirm 3');
    expect(find.text('Undo'), findsOneWidget);
    await tap(tester, 'Add by voice');
    await tester.tap(find.text('Start recording'));
    // The timer runs, so the page never settles.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Undo'), findsNothing);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(recorder.log.last, 'cancel');
  });
}
