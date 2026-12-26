import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/assistant/classify_client.dart';
import 'package:paisapilot/assistant/voice_client.dart';
import 'package:paisapilot/demo/clip_player.dart';
import 'package:paisapilot/demo/demo.dart';
import 'package:paisapilot/demo/voice_demo.dart';
import 'package:paisapilot/ui/app.dart';
import 'package:paisapilot/ui/theme.dart' show hindiFont;

import '../connected.dart';
import '../sample_week.dart';
import '../shared.dart';

class FakePlayer implements ClipPlayer {
  final played = <Uint8List>[];
  Object? fails;
  @override
  final ValueNotifier<Object?> playing = ValueNotifier(null);
  @override
  Future<void> play(Object clip, Uint8List mp3) async {
    if (fails case final error?) throw error;
    played.add(mp3);
    playing.value = clip;
  }

  @override
  void stop() => playing.value = null;
}

final saved = Uint8List.fromList([0x49, 0x44, 0x33, 1]);
final fresh = Uint8List.fromList([0xff, 0xf3, 0xc0, 0xc4, 9]);

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  setUpAll(() async {
    final font = File('assets/demo/NotoSansDevanagari-Regular.ttf').readAsBytesSync();
    await (FontLoader(hindiFont)..addFont(Future.value(ByteData.sublistView(font)))).load();
  });
  late List<http.Request> requests;
  late Future<http.Response> Function() reply;
  late FakePlayer player;
  late LedgerController controller;

  http.Response json(Object body, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status);

  Future<void> start(
    WidgetTester tester, {
    bool connected = true,
    bool on = true,
    Size size = const Size(392, 904),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    requests = [];
    player = FakePlayer();
    final assistant = connection(
      MockClient((r) {
        requests.add(r);
        return reply();
      }),
    );
    final demo = Demo.fromJson(canonicalWeek);
    controller = demo.controller(assistant: connected ? assistant : null);
    await controller.load();
    if (on) await controller.setAiEnabled(true);
    await tester.pumpWidget(
      PaisaPilotApp(
        controller: controller,
        voice: VoiceDemo(
          controller: controller,
          catalog: voice,
          player: player,
          recording: (_) async => saved,
          client: connected ? VoiceClient(assistant, catalog: voice) : null,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text, {bool settle = true}) async {
    final target = find.text(text);
    if (target.hitTestable().evaluate().isEmpty) {
      await tester.scrollUntilVisible(target, 150, scrollable: find.byType(Scrollable).last);
      await tester.ensureVisible(target.last);
      await tester.pumpAndSettle();
    }
    await tester.tap(target.hitTestable().last);
    settle ? await tester.pumpAndSettle() : await tester.pump();
  }

  Future<void> openSpoken(WidgetTester tester, String sample) async {
    await tapText(tester, 'Try a spoken expense');
    await tapText(tester, sample);
  }

  Future<void> openAloud(WidgetTester tester, String language) async {
    await tapText(tester, 'Save');
    await tapText(tester, 'Hear how an estimate works');
    await tapText(tester, language);
  }

  Finder onPage(String text) => find.textContaining(text, skipOffstage: false);

  testWidgets('Saaras: preview, approve once, edit the draft, save and undo', (tester) async {
    await start(tester);
    reply = () async => json({'transcript': 'I paid ₹240 at Neem Cafe.'});
    final before = controller.data.entries.length;

    await openSpoken(tester, 'Café, in English');
    expect(requests, isEmpty, reason: 'choosing a sample sends nothing');
    await tapText(tester, 'Ask Saaras to write it down');
    expect(find.text('{"sample":"cafe_english"}'), findsOneWidget);
    expect(find.text(voice.samples.first.words), findsWidgets);
    expect(onPage('computer voice reading a made-up sentence'), findsOneWidget);
    expect(requests, isEmpty, reason: 'a preview sends nothing');

    await tapText(tester, 'Send once');
    expect(requests.single.url.path, '/v1/voice/transcribe');
    expect(requests.single.body, '{"sample":"cafe_english"}');
    expect(onPage('Saaras heard'), findsOneWidget);
    expect(onPage('“I paid ₹240 at Neem Cafe.”'), findsOneWidget);
    expect(onPage('₹240 at Neem Café, Food'), findsOneWidget);
    expect(controller.data.entries, hasLength(before), reason: 'a draft isn’t an entry');

    await tapText(tester, 'Check and edit');
    expect(find.text('Check this expense'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, '240'), '235.50');
    await tapText(tester, 'Save expense');
    expect(controller.data.entries, hasLength(before + 1));
    expect(controller.data.entries.last.amountPaise, 23550);
    expect(controller.data.entries.last.merchant, 'Neem Café');
    expect(requests, hasLength(1), reason: 'editing and saving stay on the device');
    await tapText(tester, 'Undo');
    expect(controller.data.entries, hasLength(before));
  });

  testWidgets('declining sends nothing, and closing the form adds nothing', (tester) async {
    await start(tester);
    final before = controller.data.entries.length;
    await openSpoken(tester, 'Metro, in Hindi');
    await tapText(tester, 'Ask Saaras to write it down');
    await tapText(tester, 'Don’t send');
    expect(requests, isEmpty);
    await tapText(tester, 'Use the written version');
    await tapText(tester, 'Check and edit');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Check this expense'), findsNothing);
    expect(controller.data.entries, hasLength(before));
  });

  testWidgets('a transcript that isn’t a clear expense fills in nothing', (tester) async {
    await start(tester);
    await openSpoken(tester, 'Café, in English');
    for (final heard in ['I paid ₹240 at Blue Lotus.', 'Please water the plants.']) {
      reply = () async => json({'transcript': heard});
      await tapText(tester, requests.isEmpty ? 'Ask Saaras to write it down' : 'Ask again');
      await tapText(tester, 'Send once');
      expect(onPage('“$heard”'), findsOneWidget);
      expect(onPage('There’s no clear expense here'), findsOneWidget);
      expect(find.text('Check and edit', skipOffstage: false), findsNothing);
    }
  });

  testWidgets('without a gateway the written version still fills in the form', (tester) async {
    await start(tester, connected: false, on: false);
    await openSpoken(tester, 'Metro, in Hindi');
    expect(onPage('Sarvam isn’t connected in this version.'), findsOneWidget);
    expect(find.text('Ask Saaras to write it down', skipOffstage: false), findsNothing);
    await tapText(tester, 'Play the recording');
    expect(player.played, [saved]);
    await tapText(tester, 'Use the written version');
    expect(onPage('Not from Sarvam'), findsOneWidget);
    expect(onPage('Saaras heard'), findsNothing);
    await tapText(tester, 'Check and edit');
    expect(find.widgetWithText(TextFormField, 'Gulmohar Metro'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '60'), findsOneWidget);
    expect(requests, isEmpty);
  });

  testWidgets('with the assistant off, neither product can be asked', (tester) async {
    await start(tester, on: false);
    await openSpoken(tester, 'Café, in English');
    expect(onPage('Turn on the Sarvam assistant in Settings'), findsOneWidget);
    expect(find.text('Ask Saaras to write it down', skipOffstage: false), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await openAloud(tester, 'English');
    expect(onPage('Turn on the Sarvam assistant in Settings'), findsOneWidget);
    expect(find.text('Ask Bulbul to read it', skipOffstage: false), findsNothing);
    expect(requests, isEmpty);
  });

  testWidgets('Bulbul: preview, approve once, then play and stop the new reading', (tester) async {
    await start(tester);
    reply = () async => json({'format': 'mp3', 'audio': base64Encode(fresh)});
    await openAloud(tester, 'English');
    await tapText(tester, 'Ask Bulbul to read it');
    expect(find.text('{"passage":"estimate_english"}'), findsOneWidget);
    expect(find.text(voice.passages.first.words), findsWidgets);
    expect(requests, isEmpty);
    await tapText(tester, 'Send once');
    expect(requests.single.url.path, '/v1/voice/speak');
    expect(requests.single.body, '{"passage":"estimate_english"}');
    expect(onPage('New reading from Bulbul'), findsOneWidget);
    expect(player.played, isEmpty, reason: 'nothing plays until asked');

    await tapText(tester, 'Play the new reading');
    expect(player.played, [fresh]);
    await tapText(tester, 'Stop');
    expect(player.playing.value, isNull);
    await tapText(tester, 'Play the saved recording');
    expect(player.played, [fresh, saved]);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(player.playing.value, isNull, reason: 'leaving the page stops it');
  });

  testWidgets('an outage or a bad answer leaves the saved versions working', (tester) async {
    await start(tester);
    await openAloud(tester, 'English');
    final outages = <(Future<http.Response> Function(), AiProblem)>[
      (() async => throw http.ClientException('down'), AiProblem.offline),
      (() async => json({'error': 'credits_exhausted'}, 503), AiProblem.limitReached),
      (() async => json({'format': 'mp3', 'audio': 'PGh0bWw+'}), AiProblem.invalidAnswer),
    ];
    for (final (answer, problem) in outages) {
      reply = answer;
      await tapText(tester, 'Ask Bulbul to read it');
      await tapText(tester, 'Send once');
      expect(onPage(problem.text), findsOneWidget);
      expect(find.text('Play the new reading', skipOffstage: false), findsNothing);
    }
    expect(requests, hasLength(3));
    await tapText(tester, 'Play the saved recording');
    expect(player.played, [saved]);
  });

  testWidgets('a browser that can’t play says so and keeps the words', (tester) async {
    await start(tester, connected: false, on: false);
    player.fails = StateError('blocked');
    await openAloud(tester, 'English');
    await tapText(tester, 'Play the saved recording');
    expect(find.textContaining('This browser couldn’t play it.'), findsOneWidget);
    expect(find.text(voice.passages.first.words), findsOneWidget);
  });

  testWidgets('a late answer is dropped after another choice or a change of consent', (
    tester,
  ) async {
    await start(tester);
    var pending = Completer<http.Response>();
    reply = () => pending.future;
    Future<void> send() async {
      await tapText(tester, 'Ask Saaras to write it down');
      await tapText(tester, 'Send once', settle: false);
      await tester.pump(const Duration(seconds: 1));
    }

    await openSpoken(tester, 'Café, in English');
    await send();
    expect(onPage('Saaras is listening to the sample'), findsOneWidget);
    await tapText(tester, 'Not an expense', settle: false);
    pending.complete(json({'transcript': 'I paid ₹240 at Neem Cafe.'}));
    await tester.pumpAndSettle();
    expect(onPage('Saaras heard'), findsNothing);

    pending = Completer();
    await send();
    await controller.setAiEnabled(false);
    pending.complete(json({'transcript': 'I paid ₹240 at Neem Cafe.'}));
    await tester.pumpAndSettle();
    expect(onPage('Saaras heard'), findsNothing);
    expect(onPage('settings changed, so nothing was used'), findsOneWidget);
  });

  test('an approval works once, and not after the assistant is turned off', () async {
    final sent = <String>[];
    final assistant = connection(
      MockClient((r) async {
        sent.add(r.body);
        return json({'transcript': 'I paid ₹240 at Neem Cafe.'});
      }),
    );
    final controller = Demo.fromJson(canonicalWeek).controller(assistant: assistant);
    await controller.load();
    final demo = VoiceDemo(
      controller: controller,
      catalog: voice,
      player: FakePlayer(),
      recording: (_) async => saved,
      client: VoiceClient(assistant, catalog: voice),
    );
    final sample = voice.samples.first;
    expect(demo.preview(sample), isNull, reason: 'off to begin with');
    await controller.setAiEnabled(true);
    final once = demo.preview(sample)!;
    expect(await demo.transcribe(once), isA<VoiceAnswer<String>>());
    expect(await demo.transcribe(once), isA<VoiceStale<String>>());
    final revoked = demo.preview(sample)!;
    await controller.setAiEnabled(false);
    await controller.setAiEnabled(true);
    expect(await demo.transcribe(revoked), isA<VoiceStale<String>>());
    expect(sent, ['{"sample":"cafe_english"}']);
  });

  testWidgets('both pages are labelled, large enough to tap and readable', (tester) async {
    final semantics = tester.ensureSemantics();
    await start(tester);
    reply = () async => json({'transcript': 'I paid ₹240 at Neem Cafe.'});
    Future<void> meetsGuidelines() async {
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    }

    await openSpoken(tester, 'Metro, in Hindi');
    await meetsGuidelines();
    await tapText(tester, 'Ask Saaras to write it down');
    await meetsGuidelines();
    await tapText(tester, 'Send once');
    expect(
      tester.getSemantics(onPage('Saaras heard').first),
      isSemantics(isLiveRegion: true),
      reason: 'an answer is announced',
    );
    await meetsGuidelines();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await openAloud(tester, 'हिन्दी');
    await meetsGuidelines();
    semantics.dispose();
  });

  for (final size in const [Size(320, 640), Size(1280, 800)]) {
    testWidgets('both pages fit ${size.width.toInt()} wide at 200% text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester, size: size);
      reply = () async => json({'transcript': 'I paid ₹60 in Gulmohar Metro.'});
      await openSpoken(tester, 'Metro, in Hindi');
      await tapText(tester, 'Ask Saaras to write it down');
      await tapText(tester, 'Send once');
      await tapText(tester, 'Check and edit');
      expect(find.text('Check this expense', skipOffstage: false), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await openAloud(tester, 'हिन्दी');
      expect(tester.takeException(), isNull);
    });
  }

  test('the phone app is built without the voice demo or a way to record', () {
    for (final name in ['launch_device.dart', 'ui/device_app.dart']) {
      expect(File('lib/$name').readAsStringSync().toLowerCase(), isNot(contains('voice')));
    }
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final folder in ['voice', 'demo']) {
      expect(pubspec, contains('- path: assets/$folder/\n      platforms: [web]\n'));
    }
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, isNot(contains('RECORD_AUDIO')));
    final code = {
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        f.path: f.readAsStringSync(),
    };
    // Only the live web page can choose files or record in a browser, and nothing else can reach it.
    const live = 'lib/launch_live.dart';
    for (final only in ['browser_files.dart', 'browser_recorder.dart', 'launch_live.dart']) {
      expect([
        for (final MapEntry(key: path, value: text) in code.entries)
          if (text.contains("$only'")) path,
      ], only == 'launch_live.dart' ? isEmpty : [live]);
    }
    code.remove('lib/capture/browser_files.dart');
    for (final way in ['getUserMedia', 'MediaRecorder', 'HTMLInputElement', 'FilePicker']) {
      expect(code.values.join(), isNot(contains(way)));
    }
  });
}
