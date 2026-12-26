import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import 'clip_player.dart';

ClipPlayer browserPlayer() => _BrowserPlayer();

class _BrowserPlayer implements ClipPlayer {
  final _playing = ValueNotifier<Object?>(null);
  web.HTMLAudioElement? _audio;

  @override
  ValueListenable<Object?> get playing => _playing;

  @override
  Future<void> play(Object clip, Uint8List mp3) async {
    stop();
    final url = web.URL.createObjectURL(
      web.Blob([mp3.toJS].toJS, web.BlobPropertyBag(type: 'audio/mpeg')),
    );
    final audio = web.HTMLAudioElement()..src = url;
    void finished() {
      if (identical(audio, _audio)) stop();
    }

    audio
      ..onended = ((web.Event _) => finished()).toJS
      ..onerror = ((JSAny? _) => finished()).toJS;
    _audio = audio;
    _playing.value = clip;
    try {
      await audio.play().toDart;
    } on Object {
      // Stopping or starting another clip also ends up here, and isn't a failure.
      if (!identical(audio, _audio)) return;
      stop();
      rethrow;
    }
  }

  @override
  void stop() {
    if (_audio case final audio?) {
      _audio = null;
      audio.pause();
      web.URL.revokeObjectURL(audio.src);
    }
    _playing.value = null;
  }
}
