import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/settings_service.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/plan_view_model.dart';
import '../../viewmodels/streak_view_model.dart';
import '../widgets/design_kit.dart';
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

    return GlassCard(
      tint: AppColors.violetDeep,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Drawn, not an emoji: the same gradient language as the app
              // mark, and an unlit outline reads "not started yet" without
              // borrowing a random green leaf from the system font.
              StreakFlame(lit: current > 0, size: 46),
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
                          style: const TextStyle(
                            fontFamily: fontFamily,
                            fontSize: 48,
                            height: 1,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -2,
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
                          ? 'Practice today to start one'
                          // The best streak has its own tile right below.
                          : 'Days in a row at your daily goal',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.textDim,
                      ),
                    ),
                  ],
                ),
              ),
              if (metToday)
                const Pill(
                  label: 'done',
                  icon: Icons.check_circle,
                  color: AppColors.lime,
                  filled: true,
                ),
            ],
          ),
          const SizedBox(height: 10),
          _GoalProgress(streak: streak),
        ],
      ),
    );
  }
}

class _GoalProgress extends StatelessWidget {
  const _GoalProgress({required this.streak});

  final StreakViewModel streak;

  @override
  Widget build(BuildContext context) {
    final label = cardLabelStyle(context);
    final todayMin = (streak.todaySeconds / 60).floor();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The whole row opens the goal sheet: a wide target without the 44pt
        // square that used to make this row twice as tall as its text.
        Tooltip(
          message: 'Change daily goal',
          child: InkWell(
            onTap: () => _editGoal(context, streak),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Text('Today', style: label),
                  const Spacer(),
                  Text.rich(
                    TextSpan(
                      text: '$todayMin',
                      style: label?.copyWith(color: Colors.white),
                      children: [
                        TextSpan(
                          text: ' / ${streak.goalMinutes} min',
                          style: label,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.tune, size: 18, color: AppColors.violet),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return Stack(
                children: [
                  Container(height: 12, width: width, color: Colors.white10),
                  Container(
                    height: 12,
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

  Future<void> _editGoal(BuildContext context, StreakViewModel streak) =>
      editDailyGoal(context, streak);
}

/// The daily-goal sheet, shared by the Report card and the Practice screen so
/// the goal can be set where you practice.
Future<void> editDailyGoal(BuildContext context, StreakViewModel streak) async {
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
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  plan.plannedMinutes > presets.first
                      ? 'How long you aim to practice each day\n'
                            "Today's plan already has ${plan.plannedMinutes} min. "
                            'Remove exercises from it to go lower'
                      : 'How long you aim to practice each day',
                  style: const TextStyle(color: Colors.white60),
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
                        // Below what today's plan already holds would leave
                        // planned lines with no room: a tester did that and
                        // did not know what to do with them.
                        onSelected: min < plan.plannedMinutes
                            ? null
                            : (_) => Navigator.pop(context, min),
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
