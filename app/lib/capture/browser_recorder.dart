import 'package:http/http.dart' as http;
import 'package:record/record.dart';
import 'package:web/web.dart' as web;

import '../domain/media.dart';
import 'recorder.dart';

/// Records in a browser, in memory only. Chrome and Firefox make WebM, and Safari can make M4A.
class BrowserRecorder implements Recorder {
  final _recorder = AudioRecorder();

  @override
  Future<bool> start() async {
    if (!await _recorder.hasPermission()) return false;
    final webm = await _recorder.isEncoderSupported(AudioEncoder.opus);
    await _recorder.start(
      RecordConfig(
        encoder: webm ? AudioEncoder.opus : AudioEncoder.aacLc,
        bitRate: 32000,
        numChannels: 1,
      ),
      // A browser has nowhere to put a file.
      path: '',
    );
    return true;
  }

  @override
  Future<MediaFile?> stop() async {
    final address = await _recorder.stop();
    if (address == null) return null;
    try {
      return MediaFile.tryReadAudio(await http.readBytes(Uri.parse(address)));
    } finally {
      web.URL.revokeObjectURL(address);
    }
  }

  @override
  Future<void> cancel() => _recorder.cancel();
}
