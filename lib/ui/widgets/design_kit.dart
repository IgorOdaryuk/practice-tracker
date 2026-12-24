import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../utils/duration_format.dart';

/// Shared building blocks of the 1.0.1 look: frosted glass over the navy
/// backdrop, flat saturated colour blocks, pills, KPI tiles, the arc and tick
/// strip of the timer, and the hatched area chart of the report.

/// Left and right inset of every tab: the cards, the title above them, the
/// Beats pill and the tab bar below all line up on it.
const double kPagePadding = 20;

/// Frosted glass surface: blurred backdrop, faint white fill, thin light edge.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = 26,
    this.tint,
    this.onTap,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// Optional colour washed into the glass, for a card that belongs to a
  /// category.
  final Color? tint;
  final VoidCallback? onTap;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    final top = tint == null
        ? Colors.white.withValues(alpha: 0.11)
        : Color.alphaBlend(
            tint!.withValues(alpha: 0.22),
            Colors.white.withValues(alpha: 0.06),
          );
    final bottom = tint == null
        ? Colors.white.withValues(alpha: 0.04)
        : tint!.withValues(alpha: 0.08);
    Widget content = Padding(padding: padding, child: child);
    if (onTap != null) {
      content = InkWell(borderRadius: shape, onTap: onTap, child: content);
    }
    return ClipRRect(
      borderRadius: shape,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: shape,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [top, bottom],
            ),
            border: Border.all(
              color: borderColor ?? Colors.white.withValues(alpha: 0.16),
            ),
          ),
          child: Material(type: MaterialType.transparency, child: content),
        ),
      ),
    );
  }
}

/// A flat, saturated colour block with its own readable ink.
class ColorBlock extends StatelessWidget {
  const ColorBlock({
    super.key,
    required this.color,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = 28,
    this.onTap,
  });

  final Color color;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.inkOn(color);
    final shape = BorderRadius.circular(radius);
    return Material(
      color: color,
      borderRadius: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: ink),
            child: IconTheme.merge(
              data: IconThemeData(color: ink),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Small rounded tag: a delta, a status, a unit.
class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.label,
    this.color = AppColors.violet,
    this.filled = false,
    this.icon,
    this.dense = false,
  });

  final String label;
  final Color color;
  final bool filled;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final fg = filled ? AppColors.inkOn(color) : color;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 8 : 11,
        vertical: dense ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: filled ? color : color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(40),
        border: filled ? null : Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: dense ? 12 : 14, color: fg),
            const SizedBox(width: 4),
          ],
          // Flexible so a pill in a tight row ends in an ellipsis instead of
          // running past its edge at large system text.
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: fontFamily,
                color: fg,
                fontSize: dense ? 11 : 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small spaced caps label over a section, with an optional line under it.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.caption, this.trailing});

  final String text;
  final String? caption;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
        if (caption != null) ...[
          const SizedBox(height: 4),
          Text(
            caption!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.textDim,
              height: 1.35,
            ),
          ),
        ],
      ],
    );
  }
}

/// The one style for the name of a card: Today, Practiced, Minutes a day.
TextStyle? cardLabelStyle(BuildContext context) =>
    Theme.of(context).textTheme.bodySmall?.copyWith(
      color: AppColors.textDim,
      fontWeight: FontWeight.w600,
    );

/// A headline number with its label: the KPI tile of the report.
class KpiTile extends StatelessWidget {
  KpiTile({
    super.key,
    required this.label,
    required String value,
    required this.color,
    required this.icon,
    String? unit,
    this.pill,
  }) : parts = [(value, unit)];

  /// A length of time: every number big, every unit small next to it.
  KpiTile.time({
    super.key,
    required this.label,
    required Duration time,
    required this.color,
    required this.icon,
    this.pill,
  }) : parts = time.parts;

  final String label;

  /// Number and its unit, in reading order.
  final List<(String, String?)> parts;
  final Color color;
  final IconData icon;
  final Widget? pill;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 16),
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: cardLabelStyle(context),
                ),
              ),
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: Icon(icon, size: 16, color: AppColors.inkOn(color)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                for (final (i, (number, unit)) in parts.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Text(
                    number,
                    style: const TextStyle(
                      fontFamily: fontFamily,
                      fontSize: 34,
                      height: 1.05,
                      fontWeight: FontWeight.w700,
                      // Tighter than this and the slash in "4/7" ran into the
                      // 7 (tester, 05.12).
                      letterSpacing: -0.2,
                      color: Colors.white,
                    ),
                  ),
                  if (unit != null) ...[
                    const SizedBox(width: 4),
                    Text(
                      unit,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.textDim,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
          if (pill != null) ...[const SizedBox(height: 8), pill!],
        ],
      ),
    );
  }
}

