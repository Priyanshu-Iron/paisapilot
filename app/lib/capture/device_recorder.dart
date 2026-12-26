import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:record/record.dart';

import '../domain/media.dart';
import 'recorder.dart';

/// Records on a phone. The recorder can only write to a file, so there is one in the app's own
/// cache until it has been read.
class DeviceRecorder implements Recorder {
  DeviceRecorder(Directory cache) : _file = _fileIn(cache);

  final File _file;
  final _recorder = AudioRecorder();

  static File _fileIn(Directory cache) => File(p.join(cache.path, 'recap.m4a'));

  /// Deletes a recording that was cut off because the app was closed. Call it when the app starts.
  static Future<void> forget(Directory cache) async {
    final file = _fileIn(cache);
    if (await file.exists()) await file.delete();
  }

  @override
  Future<bool> start() async {
    await _delete();
    if (!await _recorder.hasPermission()) return false;
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 32000,
        sampleRate: 16000,
        numChannels: 1,
      ),
      path: _file.path,
    );
    return true;
  }

  @override
  Future<MediaFile?> stop() async {
    try {
      await _recorder.stop();
      return await _file.exists() ? MediaFile.tryReadAudio(await _file.readAsBytes()) : null;
    } finally {
      await _delete();
    }
  }

  @override
  Future<void> cancel() async {
    try {
      await _recorder.cancel();
    } finally {
      await _delete();
    }
  }

  Future<void> _delete() async {
    if (await _file.exists()) await _file.delete();
  }
}
