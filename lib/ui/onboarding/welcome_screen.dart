import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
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
            padding: const EdgeInsets.fromLTRB(28, 40, 28, 12),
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
                const SizedBox(height: 20),
                Text(
                  'You practice.\nBut do you know what\nyou keep skipping?',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 32),
                const _PitchPoint(
                  icon: Icon(Icons.timer_outlined,
                      color: AppColors.violet, size: 24),
                  text: 'Time every session in a single tap.',
                ),
                const _PitchPoint(
                  icon: Icon(Icons.bar_chart_rounded,
                      color: AppColors.violet, size: 24),
                  text:
                      'Every 7 days, a visual report shows what you played — and the '
                      'gaps you keep avoiding.',
                ),
                const _PitchPoint(
                  icon: BeatsNote(size: 24),
                  text:
                      'Earn Beats for every minute and unlock rewards as you grow.',
                ),
                const SizedBox(height: 36),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Text(
                    // Said up front: a "free" promise here followed by a
                    // paywall on day 8 is the kind of surprise that ends up
                    // in a one-star review.
                    'No account, no ads — your practice stays on your phone. '
                    'Everything is open for 7 days, then a one-time unlock '
                    'keeps the reports. The timer stays free.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Colors.white70,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 8, 28, 28),
          child: FilledButton(
            onPressed: onNext,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
            ),
            child: const Text('Get started'),
          ),
        ),
      ],
    );
  }
}

class _PitchPoint extends StatelessWidget {
  const _PitchPoint({required this.icon, required this.text});

  final Widget icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 26, child: Center(child: icon)),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(color: Colors.white, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }
}
