import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// The streak mark: a flame drawn in the app's own gradient.
///
/// Vector, not emoji, for the same reason the splash draws the logo: system
/// emoji land differently on every platform, ignore the palette, and blur at
/// display sizes. A lit flame is filled violet-to-magenta; an unlit one is a
/// quiet outline — "nothing burning yet" — which replaces the old green
/// seedling that neither matched the app nor read at a glance.
class StreakFlame extends StatelessWidget {
  const StreakFlame({super.key, required this.lit, this.size = 36});

  final bool lit;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _FlamePainter(lit: lit)),
    );
  }
}

class _FlamePainter extends CustomPainter {
  _FlamePainter({required this.lit});

  final bool lit;

  /// Outer flame silhouette in a 0..1 square: a teardrop with a leaning tip.
  Path _outer(Size s) {
    final p = Path();
    p.moveTo(0.56 * s.width, 0.04 * s.height); // tip, leaning right
    p.cubicTo(
      0.60 * s.width,
      0.20 * s.height,
      0.86 * s.width,
      0.32 * s.height,
      0.86 * s.width,
      0.60 * s.height,
    );
    p.cubicTo(
      0.86 * s.width,
      0.82 * s.height,
      0.70 * s.width,
      0.96 * s.height,
      0.50 * s.width,
      0.96 * s.height,
    );
    p.cubicTo(
      0.30 * s.width,
      0.96 * s.height,
      0.14 * s.width,
      0.82 * s.height,
      0.14 * s.width,
      0.60 * s.height,
    );
    p.cubicTo(
      0.14 * s.width,
      0.44 * s.height,
      0.26 * s.width,
      0.38 * s.height,
      0.30 * s.width,
      0.26 * s.height,
    );
    // A small lick of flame on the left before returning to the tip.
    p.cubicTo(
      0.38 * s.width,
      0.34 * s.height,
      0.50 * s.width,
      0.24 * s.height,
      0.56 * s.width,
      0.04 * s.height,
    );
    p.close();
    return p;
  }

  /// Inner highlight: a smaller teardrop sitting in the flame's belly.
  Path _inner(Size s) {
    final p = Path();
    p.moveTo(0.50 * s.width, 0.48 * s.height);
    p.cubicTo(
      0.62 * s.width,
      0.60 * s.height,
      0.68 * s.width,
      0.66 * s.height,
      0.68 * s.width,
      0.76 * s.height,
    );
    p.cubicTo(
      0.68 * s.width,
      0.87 * s.height,
      0.60 * s.width,
      0.94 * s.height,
      0.50 * s.width,
      0.94 * s.height,
    );
    p.cubicTo(
      0.40 * s.width,
      0.94 * s.height,
      0.32 * s.width,
      0.87 * s.height,
      0.32 * s.width,
      0.76 * s.height,
    );
    p.cubicTo(
      0.32 * s.width,
      0.66 * s.height,
      0.38 * s.width,
      0.60 * s.height,
      0.50 * s.width,
      0.48 * s.height,
    );
    p.close();
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final outer = _outer(size);

    if (!lit) {
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.055
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white38;
      canvas.drawPath(outer, stroke);
      return;
    }

    final fill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [AppColors.violetDeep, AppColors.magenta],
      ).createShader(Offset.zero & size);
    canvas.drawPath(outer, fill);

    final highlight = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppColors.violet.withValues(alpha: 0.9),
          Colors.white.withValues(alpha: 0.85),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(_inner(size), highlight);
  }

  @override
  bool shouldRepaint(_FlamePainter old) => old.lit != lit;
}
