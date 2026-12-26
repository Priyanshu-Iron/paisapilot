import 'dart:typed_data';

import '../app/ledger_controller.dart';
import '../assistant/voice_client.dart';
import '../domain/voice.dart';
import 'clip_player.dart';

/// Exactly what would be sent for one sample or passage. Creating one sends nothing.
final class VoicePreview<C extends VoiceClip> {
  VoicePreview._(this._consent, this.clip) : body = clip.body;
  final Object _consent;
  final C clip;

  /// The complete request body, character for character.
  final String body;
  bool _used = false;
}

/// Voice entry and read-aloud for the browser demo, with bundled content only.
///
/// Saaras and Bulbul need a gateway, the assistant switched on and an approval for each request.
/// The bundled recordings and written versions need none of those.
class VoiceDemo {
  VoiceDemo({
    required this.controller,
    required this.catalog,
    required this.player,
    required this.recording,
    this._client,
  });

  final LedgerController controller;
  final VoiceCatalog catalog;
  final ClipPlayer player;

  /// Reads a bundled recording.
  final Future<Uint8List> Function(VoiceClip clip) recording;

  /// Null when this build has no gateway.
  final VoiceClient? _client;

  bool get inBuild => _client != null;
  bool get isConnected => _client != null && controller.hasAssistant;
  bool get canAsk => _client != null && controller.assistantConsent != null;

  VoicePreview<C>? preview<C extends VoiceClip>(C clip) => switch (controller.assistantConsent) {
    final consent? when _client != null => VoicePreview._(consent, clip),
    _ => null,
  };

  Future<VoiceOutcome<String>> transcribe(VoicePreview<VoiceSample> approved) =>
      _send(approved, (client) => client.transcribe(approved.clip));

  Future<VoiceOutcome<Uint8List>> speak(VoicePreview<VoicePassage> approved) =>
      _send(approved, (client) => client.speak(approved.clip));

  /// Uses up the approval, and drops the answer if consent ended in the meantime.
  Future<VoiceOutcome<T>> _send<T>(
    VoicePreview<VoiceClip> approved,
    Future<VoiceOutcome<T>> Function(VoiceClient client) ask,
  ) async {
    bool current() => identical(approved._consent, controller.assistantConsent);
    final client = _client;
    if (approved._used || client == null || !current()) return VoiceStale<T>();
    approved._used = true;
    final outcome = await ask(client);
    return current() ? outcome : VoiceStale<T>();
  }
}
