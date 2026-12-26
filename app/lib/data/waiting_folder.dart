import 'dart:io';

import 'package:path/path.dart' as p;

import '../capture/waiting_files.dart';
import '../domain/media.dart';

/// Waiting files in the app's private storage. A name holds only two times and an ID.
class WaitingFolder implements WaitingStore {
  WaitingFolder(this._folder);
  final Directory _folder;

  static final _ours = RegExp(r'^(\d{1,15})-(\d{1,15})-([a-z0-9]{1,64})\.(png|jpg|pdf)$');

  File _file(WaitingFile f) => File(
    p.join(
      _folder.path,
      '${f.addedAt.millisecondsSinceEpoch}-${f.takenAt.millisecondsSinceEpoch}-${f.id}'
      '.${f.file.kind.name}',
    ),
  );

  @override
  Future<List<WaitingFile>> load() async {
    if (!await _folder.exists()) return const [];
    final found = <WaitingFile>[];
    await for (final item in _folder.list()) {
      final name = _ours.firstMatch(p.basename(item.path));
      final file = item is File && name != null
          ? MediaFile.tryRead(await item.readAsBytes())
          : null;
      if (name == null || file == null) {
        await item.delete(recursive: true);
        continue;
      }
      DateTime time(int group) =>
          DateTime.fromMillisecondsSinceEpoch(int.parse(name[group]!), isUtc: true);
      found.add(WaitingFile(id: name[3]!, file: file, takenAt: time(2), addedAt: time(1)));
    }
    return found..sort((a, b) => a.addedAt.compareTo(b.addedAt));
  }

  @override
  Future<void> save(WaitingFile file) async {
    await _folder.create(recursive: true);
    await _file(file).writeAsBytes(file.file.bytes, flush: true);
  }

  @override
  Future<void> delete(WaitingFile file) async {
    final stored = _file(file);
    if (await stored.exists()) await stored.delete();
  }

  @override
  Future<void> clear() async {
    if (await _folder.exists()) await _folder.delete(recursive: true);
  }
}
