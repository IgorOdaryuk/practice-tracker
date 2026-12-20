import 'package:flutter/material.dart';

import '../ui/widgets/glass.dart';

/// Palette: the app's violet stays the brand colour; everything around it is
/// deep navy with frosted glass, plus a set of flat saturated colours for
/// category cards.
abstract final class AppColors {
  static const Color violet = Color(0xFFB388FF); // primary accent / text
  static const Color violetDeep = Color(0xFF7C3AED); // buttons, fills
  static const Color magenta = Color(0xFFE95FE0); // secondary highlight
  static const Color gap = Color(0xFFFF6B8A); // "not practiced" marker

  // Navy base.
  static const Color navy = Color(0xFF0E1638);
  static const Color navyDeep = Color(0xFF070B1F);
  static const Color sheet = Color(0xFF111A3D);
  static const Color textDim = Color(0xB3DCE2FF);

  // Flat category colours.
  static const Color coral = Color(0xFFFF6A3D);
  static const Color lime = Color(0xFFC9F25C);
  static const Color sky = Color(0xFF4F8BFF);
  static const Color sun = Color(0xFFFFC53D);
  static const Color mint = Color(0xFF3ED9A6);
  static const Color pink = Color(0xFFFF7EB9);

  /// Rotation used for stacked colourful cards. Violet leads, so the brand
  /// colour is always the first block on a screen.
  static const List<Color> blocks = [
    violetDeep,
    lime,
    coral,
    sky,
    sun,
    mint,
    pink,
  ];

  /// Dark ink on every flat category colour, white only on the violet.
  ///
  /// The line used to sit at 0.4, which put white text on sky, coral and pink
  /// while Rewards drew the same sky card with dark text: a tester asked why
  /// one blue has white words and the other black. Dark ink also reads better
  /// on those three (about 6:1 against 3:1 for white).
  static Color inkOn(Color color) =>
      color.computeLuminance() > 0.2 ? navyDeep : Colors.white;

  static const Color card = Color(0x14FFFFFF); // translucent surface
  static const Color cardBorder = Color(0x26FFFFFF);

  /// Background gradient: navy at the top to almost black at the bottom.
  static const List<Color> background = [
    Color(0xFF121B44),
    Color(0xFF0A1030),
    Color(0xFF05070F),
  ];

  static const List<Color> barFill = [violetDeep, violet];
}

/// The app's typeface, bundled in `assets/fonts/` rather than fetched at run
/// time: a first launch without a network used to fall back to the system font,
/// and this is now the only thing that would have needed the network at all.
const String fontFamily = 'Space Grotesk';

ThemeData buildAppTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.violetDeep,
        brightness: Brightness.dark,
      ).copyWith(
        primary: AppColors.violet,
        onPrimary: AppColors.navyDeep,
        secondary: AppColors.magenta,
        surface: AppColors.navy,
        surfaceContainerHighest: const Color(0xFF1A2350),
      );

  final base = ThemeData(colorScheme: scheme, brightness: Brightness.dark);
  final text = base.textTheme.apply(fontFamily: fontFamily);
  const stadium = StadiumBorder();

  return base.copyWith(
    // Transparent so the backdrop (painted once, app-wide) shows through.
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: Colors.transparent,
    // A plain cross-fade between screens. The iOS slide dragged a second copy
    // of the backdrop across the first with a dark edge shadow, which the tester
    // saw as the background blinking on every push and pop.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.iOS: _FadePageTransitionsBuilder(),
        TargetPlatform.android: _FadePageTransitionsBuilder(),
      },
    ),
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -1.2,
        height: 1.05,
      ),
      headlineSmall: text.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
      ),
      titleLarge: text.titleLarge?.copyWith(letterSpacing: -0.4),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      toolbarHeight: 64,
      titleTextStyle: TextStyle(
        fontFamily: fontFamily,
        fontSize: 30,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.2,
        color: Colors.white,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.violetDeep,
        foregroundColor: Colors.white,
        disabledBackgroundColor: Colors.white.withValues(alpha: 0.10),
        disabledForegroundColor: Colors.white38,
        shape: stadium,
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: Colors.white.withValues(alpha: 0.05),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.22)),
        shape: stadium,
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.violet,
        shape: stadium,
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: Colors.white),
    ),
    // Filled, rounded fields everywhere.
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.06),
      hintStyle: const TextStyle(color: Colors.white38),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.violet, width: 1.5),
      ),
    ),
    // Pill chips: selected is a solid violet pill, the rest glass.
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white.withValues(alpha: 0.06),
      selectedColor: AppColors.violetDeep,
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.selected)
              ? AppColors.violetDeep
              : AppColors.cardBorder,
        ),
      ),
      shape: stadium,
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      labelStyle: const TextStyle(
        fontFamily: fontFamily,
        color: Colors.white,
        fontWeight: FontWeight.w600,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Colors.white : Colors.white70,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? AppColors.violetDeep
            : Colors.white.withValues(alpha: 0.12),
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: AppColors.violet,
      inactiveTrackColor: Colors.white.withValues(alpha: 0.12),
      thumbColor: Colors.white,
      overlayColor: AppColors.violet.withValues(alpha: 0.2),
      trackHeight: 6,
    ),
    dividerTheme: const DividerThemeData(color: AppColors.cardBorder),
    // Back buttons wear the same glass circle as the top bar actions.
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (context) => const Glass(
        circle: true,
        child: Icon(Icons.arrow_back_ios_new, size: 18, color: Colors.white),
      ),
      closeButtonIconBuilder: (context) => const Glass(
        circle: true,
        child: Icon(Icons.close, size: 20, color: Colors.white),
      ),
    ),
    listTileTheme: const ListTileThemeData(iconColor: AppColors.violet),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.sheet,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(30),
        side: const BorderSide(color: AppColors.cardBorder),
      ),
      titleTextStyle: const TextStyle(
        fontFamily: fontFamily,
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
        color: Colors.white,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.sheet,
      contentTextStyle: const TextStyle(
        fontFamily: fontFamily,
        color: Colors.white,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.sheet,
      showDragHandle: true,
      dragHandleColor: Colors.white24,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.violet,
    ),
    cardTheme: CardThemeData(
      color: AppColors.card,
      elevation: 0,
      // No outer margin: screens mix Card with painted containers, and the
      // default 4pt inset left the Cards visibly narrower than their siblings.
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: const BorderSide(color: AppColors.cardBorder),
      ),
    ),
  );
}

class _FadePageTransitionsBuilder extends PageTransitionsBuilder {
  const _FadePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FadeTransition(
    opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
    child: child,
  );
}
