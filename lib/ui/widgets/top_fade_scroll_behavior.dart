import 'package:flutter/material.dart';

/// Every vertical list in the app fades its top edge once it is scrolled and
/// its bottom edge while more is below, so
/// content slides softly under the bar instead of being cut off in a hard
/// line. A tester saw that line on every page. At rest nothing fades.
class TopFadeScrollBehavior extends MaterialScrollBehavior {
  const TopFadeScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    final inner = super.buildOverscrollIndicator(context, child, details);
    if (details.direction != AxisDirection.down) return inner;
    return _TopFade(child: inner);
  }
}

class _TopFade extends StatefulWidget {
  const _TopFade({required this.child});

  final Widget child;

  @override
  State<_TopFade> createState() => _TopFadeState();
}

class _TopFadeState extends State<_TopFade> {
  static const _topHeight = 32.0;
  static const _bottomHeight = 44.0;
  double _top = 0;
  double _bottom = 0;

  // The indicator wraps the Scrollable from outside, so its position is not
  // reachable by lookup: listen to what the list reports instead.
  bool _onMetrics(ScrollMetrics m) {
    if (!m.hasPixels || !m.hasContentDimensions) return false;
    final top = ((m.pixels - m.minScrollExtent) / _topHeight).clamp(0.0, 1.0);
    final bottom = ((m.maxScrollExtent - m.pixels) / _bottomHeight).clamp(
      0.0,
      1.0,
    );
    if (top != _top || bottom != _bottom) {
      setState(() {
        _top = top;
        _bottom = bottom;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    // Always wrapped: swapping the mask in and out would rebuild the list and
    // throw away its scroll position.
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => n.depth == 0 && _onMetrics(n.metrics),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => n.depth == 0 && _onMetrics(n.metrics),
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) {
            final top = (_topHeight / rect.height).clamp(0.0, 0.5);
            final bottom = 1 - (_bottomHeight / rect.height).clamp(0.0, 0.5);
            return LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 1 - _top),
                Colors.black,
                Colors.black,
                Colors.black.withValues(alpha: 1 - _bottom),
              ],
              stops: [0.0, top, bottom, 1.0],
            ).createShader(rect);
          },
          child: widget.child,
        ),
      ),
    );
  }
}
