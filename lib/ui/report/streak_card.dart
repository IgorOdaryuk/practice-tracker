import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/settings_service.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/plan_view_model.dart';
import '../../viewmodels/streak_view_model.dart';
import '../widgets/streak_flame.dart';

/// The habit hero: current streak, best streak, and today's progress toward the
/// daily goal — with a tap target to change the goal.
class StreakCard extends StatelessWidget {
  const StreakCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final streak = context.watch<StreakViewModel>();
    final current = streak.currentStreak;
    final metToday = streak.goalMetToday;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Drawn, not an emoji: the same gradient language as the app
                // mark, and an unlit outline reads "not started yet" without
                // borrowing a random green leaf from the system font.
                StreakFlame(lit: current > 0, size: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '$current',
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'day streak',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        current == 0
                            ? 'Practice today to start one.'
                            : 'Best: ${streak.longestStreak} '
                                  '${streak.longestStreak == 1 ? 'day' : 'days'}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white54,
                        ),
                      ),
                    ],
                  ),
                ),
                if (metToday)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.violetDeep.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.violet.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.check_circle,
                          size: 14,
                          color: AppColors.violet,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'done',
                          style: TextStyle(
                            color: AppColors.violet,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            _GoalProgress(streak: streak),
          ],
        ),
      ),
    );
  }
}

class _GoalProgress extends StatelessWidget {
  const _GoalProgress({required this.streak});

  final StreakViewModel streak;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final todayMin = (streak.todaySeconds / 60).floor();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'TODAY',
              style: theme.textTheme.labelSmall?.copyWith(
                color: Colors.white60,
                letterSpacing: 2,
              ),
            ),
            const Spacer(),
            Text(
              '$todayMin / ${streak.goalMinutes} min',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 8),
            // 44pt target, per the HIG: the 16pt glyph alone was a 24pt
            // hit area and easy to miss.
            IconButton(
              tooltip: 'Change daily goal',
              onPressed: () => _editGoal(context, streak),
              icon: const Icon(Icons.tune, size: 18, color: AppColors.violet),
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              padding: EdgeInsets.zero,
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return Stack(
                children: [
                  Container(height: 10, width: width, color: Colors.white10),
                  Container(
                    height: 10,
                    width: (width * streak.todayProgress).clamp(0.0, width),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(colors: AppColors.barFill),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _editGoal(BuildContext context, StreakViewModel streak) async {
    const presets = SettingsService.dailyGoalChoicesMinutes;
    final plan = context.read<PlanViewModel>();
    final chosen = await showModalBottomSheet<int>(
      context: context,
      builder: (context) {
        return SizedBox(
          width: double.infinity,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Daily goal',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'How long you aim to practice each day.',
                    style: TextStyle(color: Colors.white60),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final min in presets)
                        ChoiceChip(
                          label: Text('$min min'),
                          selected: streak.goalMinutes == min,
                          onSelected: (_) => Navigator.pop(context, min),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (chosen == null) return;
    await streak.setGoalMinutes(chosen);
    // Today's plan is budgeted against the same number.
    await plan.refresh();
  }
}
