import 'package:flutter/gestures.dart';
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
    // No tooltip on a long press anywhere: it comes with a vibration, and iOS
    // turns down the music someone is playing along to while it buzzes
    // (tester, 26.12). The texts stay as labels for a screen reader.
    tooltipTheme: const TooltipThemeData(
      triggerMode: TooltipTriggerMode.manual,
      enableFeedback: false,
    ),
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
        // No ripple: these buttons go busy the moment they are tapped, and the
        // ripple froze under the finger as a small white dot (tester, 26.12).
        // The pressed tint stays.
        splashFactory: NoSplash.splashFactory,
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
  ) {
    final fade = FadeTransition(
      opacity: route.popGestureInProgress
          // Under the finger the page stays solid and only slides. Fading it
          // with the drag showed the screen behind straight through it, two
          // pages of text on top of each other (tester, 26.12).
          ? const AlwaysStoppedAnimation<double>(1)
          : CurvedAnimation(parent: animation, curve: Curves.easeOut),
      child: child,
    );
    // The cross-fade dropped the iOS swipe from the left edge to go back
    // (tester, Settings). The swipe is back; pushes and pops by button still
    // fade, only a page under the finger slides with it.
    if (route.fullscreenDialog) return fade;
    return AnimatedBuilder(
      animation: secondaryAnimation,
      // The page underneath sits a little to the left while the one above is
      // swiped away and comes back into place with it, as on iOS. Only under
      // a finger: pushes and pops by button stay a plain fade.
      builder: (context, page) {
        final under = route.navigator?.userGestureInProgress ?? false;
        final dx = under
            ? -0.28 *
                  secondaryAnimation.value *
                  MediaQuery.sizeOf(context).width
            : 0.0;
        return Transform.translate(offset: Offset(dx, 0), child: page);
      },
      child: EdgeSwipeBack(route: route, child: fade),
    );
  }
}

/// Width of the strip along the left edge where a back swipe can start, as on
/// iOS.
const double _kEdgeSwipeWidth = 20;

/// Swipe from the left edge to pop [route], like the iOS back gesture: the
/// page slides with the finger, solid all the way, and lets go back in or out
/// by position and speed.
class EdgeSwipeBack extends StatefulWidget {
  const EdgeSwipeBack({super.key, required this.route, required this.child});

  final PageRoute<dynamic> route;
  final Widget child;

  @override
  State<EdgeSwipeBack> createState() => _EdgeSwipeBackState();
}

class _EdgeSwipeBackState extends State<EdgeSwipeBack> {
  late final HorizontalDragGestureRecognizer _recognizer;
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    _recognizer = HorizontalDragGestureRecognizer(debugOwner: this)
      ..onStart = _onStart
      ..onUpdate = _onUpdate
      ..onEnd = _onEnd
      ..onCancel = _onCancel;
  }

  @override
  void dispose() {
    _recognizer.dispose();
    if (_controller != null) {
      final navigator = widget.route.navigator;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (navigator?.mounted ?? false) navigator!.didStopUserGesture();
      });
    }
    super.dispose();
  }

  void _onStart(DragStartDetails details) {
    // The route's own controller, as CupertinoPageRoute's back swipe drives it.
    // ignore: invalid_use_of_protected_member
    _controller = widget.route.controller;
    widget.route.navigator?.didStartUserGesture();
  }

  void _onUpdate(DragUpdateDetails details) {
    final controller = _controller;
    if (controller == null) return;
    controller.value -= details.primaryDelta! / context.size!.width;
  }

  void _onEnd(DragEndDetails details) =>
      _finish(details.velocity.pixelsPerSecond.dx);

  void _onCancel() => _finish(0);

  void _finish(double velocity) {
    final controller = _controller;
    _controller = null;
    if (controller == null) return;
    final navigator = widget.route.navigator!;
    final width = context.size?.width ?? 1;
    final flung = velocity.abs() >= 1.0 * width;
    final stay = widget.route.isCurrent
        ? (flung ? velocity < 0 : controller.value > 0.5)
        : widget.route.isActive;
    const duration = Duration(milliseconds: 250);
    const curve = Curves.fastEaseInToSlowEaseOut;
    if (stay) {
      controller.animateTo(1, duration: duration, curve: curve);
    } else {
      if (widget.route.isCurrent) navigator.pop();
      if (controller.isAnimating) {
        controller.animateBack(0, duration: duration, curve: curve);
      }
    }
    if (controller.isAnimating) {
      late final AnimationStatusListener listener;
      listener = (status) {
        if (status.isAnimating) return;
        navigator.didStopUserGesture();
        controller.removeStatusListener(listener);
      };
      controller.addStatusListener(listener);
    } else {
      navigator.didStopUserGesture();
    }
  }

  static BorderRadius _edge(bool sliding) => sliding
      ? const BorderRadius.horizontal(left: Radius.circular(34))
      : BorderRadius.zero;

  void _onPointerDown(PointerDownEvent event) {
    if (widget.route.popGestureEnabled) _recognizer.addPointer(event);
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    return AnimatedBuilder(
      animation: route.animation!,
      builder: (context, child) {
        // Only the page being pulled away. A gesture counts as in progress for
        // every route of the navigator, and the shadow of the page beneath,
        // which is see-through, darkened its whole ground until the finger let
        // go: it "got lighter" on the way back (tester, 30.12).
        final sliding =
            route.popGestureInProgress && route.animation!.value < 1;
        final dx = sliding
            ? (1 - route.animation!.value) * MediaQuery.sizeOf(context).width
            : 0.0;
        return Transform.translate(
          offset: Offset(dx, 0),
          // A soft shadow off the left edge while it slides, as on iOS, so the
          // page reads as a sheet lying over the one behind.
          // Always in the tree, so the page under it keeps its state when
          // a swipe begins. While it slides: a soft shadow off the left edge
          // and rounded left corners, a sheet lying over the page behind, the
          // way iOS apps do it (tester's example, 26.12).
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: _edge(sliding),
              boxShadow: sliding
                  ? const [
                      BoxShadow(
                        color: Color(0x73000000),
                        blurRadius: 28,
                        offset: Offset(-8, 0),
                      ),
                    ]
                  : null,
            ),
            child: ClipRRect(
              borderRadius: _edge(sliding),
              child: child,
            ),
          ),
        );
      },
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: _kEdgeSwipeWidth > MediaQuery.paddingOf(context).left
                ? _kEdgeSwipeWidth
                : MediaQuery.paddingOf(context).left,
            child: Listener(
              onPointerDown: _onPointerDown,
              behavior: HitTestBehavior.translucent,
            ),
          ),
        ],
      ),
    );
  }
}
