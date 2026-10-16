import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/rewards.dart';
import '../../theme/app_theme.dart';
import '../../utils/duration_format.dart';
import '../../utils/number_format.dart';
import '../../viewmodels/rewards_view_model.dart';
import '../widgets/reward_glyphs.dart';

/// Rewards tab: Beats balance, progress to the next tier, and the reward ladder.
class RewardsScreen extends StatelessWidget {
  const RewardsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rewards = context.watch<RewardsViewModel>();

    return Scaffold(
      appBar: AppBar(title: const Text('Rewards')),
      body: RefreshIndicator(
        onRefresh: rewards.load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            _BeatsHeader(rewards: rewards),
            const SizedBox(height: 28),
            Text(
              'REWARD LADDER',
              style: theme.textTheme.labelLarge
                  ?.copyWith(color: AppColors.violet, letterSpacing: 2),
            ),
            const SizedBox(height: 12),
            for (final tier in kRewardTiers)
              _TierRow(tier: tier, unlocked: rewards.isUnlocked(tier)),
          ],
        ),
      ),
    );
  }
}

class _BeatsHeader extends StatelessWidget {
  const _BeatsHeader({required this.rewards});

  final RewardsViewModel rewards;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final next = rewards.nextTier;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.violetDeep.withValues(alpha: 0.55),
            AppColors.magenta.withValues(alpha: 0.3),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const BeatsNote(size: 40),
              const SizedBox(width: 10),
              Text(
                groupThousands(rewards.beats),
                style: theme.textTheme.displaySmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: 8),
              Text('Beats',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(color: Colors.white70)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${rewards.totalTime.compact} practiced all-time',
            style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white70),
          ),
          if (next != null) ...[
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: rewards.progressToNext,
                minHeight: 8,
                backgroundColor: Colors.white24,
                valueColor:
                    const AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
            const SizedBox(height: 8),
            // Wrap, not Row: at large system text the tier name would
            // otherwise run off the card.
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${groupThousands(next.beats - rewards.beats)} Beats to ',
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white, fontWeight: FontWeight.w600),
                ),
                TierGlyph(glyph: next.glyph, lit: true, size: 16),
                const SizedBox(width: 4),
                Text(
                  next.name,
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TierRow extends StatelessWidget {
  const _TierRow({required this.tier, required this.unlocked});

  final RewardTier tier;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: unlocked ? AppColors.violet : AppColors.cardBorder,
          ),
        ),
        child: Row(
          children: [
            TierGlyph(glyph: tier.glyph, lit: unlocked, size: 32),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tier.name,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: unlocked ? Colors.white : Colors.white70,
                    ),
                  ),
                  Row(
                    children: [
                      const BeatsNote(size: 13, color: Colors.white60),
                      const SizedBox(width: 4),
                      Text(
                        groupThousands(tier.beats),
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: Colors.white60),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Icon(
              unlocked ? Icons.check_circle : Icons.lock_outline,
              color: unlocked ? AppColors.violet : Colors.white38,
            ),
          ],
        ),
      ),
    );
  }
}
