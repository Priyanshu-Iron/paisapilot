import '../demo/clip_player.dart';
import '../domain/media.dart';

/// Records one short clip. Nothing is recorded before [start], and nothing is kept after [stop]
/// or [cancel].
abstract interface class Recorder {
  /// Asks for the microphone if needed. False if the person didn't allow it.
  Future<bool> start();

  /// Null if nothing usable was recorded.
  Future<MediaFile?> stop();
  Future<void> cancel();
}

/// What a spoken recap needs from the device.
class RecapTools {
  const RecapTools({required this.recorder, required this.player});
  final Recorder recorder;
  final ClipPlayer player;
}
