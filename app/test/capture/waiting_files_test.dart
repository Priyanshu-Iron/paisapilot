import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/capture/waiting_files.dart';
import 'package:paisapilot/data/waiting_folder.dart';
import 'package:paisapilot/domain/media.dart';

MediaFile image(int last) =>
    MediaFile.tryRead(Uint8List.fromList([...latin1.encode('\x89PNG\r\n\x1a\n'), last]))!;

void main() {
  late Directory root;
  late DateTime now;
  var ids = 0;
  final taken = DateTime.utc(2026, 12, 25, 6, 30);

  setUp(() {
    root = Directory.systemTemp.createTempSync('waiting');
    now = DateTime.utc(2026, 12, 26, 12);
  });
  tearDown(() => root.deleteSync(recursive: true));

  Directory folder() => Directory('${root.path}/waiting');
  Future<WaitingFiles> open() async {
    final waiting = WaitingFiles(
      WaitingFolder(folder()),
      clock: () => now,
      newId: () => 'id${++ids}',
    );
    await waiting.load();
    return waiting;
  }

  test('kept offline, with the day it was made and without its name', () async {
    final before = await open();
    expect(
      await before.add([(file: image(1), takenAt: taken), (file: image(2), takenAt: taken)]),
      0,
    );
    final after = await open();
    expect(after.files.map((f) => f.file.bytes.last), [1, 2], reason: 'in the order shared');
    expect(after.files.first.takenAt, taken);
    expect(after.files.first.file.kind, MediaKind.png);
    for (final file in folder().listSync()) {
      expect(file.uri.pathSegments.last, matches(r'^\d+-\d+-id\d+\.png$'));
    }
  });

  test('remembers that a day was only a guess', () async {
    final before = await open();
    await before.add([(file: image(1), takenAt: null), (file: image(2), takenAt: taken)]);
    final after = await open();
    expect(after.files.map((f) => f.dayKnown), [false, true]);
    expect(after.files.first.takenAt, now);
  });

  test('deleted after reading', () async {
    final waiting = await open();
    await waiting.add([(file: image(1), takenAt: taken), (file: image(2), takenAt: taken)]);
    await waiting.remove([waiting.files.first]);
    expect(waiting.files.single.file.bytes.last, 2);
    expect(folder().listSync(), hasLength(1));
  });

  test('deleted after 7 days', () async {
    final waiting = await open();
    await waiting.add([(file: image(1), takenAt: taken)]);
    now = now.add(const Duration(days: 7, seconds: -1));
    expect((await open()).files, hasLength(1));
    now = now.add(const Duration(seconds: 1));
    expect((await open()).files, isEmpty);
    expect(folder().listSync(), isEmpty);
  });

  test('erase everything empties it', () async {
    final waiting = await open();
    await waiting.add([(file: image(1), takenAt: taken)]);
    await waiting.clear();
    expect(waiting.files, isEmpty);
    expect(folder().existsSync(), isFalse);
    // Nothing was ever kept.
    await waiting.clear();
  });

  test('keeps at most 20 and says how many it turned away', () async {
    final waiting = await open();
    final many = [for (var i = 0; i < 22; i++) (file: image(i), takenAt: taken)];
    expect(await waiting.add(many), 2);
    expect(waiting.files, hasLength(20));
  });

  test('a file that isn’t ours or can’t be read is thrown away', () async {
    folder().createSync();
    File('${folder().path}/Receipt Asha.png').writeAsBytesSync([1, 2]);
    File('${folder().path}/1766730000000-1766730000000-x.png').writeAsBytesSync([1, 2]);
    expect((await open()).files, isEmpty);
    expect(folder().listSync(), isEmpty);
  });

  test('without a folder it lasts until the app closes', () async {
    final waiting = WaitingFiles(null, clock: () => now, newId: () => 'id${++ids}');
    await waiting.load();
    await waiting.add([(file: image(1), takenAt: taken)]);
    expect(waiting.files, hasLength(1));
    await waiting.clear();
    expect(waiting.files, isEmpty);
  });
}
