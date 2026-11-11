import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/rewards.dart';
import '../../theme/app_theme.dart';
import 'streak_flame.dart';

/// The Beats mark: an eighth note drawn in the app's own palette.
///
/// Vector for the same reason as [StreakFlame]: the system note emoji is a
/// different picture on every platform, ignores the gradient and goes soft at
/// display sizes. With [color] set the note is flat (small labels); without it
/// the note carries the violet-to-magenta fill used on the big balance.
class BeatsNote extends StatelessWidget {
  const BeatsNote({super.key, this.size = 24, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _NotePainter(color: color)),
    );
  }
}

class _NotePainter extends CustomPainter {
  _NotePainter({this.color});

  final Color? color;

  @override
  void paint(Canvas canvas, Size s) {
    final paint = Paint()..style = PaintingStyle.fill;
    if (color != null) {
      paint.color = color!;
    } else {
      paint.shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [AppColors.violet, AppColors.magenta],
      ).createShader(Offset.zero & s);
    }

    // Head: a tilted ellipse in the lower left.
    canvas.save();
    canvas.translate(0.36 * s.width, 0.78 * s.height);
    canvas.rotate(-0.42);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: 0.40 * s.width,
        height: 0.26 * s.height,
      ),
      paint,
    );
    canvas.restore();

    // Stem: rises from the right edge of the head.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          0.50 * s.width,
          0.10 * s.height,
          0.58 * s.width,
          0.76 * s.height,
        ),
        Radius.circular(0.03 * s.width),
      ),
      paint,
    );

    // Flag: a single curl falling from the top of the stem.
    final flag = Path()
      ..moveTo(0.52 * s.width, 0.10 * s.height)
      ..cubicTo(
        0.74 * s.width,
        0.18 * s.height,
        0.88 * s.width,
        0.34 * s.height,
        0.78 * s.width,
        0.56 * s.height,
      )
      ..cubicTo(
        0.80 * s.width,
        0.38 * s.height,
        0.70 * s.width,
        0.30 * s.height,
        0.52 * s.width,
        0.30 * s.height,
      )
      ..close();
    canvas.drawPath(flag, paint);
  }

  @override
  bool shouldRepaint(_NotePainter old) => old.color != color;
}

/// The badge of one reward tier.
///
/// Unlocked tiers are filled with the app gradient; locked ones are a quiet
/// outline, the same convention [StreakFlame] uses for "nothing burning yet",
/// so the ladder reads at a glance without dimming the whole row.
class TierGlyph extends StatelessWidget {
  const TierGlyph({
    super.key,
    required this.glyph,
    required this.lit,
    this.size = 28,
  });

  final RewardGlyph glyph;
  final bool lit;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (glyph == RewardGlyph.flame) {
      return StreakFlame(lit: lit, size: size);
    }
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TierPainter(glyph: glyph, lit: lit),
      ),
    );
  }
}

class _TierPainter extends CustomPainter {
  _TierPainter({required this.glyph, required this.lit});

  final RewardGlyph glyph;
  final bool lit;

  @override
  void paint(Canvas canvas, Size s) {
    final body = switch (glyph) {
      RewardGlyph.flame => Path(), // handled by StreakFlame
      RewardGlyph.crown => _crown(s),
      RewardGlyph.pick => _pick(s),
      RewardGlyph.mic => _micHead(s),
      RewardGlyph.star => _star(s),
    };

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * 0.055
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = Colors.white38;

    if (!lit) {
      canvas.drawPath(body, stroke);
      if (glyph == RewardGlyph.mic) _micStand(canvas, s, stroke);
      return;
    }

    final fill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [AppColors.violetDeep, AppColors.magenta],
      ).createShader(Offset.zero & s);
    canvas.drawPath(body, fill);

