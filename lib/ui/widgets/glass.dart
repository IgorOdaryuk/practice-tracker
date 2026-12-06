import 'dart:ui';

import 'package:flutter/material.dart';

/// Frosted see-through chip for the top bar buttons: a tester asked for the
/// glass look of the buttons in Ninety Mornings. The page shows through,
/// blurred, so whatever scrolls under the bar stays readable around them.
class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.circle = false});

  final Widget child;
  final bool circle;

  static const double height = 40;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(height / 2);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          // The pill grows with large system text instead of clipping it.
          height: circle ? height : null,
          width: circle ? height : null,
          constraints: circle ? null : const BoxConstraints(minHeight: height),
          alignment: circle ? Alignment.center : null,
          padding: circle
              ? null
              : const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: radius,
            border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Round glass icon button for app bar actions.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          label: tooltip,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onPressed,
            // 44 pt tap area around the 40 pt circle.
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Glass(
                circle: true,
                child: Icon(icon, size: 22, color: Colors.white),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
