import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/assistant/connection.dart';
import 'package:paisapilot/capture/shared_intake.dart';
import 'package:paisapilot/capture/waiting_files.dart';
import 'package:paisapilot/domain/calendar.dart';

final csv = Uint8List.fromList(
  utf8.encode(
    'Date,Details,Debit,Credit\n25/12/2026,NEEM CAFE,80.00,\n25/12/2026,ASHA REED,,500.00\n',
  ),
);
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

  group('a CSV or Excel statement', () {
    test('is read here and never joins the files that can be sent', () async {
      await intake.start();
      await arrive([row(bytes: csv, name: 'statement.csv')]);
      expect(waiting.files, isEmpty);
      expect((intake.problem, intake.offered), (null, 1));
      expect(intake.statement!.payments.map((c) => (c.payee, c.amountPaise)), [
        ('Neem Cafe', 8000),
        ('Asha Reed', 50000),
      ]);
    });

    test('is known by what is in it, whatever it is called', () async {
      await intake.start();
      await arrive([
        row(bytes: File('test/fixtures/statement.xlsx').readAsBytesSync(), name: 'download'),
        row(bytes: csv),
        row(bytes: png),
      ]);
      expect(intake.statement!.payments.map((c) => c.page).toSet(), {0, 1});
      expect(waiting.files, hasLength(1));
      expect(intake.problem, isNull);
    });

    test('a second file is added to the first until both are let go', () async {
      await intake.start();
      await arrive([row(bytes: csv)]);
      final first = intake.statement!.payments;
      await arrive([row(bytes: csv)]);
      final both = intake.statement!.payments;
      expect(both.take(2), first);
      expect(both.map((c) => c.page), [0, 0, 1, 1]);
      intake.forget();
      expect(intake.statement, isNull);
    });

    test('without a day and an amount it is explained', () async {
      await intake.start();
      final words = Uint8List.fromList(utf8.encode('Name,Town\nAsha,Pune\n'));
      final old = Uint8List.fromList([0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1]);
      for (final (bytes, name, problem) in [
        (words, 'people.CSV', AiProblem.noTable),
        (words, 'people.xlsx', AiProblem.noTable),
        (words, 'letter.docx', AiProblem.unsupportedFile),
        (old, 'statement.xls', AiProblem.oldExcel),
      ]) {
        await arrive([row(bytes: bytes, name: name)]);
        expect((intake.problem, intake.statement), (problem, null), reason: name);
      }
    });
  });

  group('a file with a password', () {
    final lockedPdf = Uint8List.fromList(latin1.encode('%PDF-1.7 trailer <</Encrypt 5 0 R>>'));
    final lockedExcel = File('test/fixtures/statement_locked.xlsx').readAsBytesSync();
    final openPdf = Uint8List.fromList(latin1.encode('%PDF-1.7 made up'));
    late List<String> tried;

    void start({Future<Uint8List?> Function(Uint8List, String)? unlock}) {
      tried = [];
      intake.dispose();
      intake = SharedIntake(
        waiting,
        clock: () => now,
        unlocker:
            unlock ??
            (bytes, password) async {
              tried.add(password);
              if (password != 'FERN0112') return null;
              return bytes == lockedPdf ? openPdf : csv;
            },
      );
    }

    RawFile raw(Uint8List bytes, [String? name]) =>
        (bytes: bytes, name: name, modifiedAt: null, tooBig: false);

    test('waits for it, and is neither read nor queued', () async {
      start();
      await intake.add([raw(lockedPdf), raw(lockedExcel), raw(png)]);
      expect((intake.locked, intake.problem, intake.offered), (2, null, 1));
      expect(waiting.files, hasLength(1));
      expect(intake.statement, isNull);
    });

    test('a wrong password changes nothing, and the right one opens them all', () async {
      start();
      await intake.add([raw(lockedPdf, 'Statement_20261225.pdf'), raw(lockedExcel)]);
      expect(await intake.unlock('nope'), isFalse);
      expect(intake.locked, 2);
      expect(await intake.unlock('FERN0112'), isTrue);
      expect(intake.locked, 0);
      expect(waiting.files.single.file.bytes, openPdf);
      expect(IstDay.of(waiting.files.single.takenAt).toString(), '2026-12-25');
      expect(intake.statement!.payments, hasLength(2));
    });

    test('files with different passwords are opened one after the other', () async {
      start(
        unlock: (bytes, password) async => switch (password) {
          'ONE' when bytes == lockedPdf => openPdf,
          'TWO' when bytes == lockedExcel => csv,
          _ => null,
        },
      );
      await intake.add([raw(lockedPdf), raw(lockedExcel)]);
      expect(await intake.unlock('ONE'), isTrue);
      expect((intake.locked, waiting.files.length), (1, 1));
      expect(await intake.unlock('TWO'), isTrue);
      expect((intake.locked, intake.statement?.payments.length), (0, 2));
    });

    test('a PDF that opens without one is left as it is', () async {
      start(unlock: (bytes, password) async => password.isEmpty ? openPdf : null);
      await intake.add([raw(lockedPdf)]);
      expect(intake.locked, 0);
      expect(waiting.files.single.file.bytes, lockedPdf);
    });

    test('where it can’t be opened here, the person is told what to do', () async {
      start(unlock: (_, password) => throw PlatformException(code: 'cannot_unlock'));
      await intake.add([raw(lockedPdf), raw(lockedExcel)]);
      // Sarvam says so itself if it can't read one.
      expect(waiting.files.single.file.bytes, lockedPdf);
      expect(intake.locked, 1);
      expect(await intake.unlock('FERN0112'), isFalse);
      expect((intake.locked, intake.problem), (0, AiProblem.oldExcel));
    });

    test('without a way to unlock, as in a browser, nothing waits', () async {
      await intake.add([raw(lockedPdf), raw(lockedExcel)]);
      expect(intake.locked, 0);
      expect(waiting.files, hasLength(1));
      expect(intake.problem, AiProblem.oldExcel);
    });

    test('leaving while it is being opened stops that, and nothing comes back later', () async {
      final opening = Completer<void>();
      start(
        unlock: (bytes, password) async {
          if (password.isEmpty) return null;
          await opening.future;
          return bytes == lockedPdf ? openPdf : csv;
        },
      );
      await intake.add([raw(lockedPdf), raw(lockedExcel)]);
      final unlocking = intake.unlock('FERN0112');
      intake.forget();
      opening.complete();
      expect(await unlocking, isFalse);
      expect((intake.locked, intake.statement, waiting.files.length), (0, null, 0));
    });

    test('one that arrives while another is being opened waits too', () async {
      final opening = Completer<void>();
      start(
        unlock: (bytes, password) async {
          if (password.isEmpty) return null;
          await opening.future;
          return csv;
        },
      );
      await intake.add([raw(lockedExcel)]);
      final unlocking = intake.unlock('FERN0112');
      await intake.add([raw(lockedPdf)]);
      opening.complete();
      expect(await unlocking, isTrue);
      expect(intake.locked, 1);
    });

    test('it can be skipped', () async {
      start();
      await intake.add([raw(lockedPdf)]);
      intake.skipLocked();
      expect(intake.locked, 0);
    });

    test('Android is given the file and the password, and nobody else', () async {
      MethodCall? sent;
      messenger.setMockMethodCallHandler(SharedIntake.channel, (call) async {
        sent = call;
        return openPdf;
      });
      expect(await unlockOnAndroid(lockedPdf, 'FERN0112'), openPdf);
      expect(sent!.method, 'unlock');
      expect(sent!.arguments, {'bytes': lockedPdf, 'password': 'FERN0112'});
    });
  });

  test('a chosen file arrives like a shared one', () async {
    intake.dispose();
    intake = SharedIntake(
      waiting,
      clock: () => now,
      chooser: () async => [(bytes: csv, name: 'a.csv', modifiedAt: null, tooBig: false)],
    );
    expect((intake.canChoose, intake.canPick), (true, false));
    await intake.choose();
    expect(intake.statement!.payments, hasLength(2));
  });

  test(
    'on Android the phone’s own file list is opened, and the files come by the channel',
    () async {
      final calls = <String>[];
      messenger.setMockMethodCallHandler(SharedIntake.channel, (call) async {
        calls.add(call.method);
        return null;
      });
      expect(await chooseOnAndroid(), isEmpty);
      expect(calls, ['choose']);
    },
  );
}
