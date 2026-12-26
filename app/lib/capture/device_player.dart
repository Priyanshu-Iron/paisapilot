import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../demo/clip_player.dart';

/// Plays read-backs on a phone.
class DevicePlayer implements ClipPlayer {
  final _playing = ValueNotifier<Object?>(null);
  AudioPlayer? _player;

  @override
  ValueListenable<Object?> get playing => _playing;

  @override
  Future<void> play(Object clip, Uint8List mp3) async {
    final player = _player ??= AudioPlayer()..onPlayerComplete.listen((_) => _playing.value = null);
    await player.stop();
    _playing.value = clip;
    try {
      await player.play(BytesSource(mp3, mimeType: 'audio/mpeg'));
    } on Object {
      if (_playing.value == clip) _playing.value = null;
      rethrow;
    }
  }

  @override
  void stop() {
    unawaited(_player?.stop());
    _playing.value = null;
  }
}
