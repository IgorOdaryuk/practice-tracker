import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../widgets/design_kit.dart';
import '../widgets/reward_glyphs.dart';

/// First onboarding page — the pitch. Short, and aimed at the real pain:
/// players repeat what's comfortable and never see what they skip.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.onNext});

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // The pitch scrolls, the call to action does not: on a tall phone a single
    // scroll view left a quarter of the screen empty under the button, and on a
    // small one the button fell below the fold. Pinning it fixes both.
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 32, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PRACTICE JOURNAL',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: AppColors.violet,
                    letterSpacing: 3,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                const Headline(
                  'You practice\nBut do you know what you keep skipping?',
                  size: 44,
                ),
                const SizedBox(height: 28),
                // Sky, not the violet of Get started: the first card read as
                // a second button stuck to the real one.
                const _PitchPoint(
                  color: AppColors.sky,
                  icon: Icon(Icons.timer_outlined, size: 26),
                  text: 'Time every session in a single tap',
                ),
                const _PitchPoint(
                  color: AppColors.lime,
                  icon: Icon(Icons.bar_chart_rounded, size: 26),
                  text:
                      'A weekly report shows what you practiced and what you keep skipping',
                ),
                const _PitchPoint(
                  color: AppColors.coral,
                  icon: BeatsCoin(size: 28),
                  text:
                      'Earn Beats for every minute and unlock rewards as you grow',
                ),
                const SizedBox(height: 10),
                GlassCard(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    // Said up front: a "free" promise here followed by a
                    // paywall on day 8 is the kind of surprise that ends up
                    // in a one-star review.
                    'No account, no ads, your practice stays on your phone\n'
                    'Everything is free for 7 days, then a one-time purchase '
                    'keeps the calendar and full history\nThe timer and '
                    "this week's report are always free",
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.textDim,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: FilledButton(
            onPressed: onNext,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(58),
            ),
            child: const Text('Get started'),
          ),
        ),
      ],
    );
  }
}

class _PitchPoint extends StatelessWidget {
  const _PitchPoint({
    required this.icon,
    required this.text,
    required this.color,
  });

  final Widget icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ColorBlock(
        color: color,
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        child: Row(
          children: [
            // The dark ink of every bright block, on all three cards.
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 19,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: AppColors.navyDeep,
                ),
              ),
            ),
            const SizedBox(width: 14),
            IconTheme.merge(
              data: const IconThemeData(color: AppColors.navyDeep),
              child: icon,
            ),
          ],
        ),
      ),
    );
  }
}
