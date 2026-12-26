import '../widgets/hold_repeat.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../viewmodels/metronome_view_model.dart';
import '../widgets/design_kit.dart';
import '../widgets/gradient_background.dart';

/// Set the tempo, press play, put the phone down.
///
/// Free, and it stays free: it is a tool, not a record of anything, and a
/// practice app that charges for a metronome is one people keep a second app
/// open beside.
class MetronomeScreen extends StatelessWidget {
  const MetronomeScreen({super.key});

  /// Named so the page guard in main.dart lets the click run here.
  static const routeName = 'metronome';

  @override
  Widget build(BuildContext context) {
    final metronome = context.watch<MetronomeViewModel>();

    // Own opaque backdrop so this pushed route covers the screen behind it
    // during the navigation transition.
    return GradientBackground(
      animate: false,
      child: Scaffold(
        appBar: AppBar(title: const Text('Metronome')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Column(
              children: [
                // Tempo and bar size as one centred block: with only the tempo
                // expanded, a 6.9" screen opened a ~400px hole between the
                // slider and the beats-per-bar chips.
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _Tempo(metronome: metronome),
                          const SizedBox(height: 32),
                          _BeatsPerBar(metronome: metronome),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                if (metronome.error != null) ...[
                  Text(
                    "The metronome couldn't start\nClose the app fully and try "
                    'again',
                    textAlign: TextAlign.center,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: AppColors.gap),
                  ),
                  const SizedBox(height: 12),
                ],
                FilledButton(
                  onPressed: metronome.toggle,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(60),
                    backgroundColor: metronome.playing ? AppColors.coral : null,
                  ),
                  child: Text(metronome.playing ? 'Stop' : 'Start'),
                ),
                const SizedBox(height: 12),
                Text(
                  "Plays through the speaker, even when your phone is on silent\nBluetooth headphones add a small delay. That's the headphones, not the app",
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textDim,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tempo extends StatelessWidget {
  const _Tempo({required this.metronome});

  final MetronomeViewModel metronome;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // The arc shows where the tempo sits on the slider's 40 to 240 range.
        ArcProgress(
          progress: (metronome.bpm - 40) / 200,
          height: 220,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                child: Text(
                  '${metronome.bpm}',
                  style: const TextStyle(
                    fontFamily: fontFamily,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    fontSize: 92,
                    height: 1,
                    letterSpacing: -4,
                  ),
                ),
              ),
              Text(
                'BPM',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: AppColors.violet,
                  letterSpacing: 4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Nudge(label: '−5', by: -5, metronome: metronome),
            _Nudge(label: '−1', by: -1, metronome: metronome),
            const SizedBox(width: 16),
            _Nudge(label: '+1', by: 1, metronome: metronome),
            _Nudge(label: '+5', by: 5, metronome: metronome),
          ],
        ),
        const SizedBox(height: 8),
        Slider(
          // The buttons go past the slider's ends; the knob then rests at
          // the end instead of asserting (it crashed debug builds above 240).
          value: metronome.bpm.clamp(40, 240).toDouble(),
          // The full 20–300 range would make every useful tempo a hair's width
          // apart; 40–240 is where practice actually happens, and the buttons
          // still reach the ends.
          min: 40,
          max: 240,
          onChanged: (value) => metronome.setBpm(value.round()),
        ),
      ],
    );
  }
}

class _Nudge extends StatelessWidget {
  const _Nudge({
    required this.label,
    required this.by,
    required this.metronome,
  });

  final String label;
  final int by;
  final MetronomeViewModel metronome;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      // Held, it keeps stepping, the same as + and - on the practice screen.
      child: HoldRepeat(
        label: by < 0 ? 'Slower by ${-by}' : 'Faster by $by',
        onStep: () => metronome.nudge(by, restart: false),
        onRelease: metronome.settle,
        builder: (context, onLongPress) => OutlinedButton(
          onPressed: () => metronome.nudge(by),
          onLongPress: onLongPress,
          style: OutlinedButton.styleFrom(
            enableFeedback: false,
            minimumSize: const Size(60, 48),
            padding: EdgeInsets.zero,
            foregroundColor: Colors.white,
            backgroundColor: Colors.white.withValues(alpha: 0.07),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
            shape: const StadiumBorder(),
          ),
          child: Text(label),
        ),
      ),
    );
  }
}

class _BeatsPerBar extends StatelessWidget {
  const _BeatsPerBar({required this.metronome});

  final MetronomeViewModel metronome;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          'BEATS PER BAR',
          style: theme.textTheme.labelMedium?.copyWith(
            color: AppColors.textDim,
            fontWeight: FontWeight.w700,
            letterSpacing: 2,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          alignment: WrapAlignment.center,
          children: [
            // 1 is the "no accent" mode: a bare tick on every beat, for when
            // the music's bar line and the click's shouldn't be tied together.
            for (final beats in const [1, 2, 3, 4])
              ChoiceChip(
                label: Text(beats == 1 ? 'No accent' : '$beats'),
                selected: metronome.beatsPerBar == beats,
                onSelected: (_) => metronome.setBeatsPerBar(beats),
              ),
          ],
        ),
      ],
    );
  }
}
