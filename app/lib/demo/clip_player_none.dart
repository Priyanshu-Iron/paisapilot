import 'package:flutter/foundation.dart';

import 'clip_player.dart';

ClipPlayer browserPlayer() => _NoPlayer();

/// Only the browser demo plays recordings.
class _NoPlayer implements ClipPlayer {
  @override
  final playing = ValueNotifier<Object?>(null);
  @override
  Future<void> play(Object clip, Uint8List mp3) => Future.error(UnsupportedError('No player'));
  @override
  void stop() {}
}
