import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/assistant/connection.dart';
import 'package:paisapilot/capture/shared_intake.dart';
import 'package:paisapilot/capture/waiting_files.dart';
import 'package:paisapilot/domain/calendar.dart';

final png = Uint8List.fromList([...latin1.encode('\x89PNG\r\n\x1a\n'), 1]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final now = DateTime.parse('2026-12-26T21:00:00+05:30');
  late WaitingFiles waiting;
  late SharedIntake intake;
  late List<Object?> shared;
  var ids = 0;

  Map<String, Object?> row({Uint8List? bytes, String? name, DateTime? modified, bool? tooBig}) => {
    'bytes': bytes,
    'name': name,
    'modified': modified?.millisecondsSinceEpoch,
    'tooBig': ?tooBig,
  };

  setUp(() {
    shared = [];
    waiting = WaitingFiles(null, clock: () => now, newId: () => 'f${++ids}');
    intake = SharedIntake(waiting, clock: () => now);
    messenger.setMockMethodCallHandler(SharedIntake.channel, (call) async {
      expect(call.method, 'take');
      final rows = shared;
      shared = [];
      return rows;
    });
  });
  tearDown(() {
    intake.dispose();
    messenger.setMockMethodCallHandler(SharedIntake.channel, null);
  });

  /// Android tells an app that is already open.
  Future<void> arrive(List<Object?> rows) async {
    shared = rows;
    await messenger.handlePlatformMessage(
      SharedIntake.channel.name,
      const StandardMethodCodec().encodeMethodCall(const MethodCall('arrived')),
      (_) {},
    );
    await pumpEventQueue();
  }

  test('a share that opened the app is offered once', () async {
    shared = [row(bytes: png, name: 'a.png')];
    await intake.start();
    expect((waiting.files.length, intake.offered), (1, 1));
    await intake.start();
    expect((waiting.files.length, intake.offered), (1, 1));
  });

  test('a share while the app is open is offered too', () async {
    await intake.start();
    expect(intake.offered, 0);
    await arrive([row(bytes: png), row(bytes: png)]);
    expect((waiting.files.length, intake.offered), (2, 1));
    expect(intake.problem, isNull);
  });

  test('the day comes from the name, then the file, then today', () async {
    await arrive([]);
    await intake.start();
    final day = DateTime.parse('2026-12-20T10:00:00+05:30');
    await arrive([
      row(bytes: png, name: 'Screenshot_20261225-201500.png', modified: now),
      row(bytes: png, name: 'IMG-1.png', modified: day),
      row(bytes: png),
      row(bytes: png, name: 'Screenshot_20991225-201500.png'),
    ]);
    expect(waiting.files.map((f) => IstDay.of(f.takenAt).toString()), [
      '2026-12-25',
      '2026-12-20',
      '2026-12-26',
      '2026-12-26',
    ]);
    expect(waiting.files.map((f) => f.dayKnown), [true, true, false, false]);
  });

  test('a copy that Android dated today proves nothing', () async {
    await intake.start();
    await arrive([row(bytes: png, name: 'IMG-1.png', modified: now)]);
    expect(waiting.files.single.dayKnown, isFalse);
  });

  test('what can’t be read is left out and explained', () async {
    await intake.start();
    for (final (rows, problem) in [
      ([row(bytes: Uint8List.fromList(latin1.encode('GIF89a')))], AiProblem.unsupportedFile),
      ([row()], AiProblem.unsupportedFile),
      ([row(tooBig: true)], AiProblem.tooLarge),
      ([for (var i = 0; i < 11; i++) row(bytes: i < 10 ? png : null)], AiProblem.tooManyPages),
    ]) {
      await waiting.clear();
      await arrive(rows);
      expect(intake.problem, problem);
      expect(waiting.files, hasLength(rows.where((r) => r['bytes'] == png).length));
    }
  });

  test('a phone without the channel, such as an iPhone, stays quiet', () async {
    messenger.setMockMethodCallHandler(SharedIntake.channel, null);
    await intake.start();
    expect(waiting.files, isEmpty);
    expect(intake.offered, 0);
  });
}
