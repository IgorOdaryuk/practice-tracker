import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// The app mark assembling itself, shown once before onboarding begins.
///
/// The logo is drawn, not loaded: the icon's three parts — the waveform
/// diamond, the tick ring, the sweep arc with its two end dots — are each a
/// few primitives, so rebuilding them in a painter keeps the animation sharp
/// at any size and in the exact palette of the app around it.
///
/// The assembly runs ~5.5 seconds and hands over automatically; there is
/// nothing to tap and nothing to wait on after it ends.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 5500),
  );

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onDone();
    });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // A tap skips the assembly: it plays in full for whoever waits, and
    // nobody is held for 5.5 seconds who would rather not be.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (_controller.isAnimating) _controller.stop();
        widget.onDone();
      },
      child: Scaffold(
        body: SafeArea(
          // Centered explicitly: a Column shrinks to its widest child on the
          // cross axis, and an unwrapped one sits at the body's top-left.
          child: Center(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final t = _controller.value;
                final textT = const Interval(
                  0.80,
                  0.94,
                  curve: Curves.easeOut,
                ).transform(t);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 240,
                      height: 240,
                      child: CustomPaint(painter: _LogoAssemblyPainter(t)),
                    ),
                    const SizedBox(height: 36),
                    Opacity(
                      opacity: textT,
                      child: Transform.translate(
                        offset: Offset(0, 12 * (1 - textT)),
                        child: Text(
                          'PRACTICE JOURNAL',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: AppColors.violet,
                            letterSpacing: 4,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _LogoAssemblyPainter extends CustomPainter {
  _LogoAssemblyPainter(this.t);

  /// Overall progress, 0..1 across the whole assembly.
  final double t;

  /// Relative bar heights of the waveform diamond, centre outwards.
  static const _barHeights = [
    0.16,
    0.28,
    0.42,
    0.56,
    0.72,
    0.86,
    1.0,
    0.86,
    0.72,
    0.56,
    0.42,
    0.28,
    0.16,
  ];

  static const _tickCount = 56;

  /// Where the sweep arc lives, in radians. Matches the icon: it opens at the
  /// lower left, runs over the top and settles at the lower right.
  static const _arcStart = math.pi * 0.94;
  static const _arcSweep = -math.pi * 1.62;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    _paintBars(canvas, center, radius);
    _paintTicks(canvas, center, radius);
    _paintArc(canvas, center, radius);
  }

  /// Phase one: the waveform grows out of the centre line, middle bar first,
  /// neighbours following in pairs.
  void _paintBars(Canvas canvas, Offset center, double radius) {
    final phase = const Interval(0.0, 0.42).transform(t);
    final barWidth = radius * 0.075;
    final gap = radius * 0.045;
    final maxHalfHeight = radius * 0.56;
    final count = _barHeights.length;
    final mid = count ~/ 2;

    for (var i = 0; i < count; i++) {
      // 0 for the middle bar, 1 for the outermost pair.
      final rank = (i - mid).abs() / mid;
      // Each bar gets its own slice of the phase, centre first.
      final local = ((phase - rank * 0.55) / 0.45).clamp(0.0, 1.0);
      if (local == 0) continue;
      final eased = Curves.easeOutBack.transform(local);

      final x = center.dx + (i - mid) * (barWidth + gap);
      final halfHeight = math.max(
        _barHeights[i] * maxHalfHeight * eased,
        barWidth / 2,
      );
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(x, center.dy),
          width: barWidth,
          height: halfHeight * 2,
        ),
        Radius.circular(barWidth / 2),
      );

      final paint = Paint()
        ..shader =
            const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.violet, AppColors.magenta],
            ).createShader(
              Rect.fromCenter(
                center: Offset(x, center.dy),
                width: barWidth,
                height: maxHalfHeight * 2,
              ),
            );
      canvas.drawRRect(rect, paint);
    }
  }

  /// Phase two: the tick ring lights up clockwise from the top.
  void _paintTicks(Canvas canvas, Offset center, double radius) {
    final phase = const Interval(
      0.34,
      0.62,
      curve: Curves.easeInOut,
    ).transform(t);
    if (phase == 0) return;
    final inner = radius * 0.80;
    final outer = radius * 0.90;
    final lit = (_tickCount * phase).round();

    final paint = Paint()
      ..color = AppColors.violet.withValues(alpha: 0.55)
      ..strokeWidth = radius * 0.018
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < lit; i++) {
      final angle = -math.pi / 2 + i * 2 * math.pi / _tickCount;
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + direction * inner,
        center + direction * outer,
        paint,
      );
    }
  }

  /// Phase three: the arc sweeps around the ring; a dot pins each end.
  void _paintArc(Canvas canvas, Offset center, double radius) {
    final phase = const Interval(
      0.58,
      0.88,
      curve: Curves.easeInOutCubic,
    ).transform(t);
    if (phase == 0) return;

    final arcRadius = radius * 0.97;
    final rect = Rect.fromCircle(center: center, radius: arcRadius);
    final stroke = radius * 0.075;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2,
        transform: GradientRotation(_arcStart + _arcSweep),
        colors: [AppColors.magenta, AppColors.violetDeep],
      ).createShader(rect);

    canvas.drawArc(rect, _arcStart, _arcSweep * phase, false, paint);

    Offset onArc(double angle) =>
        center + Offset(math.cos(angle), math.sin(angle)) * arcRadius;

    final dotPaint = Paint()..color = AppColors.violetDeep;
    canvas.drawCircle(onArc(_arcStart), stroke * 0.85, dotPaint);
    if (phase == 1) {
      canvas.drawCircle(
        onArc(_arcStart + _arcSweep),
        stroke * 0.85,
        Paint()..color = AppColors.magenta,
      );
    }
  }

  @override
  bool shouldRepaint(_LogoAssemblyPainter old) => old.t != t;
}
