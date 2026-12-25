/// The languages a person can pick. Each is named in its own script, so either can be found
/// from the other.
enum AppLanguage {
  english('English'),
  hindi('हिन्दी');

  const AppLanguage(this.label);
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
