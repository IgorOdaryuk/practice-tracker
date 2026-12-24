import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/rewards.dart';
import '../../theme/app_theme.dart';
import '../../utils/duration_format.dart';
import '../../utils/number_format.dart';
import '../../viewmodels/rewards_view_model.dart';
import '../widgets/design_kit.dart';
import '../widgets/reward_glyphs.dart';

/// Rewards tab: Beats balance, progress to the next tier, and the reward ladder.
class RewardsScreen extends StatelessWidget {
  const RewardsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final rewards = context.watch<RewardsViewModel>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rewards'),
        titleSpacing: kPagePadding,
      ),
      body: RefreshIndicator(
        onRefresh: rewards.load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(kPagePadding, 4, kPagePadding, 28),
          children: [
            _BeatsHeader(rewards: rewards),
            const SizedBox(height: 28),
            // The small label of the Report cards ('Minutes a day',
            // 'Practiced'), not a shouting caps heading.
            Text('Reward ladder', style: cardLabelStyle(context)),
            const SizedBox(height: 12),
            for (var i = 0; i < kRewardTiers.length; i++)
              _TierRow(
                tier: kRewardTiers[i],
                unlocked: rewards.isUnlocked(kRewardTiers[i]),
                color: AppColors.blocks[(i + 1) % AppColors.blocks.length],
              ),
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

    return ColorBlock(
      color: AppColors.violetDeep,
      radius: 32,
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const BeatsCoin(size: 50),
              const SizedBox(width: 10),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Headline(groupThousands(rewards.beats), size: 58),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Beats',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: Colors.white70,
                ),
              ),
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
                minHeight: 12,
                backgroundColor: Colors.white24,
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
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
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TierGlyph(glyph: next.glyph, lit: true, size: 16),
                const SizedBox(width: 4),
                Text(
                  next.name,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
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
  const _TierRow({
    required this.tier,
    required this.unlocked,
    required this.color,
  });

  final RewardTier tier;
  final bool unlocked;

  /// The tier's own block colour, shown once it is unlocked.
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // One dark ink on every unlocked card: by luminance the coral and sky
    // cards came out white and the rest black, and a tester asked why.
    const ink = AppColors.navyDeep;
    final content = Row(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: unlocked
                ? AppColors.navyDeep
                : Colors.white.withValues(alpha: 0.06),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: TierGlyph(glyph: tier.glyph, lit: unlocked, size: 30),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tier.name,
                style: TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 22,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                  color: unlocked ? ink : Colors.white,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  // The coin from the balance above, so the price reads as
                  // Beats without the word.
                  const BeatsCoin(size: 15),
                  const SizedBox(width: 5),
                  Text(
                    groupThousands(tier.beats),
                    semanticsLabel: '${groupThousands(tier.beats)} Beats',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: unlocked
                          ? ink.withValues(alpha: 0.75)
                          : AppColors.textDim,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Icon(
          unlocked ? Icons.check_circle : Icons.lock_outline,
          color: unlocked ? ink : Colors.white38,
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: unlocked
          ? ColorBlock(
              color: color,
              padding: const EdgeInsets.all(14),
              child: content,
            )
          : GlassCard(
              radius: 28,
              padding: const EdgeInsets.all(14),
              child: content,
            ),
    );
  }
}
