/// How approved messages reach Sarvam while the assistant is on.
enum AiRoute {
  /// Through the PaisaPilot gateway, with a free trial or an access code.
  gateway,

  /// Straight from this phone, with the person's own Sarvam key.
  ownKey,
}
