import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../domain/voice.dart';
import 'gateway.dart';

sealed class VoiceOutcome<T> {
  const VoiceOutcome();
}

/// What Saaras heard or Bulbul read. Nothing in the ledger has changed.
class VoiceAnswer<T> extends VoiceOutcome<T> {
  const VoiceAnswer(this.value);
  final T value;
}

class VoiceFailed<T> extends VoiceOutcome<T> {
  const VoiceFailed(this.problem);
  final AiProblem problem;
}

/// The assistant was turned off or the ledger was erased while the answer was on its way.
class VoiceStale<T> extends VoiceOutcome<T> {
  const VoiceStale();
}

/// Asks Sarvam, through the gateway, to transcribe a sample or read a passage.
///
/// Only a code is sent. There is no way to pass it a recording or text.
class VoiceClient {
  VoiceClient(
    Uri gateway,
    http.Client client, {
    required this._catalog,
    this.timeout = const Duration(seconds: 35),
  }) : _gateway = Gateway(gateway, client);

  final Gateway _gateway;
  final VoiceCatalog _catalog;
  final Duration timeout;

  static const _maxAudioBytes = 2000000;

  Future<VoiceOutcome<String>> transcribe(VoiceSample sample) => _gateway.post(
    '/v1/voice/transcribe',
    sample.body,
    timeout: timeout,
    read: (answer) => switch (answer) {
      {'transcript': final String text} when answer.length == 1 && _catalog.isTranscript(text) =>
        VoiceAnswer(text),
      _ => null,
    },
    failed: VoiceFailed.new,
  );

  Future<VoiceOutcome<Uint8List>> speak(VoicePassage passage) => _gateway.post(
    '/v1/voice/speak',
    passage.body,
    timeout: timeout,
    read: (answer) => switch (answer) {
      {'format': 'mp3', 'audio': final String audio} when answer.length == 2 => switch (_mp3(
        audio,
      )) {
        final bytes? => VoiceAnswer(bytes),
        null => null,
      },
      _ => null,
    },
    failed: VoiceFailed.new,
  );

  static Uint8List? _mp3(String audio) {
    if (audio.length > _maxAudioBytes * 4 ~/ 3 + 4) return null;
    final Uint8List bytes;
    try {
      bytes = base64Decode(audio);
    } on FormatException {
      return null;
    }
    if (bytes.length < 4) return null;
    final tagged = bytes[0] == 0x49 && bytes[1] == 0x44 && bytes[2] == 0x33;
    final frame = bytes[0] == 0xff && bytes[1] & 0xe6 == 0xe2;
    return tagged || frame ? bytes : null;
  }
}
