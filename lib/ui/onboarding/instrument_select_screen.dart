import 'package:flutter/material.dart';

import '../../models/instrument.dart';
import '../../theme/app_theme.dart';
import '../widgets/exercise_visuals.dart';
import '../widgets/design_kit.dart';
import 'onboarding_steps.dart';

/// Second onboarding page — choose what to track.
class InstrumentSelectScreen extends StatefulWidget {
  const InstrumentSelectScreen({super.key, required this.onDone});

  final ValueChanged<InstrumentFilter> onDone;

  @override
  State<InstrumentSelectScreen> createState() => _InstrumentSelectScreenState();
}

class _InstrumentSelectScreenState extends State<InstrumentSelectScreen> {
  InstrumentFilter? _selected;

  @override
  Widget build(BuildContext context) {
    return StepScaffold(
      title: 'What instrument do you play?',
      lead:
          'This sets your daily exercises\nYou can add your own later in '
          'Settings, the gear on the timer screen',
      buttonLabel: 'Continue',
      onContinue: _selected == null ? null : () => widget.onDone(_selected!),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final filter in InstrumentFilter.values)
              _InstrumentCard(
                filter: filter,
                selected: _selected == filter,
                onTap: () => setState(() => _selected = filter),
              ),
          ],
        ),
      ),
    );
  }
}

class _InstrumentCard extends StatelessWidget {
  const _InstrumentCard({
    required this.filter,
    required this.selected,
    required this.onTap,
  });

  final InstrumentFilter filter;
  final bool selected;
  final VoidCallback onTap;

  String get _subtitle => switch (filter) {
    InstrumentFilter.guitar => 'Warm-ups, picking, chords, scales, arpeggios',
    InstrumentFilter.bass => 'Dexterity, plucking, scales, arpeggios, groove',
    InstrumentFilter.drums =>
      'Singles, doubles, paradiddles, groove, independence',
    InstrumentFilter.piano =>
      'Scales, arpeggios, finger technique, pieces, sight-reading',
    InstrumentFilter.vocals => 'Vocal warm-ups, breathing, scales, songs',
    InstrumentFilter.other => 'Violin, sax, cello, flute or anything else',
  };

  Color get _color => switch (filter) {
    InstrumentFilter.guitar => AppColors.sun,
    InstrumentFilter.bass => AppColors.violetDeep,
    InstrumentFilter.drums => AppColors.sky,
    InstrumentFilter.piano => AppColors.mint,
    InstrumentFilter.vocals => AppColors.pink,
    InstrumentFilter.other => AppColors.coral,
  };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ChoiceCard(
        color: _color,
        selected: selected,
        onTap: onTap,
        leading: Icon(iconForFilter(filter)),
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              filter.label,
              style: const TextStyle(
                fontFamily: fontFamily,
                fontSize: 26,
                height: 1.05,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.8,
              ),
            ),
            const SizedBox(height: 4),
            Opacity(
              opacity: 0.75,
              child: Text(
                _subtitle,
                style: const TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 13,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
