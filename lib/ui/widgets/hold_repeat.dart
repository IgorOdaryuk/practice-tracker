import 'dart:async';

import 'package:flutter/material.dart';

/// Makes a button repeat while it is held: a tap steps once, holding steps again
/// and again until the finger lifts.
///
/// A tester held + on the metronome and nothing changed: a "Faster" tooltip came
/// up instead, and its long press vibration made iOS turn the music down that
/// he was playing along to. So there is no tooltip and no long press feedback
/// here; [label] is what a screen reader says.
class HoldRepeat extends StatefulWidget {
  const HoldRepeat({
    super.key,
    required this.label,
    required this.onStep,
    required this.onRelease,
    required this.builder,
  });

  final String label;

  /// One step while held. The tap itself is the button's own onPressed.
  final VoidCallback onStep;

  /// The finger lifted after a hold.
  final VoidCallback onRelease;

  /// Builds the button; give it [onLongPress] as its long press handler and
  /// switch its feedback off.
  final Widget Function(BuildContext context, VoidCallback onLongPress) builder;

  static const Duration every = Duration(milliseconds: 140);

  @override
  State<HoldRepeat> createState() => _HoldRepeatState();
}

class _HoldRepeatState extends State<HoldRepeat> {
  Timer? _timer;

  void _start() {
    if (_timer != null) return;
    widget.onStep();
    _timer = Timer.periodic(HoldRepeat.every, (_) => widget.onStep());
  }

  void _stop() {
    if (_timer == null) return;
    _timer!.cancel();
    _timer = null;
    widget.onRelease();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.label,
      button: true,
      child: Listener(
        onPointerUp: (_) => _stop(),
        onPointerCancel: (_) => _stop(),
        child: widget.builder(context, _start),
      ),
    );
  }
}