    final detail = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * 0.05
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.75);

    switch (glyph) {
      case RewardGlyph.crown:
        // The band across the base.
        canvas.drawLine(
          Offset(0.18 * s.width, 0.74 * s.height),
          Offset(0.82 * s.width, 0.74 * s.height),
          detail,
        );
      case RewardGlyph.pick:
        // A small highlight near the shoulder.
        canvas.drawCircle(
          Offset(0.50 * s.width, 0.34 * s.height),
          0.06 * s.width,
          detail..style = PaintingStyle.fill,
        );
      case RewardGlyph.mic:
        // Grille lines on the head, then the cradle and stand.
        for (final y in [0.22, 0.32, 0.42]) {
          canvas.drawLine(
            Offset(0.36 * s.width, y * s.height),
            Offset(0.64 * s.width, y * s.height),
            detail,
          );
        }
        _micStand(canvas, s, stroke..color = AppColors.violet);
      case RewardGlyph.star:
        // A short inner stroke that gives the star a facet.
        canvas.drawLine(
          Offset(0.50 * s.width, 0.30 * s.height),
          Offset(0.50 * s.width, 0.52 * s.height),
          detail,
        );
      case RewardGlyph.flame:
        break;
    }
  }

  Path _crown(Size s) => Path()
    ..moveTo(0.10 * s.width, 0.88 * s.height)
    ..lineTo(0.10 * s.width, 0.34 * s.height)
    ..lineTo(0.32 * s.width, 0.54 * s.height)
    ..lineTo(0.50 * s.width, 0.12 * s.height)
    ..lineTo(0.68 * s.width, 0.54 * s.height)
    ..lineTo(0.90 * s.width, 0.34 * s.height)
    ..lineTo(0.90 * s.width, 0.88 * s.height)
    ..close();

  Path _pick(Size s) => Path()
    ..moveTo(0.50 * s.width, 0.94 * s.height)
    ..cubicTo(
      0.30 * s.width,
      0.78 * s.height,
      0.10 * s.width,
      0.52 * s.height,
      0.12 * s.width,
      0.30 * s.height,
    )
    ..cubicTo(
      0.14 * s.width,
      0.10 * s.height,
      0.32 * s.width,
      0.06 * s.height,
      0.50 * s.width,
      0.10 * s.height,
    )
    ..cubicTo(
      0.68 * s.width,
      0.06 * s.height,
      0.86 * s.width,
      0.10 * s.height,
      0.88 * s.width,
      0.30 * s.height,
    )
    ..cubicTo(
      0.90 * s.width,
      0.52 * s.height,
      0.70 * s.width,
      0.78 * s.height,
      0.50 * s.width,
      0.94 * s.height,
    )
    ..close();

  Path _micHead(Size s) => Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          0.32 * s.width,
          0.06 * s.height,
          0.68 * s.width,
          0.58 * s.height,
        ),
        Radius.circular(0.18 * s.width),
      ),
    );

  void _micStand(Canvas canvas, Size s, Paint p) {
    // Cradle around the head, stem, foot.
    canvas.drawArc(
      Rect.fromCircle(
        center: Offset(0.50 * s.width, 0.42 * s.height),
        radius: 0.30 * s.width,
      ),
      0,
      math.pi,
      false,
      p,
    );
    canvas.drawLine(
      Offset(0.50 * s.width, 0.72 * s.height),
      Offset(0.50 * s.width, 0.90 * s.height),
      p,
    );
    canvas.drawLine(
      Offset(0.34 * s.width, 0.90 * s.height),
      Offset(0.66 * s.width, 0.90 * s.height),
      p,
    );
  }

  Path _star(Size s) {
    final c = Offset(0.50 * s.width, 0.54 * s.height);
    final outer = 0.46 * s.width;
    final inner = 0.20 * s.width;
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? outer : inner;
      final a = -math.pi / 2 + i * math.pi / 5;
      final pt = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
      if (i == 0) {
        p.moveTo(pt.dx, pt.dy);
      } else {
        p.lineTo(pt.dx, pt.dy);
      }
    }
    p.close();
    return p;
  }

  @override
  bool shouldRepaint(_TierPainter old) => old.glyph != glyph || old.lit != lit;
}

/// The Beats total's own mark: a coin with four equaliser bars, the app
/// icon's wave caught mid-beat.
class BeatsCoin extends StatelessWidget {
  const BeatsCoin({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _CoinPainter()),
    );
  }
}

class _CoinPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.shortestSide / 2;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFD86B), AppColors.sun, Color(0xFFFF9F2E)],
        ).createShader(Offset.zero & s),
    );
    // Inner rim, like a struck coin.
    canvas.drawCircle(
      c,
      r * 0.84,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.06
        ..color = AppColors.navyDeep.withValues(alpha: 0.18),
    );
    final bar = Paint()..color = AppColors.navyDeep;
    const heights = [0.42, 0.78, 0.56, 0.30];
    final w = r * 0.16;
    final gap = r * 0.12;
    final total = heights.length * w + (heights.length - 1) * gap;
    var x = c.dx - total / 2;
    for (final h in heights) {
      final bh = r * 1.1 * h;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, c.dy - bh / 2, w, bh),
          Radius.circular(w / 2),
        ),
        bar,
      );
      x += w + gap;
    }
  }

  @override
  bool shouldRepaint(_CoinPainter old) => false;
}
