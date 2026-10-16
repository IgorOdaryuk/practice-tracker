import 'package:flutter/material.dart';

/// Palette for the dark, purple→near-black look.
abstract final class AppColors {
  static const Color violet = Color(0xFFB388FF); // primary accent / text
  static const Color violetDeep = Color(0xFF7C3AED); // buttons, bar fill start
  static const Color magenta = Color(0xFFE95FE0); // bar fill end, highlights
  static const Color gap = Color(0xFFFF6B8A); // "not practiced" marker

  static const Color card = Color(0x1AFFFFFF); // translucent surface on gradient
  static const Color cardBorder = Color(0x22FFFFFF);

  /// Background gradient: deep violet at the top → almost black at the bottom.
  static const List<Color> background = [
    Color(0xFF3A1078),
    Color(0xFF1B0B3A),
    Color(0xFF08050F),
  ];

  static const List<Color> barFill = [violetDeep, magenta];
}

/// Builds the app's single dark theme with the Space Grotesk type family.
/// The app's typeface, bundled in `assets/fonts/` rather than fetched at run
/// time: a first launch without a network used to fall back to the system font,
/// and this is now the only thing that would have needed the network at all.
const String fontFamily = 'Space Grotesk';

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.violetDeep,
    brightness: Brightness.dark,
  ).copyWith(
    primary: AppColors.violet,
    secondary: AppColors.magenta,
    surface: const Color(0xFF160B2E),
  );

  final base = ThemeData(colorScheme: scheme, brightness: Brightness.dark);

  return base.copyWith(
    // Transparent so the gradient (painted once, app-wide) shows through.
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: Colors.transparent,
    textTheme: base.textTheme.apply(fontFamily: fontFamily),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xCC160B2E),
      indicatorColor: AppColors.violetDeep.withValues(alpha: 0.35),
      elevation: 0,
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(
          fontFamily: fontFamily,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.violetDeep,
        foregroundColor: Colors.white,
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    // Filled, rounded fields everywhere: the session editor drew its own and
    // the review step fell back to Material's square grey outline.
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.violet, width: 1.5),
      ),
    ),
    // Selection chips in the app's own violet rather than Material's grey with
    // a tick, to match every other picker.
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.card,
      selectedColor: AppColors.violetDeep.withValues(alpha: 0.45),
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.selected)
              ? AppColors.violet
              : AppColors.cardBorder,
        ),
      ),
      shape: const StadiumBorder(),
      showCheckmark: false,
      labelStyle: const TextStyle(fontFamily: fontFamily, color: Colors.white),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Color(0xFF1B0F38),
      showDragHandle: true,
    ),
    cardTheme: CardThemeData(
      color: AppColors.card,
      elevation: 0,
      // No outer margin: screens mix Card with painted containers, and the
      // default 4pt inset left the Cards visibly narrower than their siblings.
      // Gaps between cards come from the layout's own SizedBoxes.
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.cardBorder),
      ),
    ),
  );
}
