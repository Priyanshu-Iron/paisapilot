import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../domain/media.dart';

/// A file that was shared or picked, and hasn't been read. Its name isn't kept.
class WaitingFile {
  const WaitingFile({
    required this.id,
    required this.file,
    required this.takenAt,
    required this.addedAt,
  });

  final String id;
  final MediaFile file;

  /// When the screenshot was made, so that "Yesterday" can be worked out. The same as [addedAt] if
  /// nothing says when.
  final DateTime takenAt;
  final DateTime addedAt;

  /// False if [takenAt] is only a guess.
  bool get dayKnown => takenAt != addedAt;
}

/// Where waiting files are kept between runs. Only this app can open it.
abstract interface class WaitingStore {
  Future<List<WaitingFile>> load();
  Future<void> save(WaitingFile file);
  Future<void> delete(WaitingFile file);
  Future<void> clear();
}

/// Shared and picked files, until they are read or 7 days have passed.
class WaitingFiles extends ChangeNotifier {
  /// Without a store they last until the app closes.
  WaitingFiles(this._store, {required this._clock, required this._newId});

  final WaitingStore? _store;
  final DateTime Function() _clock;
  final String Function() _newId;

  static const lifetime = Duration(days: 7);
  static const most = 20;

  List<WaitingFile> _files = const [];

  /// In the order they were shared.
  List<WaitingFile> get files => _files;

  Future<void> load() async {
    final stored = await _store?.load() ?? _files;
    final now = _clock();
    final kept = <WaitingFile>[];
    for (final file in stored) {
      if (now.difference(file.addedAt) < lifetime) {
        kept.add(file);
      } else {
        await _store?.delete(file);
      }
    }
    _show(kept);
  }

  /// Returns how many there was no room for.
  Future<int> add(List<({MediaFile file, DateTime? takenAt})> shared) async {
    final now = _clock();
    var refused = 0;
    for (final (i, (:file, :takenAt)) in shared.indexed) {
      if (_files.length >= most) {
        refused++;
        continue;
      }
      // Keeps the order they were shared in.
      final addedAt = now.add(Duration(milliseconds: i));
      final waiting = WaitingFile(
        id: _newId(),
        file: file,
        takenAt: takenAt ?? addedAt,
        addedAt: addedAt,
      );
      await _store?.save(waiting);
      _show([..._files, waiting]);
    }
    return refused;
  }

  Future<void> remove(List<WaitingFile> done) async {
    final ids = {for (final file in done) file.id};
    _show([
      for (final file in _files)
        if (!ids.contains(file.id)) file,
    ]);
    for (final file in done) {
      await _store?.delete(file);
    }
  }

  Future<void> clear() async {
    _show(const []);
    await _store?.clear();
  }

  void _show(List<WaitingFile> files) {
    _files = List.unmodifiable(files);
    notifyListeners();
  }
}
