import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// App-wide background. Painted still since 1.0.8: a tester kept the app in
/// her recents and saw a different backdrop each time she came back, which
/// read as a bug. The motion code stays behind [animate] (off by default).
///
/// Originally a *living* background: several large coloured glows drift, pulse and
/// overlap (additive blending) over a dark base, so the backdrop visibly flows
/// like an aurora / lava lamp — always in motion.
///
/// Wired once via `MaterialApp.builder`. Only the painted layer repaints
/// (Ticker → ValueNotifier); the UI ([child]) sits on top.
class GradientBackground extends StatefulWidget {
  const GradientBackground({
    super.key,
    required this.child,
    this.animate = false,
  });

  final Widget child;

  /// Master switch for the motion. Off → a static painted backdrop. Kept off in
  /// tests (so `pumpAndSettle` can settle) and forced off when the platform
  /// requests reduced motion.
  final bool animate;

  @override
  State<GradientBackground> createState() => _GradientBackgroundState();
}

class _GradientBackgroundState extends State<GradientBackground>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final ValueNotifier<double> _time = ValueNotifier<double>(0);
  late final Ticker _ticker;

  /// Remembered rather than passed in: [_syncTicker] is also called from
  /// dependency and widget updates, which know nothing about the lifecycle. With
  /// the state assumed instead of stored, any rebuild while backgrounded would
  /// start the aurora animating over a screen nobody is looking at.
  bool _resumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker((elapsed) {
      _time.value = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(GradientBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate) _syncTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // No point burning GPU on an aurora nobody can see; resume when we're back.
    _resumed = state == AppLifecycleState.resumed;
    _syncTicker();
  }

  bool get _reduceMotion =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  void _syncTicker() {
    final shouldRun = widget.animate && !_reduceMotion && _resumed;
    if (shouldRun && !_ticker.isActive) {
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _AuroraPainter(_time),
        willChange: widget.animate,
        child: widget.child,
      ),
    );
  }
}

/// A drifting, pulsing coloured glow.
class _Blob {
  const _Blob({
    required this.color,
    required this.baseX,
    required this.baseY,
    required this.ampX,
    required this.ampY,
    required this.freqX,
    required this.freqY,
    required this.phase,
    required this.radius,
    required this.alpha,
  });

  final Color color;
  final double baseX, baseY, ampX, ampY, freqX, freqY, phase, radius, alpha;
}

class _AuroraPainter extends CustomPainter {
  _AuroraPainter(this.time) : super(repaint: time);

  final ValueNotifier<double> time;

  // Deep navy, a touch lighter at the top where the headline sits.
  static const List<Color> _base = [
    Color(0xFF121B44),
    Color(0xFF0A1030),
    Color(0xFF05070F),
  ];

  // Few, soft glows: violet (the brand) up top, a cool blue low down, a faint
  // pink for warmth. Kept dim so glass cards and colour blocks carry the page.
  static const List<_Blob> _blobs = [
    _Blob(
      color: Color(0xFF7C3AED),
      baseX: 0.22,
      baseY: 0.12,
      ampX: 0.26,
      ampY: 0.12,
      freqX: 0.33,
      freqY: 0.27,
      phase: 0.0,
      radius: 0.95,
      alpha: 0.34,
    ),
    _Blob(
      color: Color(0xFF3B6BFF),
      baseX: 0.85,
      baseY: 0.62,
      ampX: 0.20,
      ampY: 0.22,
      freqX: 0.24,
      freqY: 0.37,
      phase: 1.7,
      radius: 0.85,
      alpha: 0.22,
    ),
    _Blob(
      color: Color(0xFFE95FE0),
      baseX: 0.10,
      baseY: 0.86,
      ampX: 0.22,
      ampY: 0.12,
      freqX: 0.41,
      freqY: 0.21,
      phase: 3.1,
      radius: 0.70,
      alpha: 0.12,
    ),
    _Blob(
      color: Color(0xFFB388FF),
      baseX: 0.70,
      baseY: 0.28,
      ampX: 0.24,
      ampY: 0.20,
      freqX: 0.29,
      freqY: 0.31,
      phase: 4.6,
      radius: 0.60,
      alpha: 0.14,
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final rect = Offset.zero & size;

    // Dark base.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: _base,
          stops: [0.0, 0.55, 1.0],
        ).createShader(rect),
    );

    // Additive drifting glows.
    for (final b in _blobs) {
      final cx =
          size.width * (b.baseX + b.ampX * math.sin(t * b.freqX + b.phase));
      final cy =
          size.height *
          (b.baseY + b.ampY * math.cos(t * b.freqY + b.phase * 1.3));
      final r =
          size.width * b.radius * (0.9 + 0.12 * math.sin(t * 0.5 + b.phase));
      final center = Offset(cx, cy);
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(
            colors: [
              b.color.withValues(alpha: b.alpha),
              b.color.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 1.0],
          ).createShader(Rect.fromCircle(center: center, radius: r)),
      );
    }
  }

  @override
  bool shouldRepaint(_AuroraPainter oldDelegate) => false; // via Listenable
}
