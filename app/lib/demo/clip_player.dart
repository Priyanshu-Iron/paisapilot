import 'package:flutter/foundation.dart';

/// Plays one MP3 at a time. It has no way to record.
abstract class ClipPlayer {
  /// What is playing now, as passed to [play], or null.
  ValueListenable<Object?> get playing;

  /// Stops anything else and starts [mp3]. Throws if it can't be played.
  Future<void> play(Object clip, Uint8List mp3);
  void stop();
}
