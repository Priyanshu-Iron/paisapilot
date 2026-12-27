/// The languages a person can pick. Each is named in its own script, so any of them can be found
/// from the others.
enum AppLanguage {
  english('en', 'English'),
  hindi('hi', 'हिन्दी'),
  bengali('bn', 'বাংলা'),
  marathi('mr', 'मराठी'),
  telugu('te', 'తెలుగు'),
  tamil('ta', 'தமிழ்'),
  gujarati('gu', 'ગુજરાતી'),
  kannada('kn', 'ಕನ್ನಡ'),
  malayalam('ml', 'മലയാളം'),
  punjabi('pa', 'ਪੰਜਾਬੀ'),
  odia('or', 'ଓଡ଼ିଆ');

  const AppLanguage(this.code, this.label);

  /// Tells the phone which voice and letter shapes to use.
  final String code;
  final String label;
}

/// How far first-time setup got.
enum SetupStage {
  /// The welcome page hasn't been left yet.
  fresh,

  /// Past the welcome, so a restart carries on from the next page.
  started,

  /// Finished, or never needed because the ledger was already in use.
  done,
}