/// A row of thin tick marks, the first [lit] of them in the accent colour:
/// the progress strip under the timer arc.
class TickStrip extends StatelessWidget {
  const TickStrip({
    super.key,
    required this.total,
    required this.lit,
    this.height = 22,
  });

  final int total;
  final int lit;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _TickPainter(total: total, lit: lit),
      ),
    );
  }
}

class _TickPainter extends CustomPainter {
  _TickPainter({required this.total, required this.lit});

  final int total;
  final int lit;

  @override
  void paint(Canvas canvas, Size size) {
    if (total <= 0) return;
    final step = size.width / total;
    final width = math.min(3.0, step * 0.45);
    for (var i = 0; i < total; i++) {
      final on = i < lit;
      final x = step * i + step / 2;
      final t = total == 1 ? 0.0 : i / (total - 1);
      final color = on
          ? Color.lerp(AppColors.sky, AppColors.violet, t)!
          : Colors.white.withValues(alpha: 0.13);
      final h = on ? size.height : size.height * 0.72;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x, size.height / 2),
            width: width,
            height: h,
          ),
          Radius.circular(width),
        ),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_TickPainter old) => old.total != total || old.lit != lit;
}

/// Half-circle gradient arc with a knob at [progress] (0..1), with [child]
/// sitting in the bowl of the arc.
class ArcProgress extends StatelessWidget {
  const ArcProgress({
    super.key,
    required this.progress,
    required this.child,
    this.height = 210,
  });

  final double progress;
  final Widget child;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _ArcPainter(progress.clamp(0.0, 1.0)),
        child: Padding(
          padding: EdgeInsets.only(top: height * 0.36),
          child: Align(alignment: Alignment.topCenter, child: child),
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 9.0;
    final radius = math.min(size.width / 2 - 24, size.height - 30);
    final center = Offset(size.width / 2, radius + 18);
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawArc(
      rect,
      math.pi,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke
        ..color = Colors.white.withValues(alpha: 0.09),
    );

    final sweep = math.pi * progress;
    if (sweep > 0.001) {
      canvas.drawArc(
        rect,
        math.pi,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = stroke
          ..shader = const SweepGradient(
            startAngle: math.pi,
            endAngle: 2 * math.pi,
            colors: [AppColors.sky, AppColors.violetDeep, AppColors.violet],
          ).createShader(rect),
      );
    }

    final angle = math.pi + sweep;
    final knob = center + Offset(math.cos(angle), math.sin(angle)) * radius;
    canvas.drawCircle(
      knob,
      17,
      Paint()
        ..color = AppColors.violet.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawCircle(knob, 13, Paint()..color = AppColors.navyDeep);
    canvas.drawCircle(
      knob,
      13,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white,
    );
    canvas.drawCircle(knob, 5.5, Paint()..color = AppColors.violet);
  }

  @override
  bool shouldRepaint(_ArcPainter old) => old.progress != progress;
}

/// Line chart with a hatched area under it, a dashed goal line and one
/// highlighted point with its value in a bubble.
class HatchedAreaChart extends StatelessWidget {
  const HatchedAreaChart({
    super.key,
    required this.values,
    required this.labels,
    required this.highlight,
    required this.highlightLabel,
    this.goal,
    this.height = 180,
  });

  /// One value per point, already in display units.
  final List<double> values;

  /// Axis labels; empty strings are skipped.
  final List<String> labels;
  final int highlight;
  final String highlightLabel;
  final double? goal;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _AreaPainter(
          values: values,
          labels: labels,
          highlight: highlight,
          highlightLabel: highlightLabel,
          goal: goal,
        ),
      ),
    );
  }
}

class _AreaPainter extends CustomPainter {
  _AreaPainter({
    required this.values,
    required this.labels,
    required this.highlight,
    required this.highlightLabel,
    required this.goal,
  });

  final List<double> values;
  final List<String> labels;
  final int highlight;
  final String highlightLabel;
  final double? goal;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    const labelBand = 20.0;
    const top = 30.0;
    final chartH = size.height - labelBand - top;
    final maxV = [...values, goal ?? 0, 1.0].reduce(math.max) * 1.12;
    Offset at(int i) => Offset(
      size.width * i / (values.length - 1),
      top + chartH * (1 - values[i] / maxV),
    );
    final baseY = top + chartH;

