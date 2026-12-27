import 'package:material_ui/material_ui.dart';

/// Quiet Ledger colours. See docs/UI_UX_DESIGN.md.
abstract final class Quiet {
  static const canvas = Color(0xFFFAFAF6);
  static const ink = Color(0xFF142F2B);
  static const muted = Color(0xFF4D655F);
  static const forest = Color(0xFF103E36);
  static const teal = Color(0xFF086052);

  /// Columns next to the one that is chosen. At least 3 to 1 against [canvas].
  static const fadedTeal = Color(0xFF6B9A8B);
  static const mint = Color(0xFFDCF1E7);
  static const sage = Color(0xFFEAF0EA);
  static const border = Color(0xFFD8E2DB);
  static const lime = Color(0xFFD5F27B);
  static const onForest = Color(0xFFD5E5DE);
  static const amber = Color(0xFFFFEFD2);
  static const amberInk = Color(0xFF7A3E00);
  static const red = Color(0xFFA3261B);

  /// Category bar colours, chosen to stay apart on the dark card.
  static const bars = [lime, Color(0xFF86D8C6), Color(0xFFFFCB8A), Color(0xFFB9C7FF), onForest];
}

const amountStyle = TextStyle(
  fontWeight: FontWeight.w700,
  fontFeatures: [FontFeature.tabularFigures()],
);

/// Noto Sans has no Indian scripts. Phones bring their own, and a browser page has only what it
/// loads.
const hindiFont = 'Noto Sans Devanagari';

/// The other scripts a language can be written in. Marathi uses Hindi's.
const otherScripts = [
  'Bengali', 'Telugu', 'Tamil', 'Gujarati', 'Kannada', 'Malayalam', 'Gurmukhi', 'Oriya', //
];

/// A phone doesn't know these names and falls back to its own fonts.
const _fallback = [
  hindiFont,
  'Noto Sans Bengali',
  'Noto Sans Telugu',
  'Noto Sans Tamil',
  'Noto Sans Gujarati',
  'Noto Sans Kannada',
  'Noto Sans Malayalam',
  'Noto Sans Gurmukhi',
  'Noto Sans Oriya',
];

ThemeData quietTheme() {
  final base = ThemeData(
    fontFamily: 'Noto Sans',
    fontFamilyFallback: _fallback,
    scaffoldBackgroundColor: Quiet.canvas,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Quiet.teal,
      primary: Quiet.teal,
      onPrimary: Colors.white,
      surface: Colors.white,
      onSurface: Quiet.ink,
      onSurfaceVariant: Quiet.muted,
      error: Quiet.red,
      outline: Quiet.border,
    ),
  );
  final round = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  const button = TextStyle(
    fontFamily: 'Noto Sans',
    fontFamilyFallback: _fallback,
    fontWeight: FontWeight.w600,
    fontSize: 16,
  );
  return base.copyWith(
    textTheme: base.textTheme
        .copyWith(
          headlineMedium: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, height: 1.2),
          titleMedium: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, height: 1.3),
          bodyLarge: const TextStyle(fontSize: 16, height: 1.4),
          bodyMedium: const TextStyle(fontSize: 14, height: 1.4),
        )
        .apply(
          fontFamily: 'Noto Sans',
          fontFamilyFallback: _fallback,
          bodyColor: Quiet.ink,
          displayColor: Quiet.ink,
        ),
    appBarTheme: const AppBarThemeData(
      backgroundColor: Quiet.canvas,
      foregroundColor: Quiet.ink,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: 'Noto Sans',
        fontFamilyFallback: _fallback,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: Quiet.ink,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: round,
        textStyle: button,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: round,
        side: const BorderSide(color: Quiet.teal),
        textStyle: button,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48), textStyle: button),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: Quiet.forest,
      checkmarkColor: Quiet.lime,
      side: const BorderSide(color: Quiet.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      labelStyle: const TextStyle(
        fontFamily: 'Noto Sans',
        fontFamilyFallback: _fallback,
        fontWeight: FontWeight.w600,
        color: WidgetStateColor.fromMap({
          WidgetState.selected: Colors.white,
          WidgetState.any: Quiet.ink,
        }),
      ),
    ),
    segmentedButtonTheme: const SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateMapper({
          WidgetState.selected: Quiet.forest,
          WidgetState.any: Colors.white,
        }),
        foregroundColor: WidgetStateMapper({
          WidgetState.selected: Colors.white,
          WidgetState.any: Quiet.ink,
        }),
        side: WidgetStatePropertyAll(BorderSide(color: Quiet.border)),
        textStyle: WidgetStatePropertyAll(button),
      ),
    ),
    // The outline colour is too pale to show a switch that is off.
    switchTheme: const SwitchThemeData(
      thumbColor: WidgetStateMapper({
        WidgetState.disabled: null,
        WidgetState.selected: Colors.white,
        WidgetState.any: Quiet.muted,
      }),
      trackOutlineColor: WidgetStateMapper({
        WidgetState.disabled: null,
        WidgetState.selected: Colors.transparent,
        WidgetState.any: Quiet.muted,
      }),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: Quiet.mint,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationThemeData(
      errorMaxLines: 4,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Quiet.muted),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Quiet.ink,
      actionTextColor: Quiet.lime,
      contentTextStyle: TextStyle(
        fontFamily: 'Noto Sans',
        fontFamilyFallback: _fallback,
        color: Colors.white,
        fontSize: 15,
      ),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