    // Smooth line through the points.
    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      final p0 = at(i - 1);
      final p1 = at(i);
      final mx = (p0.dx + p1.dx) / 2;
      line.cubicTo(mx, p0.dy, mx, p1.dy, p1.dx, p1.dy);
    }
    final area = Path.from(line)
      ..lineTo(size.width, baseY)
      ..lineTo(0, baseY)
      ..close();

    // Soft wash plus diagonal hatching, clipped to the area.
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.violet.withValues(alpha: 0.30),
            AppColors.violet.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(0, top, size.width, chartH)),
    );
    canvas.save();
    canvas.clipPath(area);
    final hatch = Paint()
      ..color = AppColors.violet.withValues(alpha: 0.38)
      ..strokeWidth = 1.4;
    for (var x = -size.height; x < size.width + size.height; x += 9) {
      canvas.drawLine(Offset(x, baseY), Offset(x + chartH, top), hatch);
    }
    canvas.restore();

    // Goal as a dashed line.
    final g = goal;
    if (g != null && g > 0) {
      final y = top + chartH * (1 - g / maxV);
      final dash = Paint()
        ..color = AppColors.lime.withValues(alpha: 0.7)
        ..strokeWidth = 1.2;
      for (var x = 0.0; x < size.width; x += 10) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + 5, size.width), y),
          dash,
        );
      }
    }

    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..color = AppColors.violet,
    );

    // Dots on each point.
    for (var i = 0; i < values.length; i++) {
      canvas.drawCircle(at(i), 2.6, Paint()..color = AppColors.violet);
    }

    // Highlighted point: guide line, ringed dot, value bubble.
    final h = highlight.clamp(0, values.length - 1);
    final hp = at(h);
    canvas.drawLine(
      Offset(hp.dx, top - 4),
      Offset(hp.dx, baseY),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..strokeWidth = 1,
    );
    canvas.drawCircle(hp, 8, Paint()..color = Colors.white);
    canvas.drawCircle(hp, 5, Paint()..color = AppColors.violetDeep);

    final tp = TextPainter(
      text: TextSpan(
        text: highlightLabel,
        style: const TextStyle(
          fontFamily: fontFamily,
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final bw = tp.width + 18;
    final bx = (hp.dx - bw / 2).clamp(0.0, size.width - bw);
    final bubble = RRect.fromRectAndRadius(
      Rect.fromLTWH(bx, 0, bw, 24),
      const Radius.circular(12),
    );
    canvas.drawRRect(bubble, Paint()..color = AppColors.violetDeep);
    tp.paint(canvas, Offset(bx + 9, 12 - tp.height / 2));

    // Axis labels.
    for (var i = 0; i < labels.length && i < values.length; i++) {
      if (labels[i].isEmpty) continue;
      final lp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: TextStyle(
            fontFamily: fontFamily,
            color: i == h ? Colors.white : AppColors.textDim,
            fontSize: 11,
            fontWeight: i == h ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = (at(i).dx - lp.width / 2).clamp(0.0, size.width - lp.width);
      lp.paint(canvas, Offset(x, size.height - lp.height));
    }
  }

  @override
  bool shouldRepaint(_AreaPainter old) => true;
}

/// Big heavy headline in the collage style.
class Headline extends StatelessWidget {
  const Headline(this.text, {super.key, this.size = 40, this.color});

  final String text;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontFamily: fontFamily,
        fontSize: size,
        height: 1.02,
        fontWeight: FontWeight.w700,
        letterSpacing: -size * 0.045,
        color: color ?? Colors.white,
      ),
    );
  }
}

/// One answer: frosted glass with a coloured mark while open, a flat block
/// of its colour once chosen.
class ChoiceCard extends StatelessWidget {
  const ChoiceCard({
    super.key,
    required this.color,
    required this.selected,
    required this.onTap,
    required this.child,
    this.leading,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 14),
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final Widget? leading;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final ink = selected ? AppColors.inkOn(color) : Colors.white;
    final row = Row(
      children: [
        if (leading != null) ...[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: selected
                  ? ink.withValues(alpha: 0.12)
                  : color.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(13),
            ),
            alignment: Alignment.center,
            child: IconTheme.merge(
              data: IconThemeData(color: selected ? ink : color, size: 22),
              child: leading!,
            ),
          ),
          const SizedBox(width: 14),
        ],
        Expanded(
          child: DefaultTextStyle.merge(
            style: TextStyle(color: ink),
            child: child,
          ),
        ),
        const SizedBox(width: 10),
        Icon(
          selected ? Icons.check_circle : Icons.circle_outlined,
          color: selected ? ink : Colors.white38,
        ),
      ],
    );
    return selected
        ? ColorBlock(
            color: color,
            radius: 24,
            padding: padding,
            onTap: onTap,
            child: row,
          )
        : GlassCard(radius: 24, padding: padding, onTap: onTap, child: row);
  }
}
