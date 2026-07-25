import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/bass_roadmap.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/app_view_model.dart';
import '../widgets/beats_pill.dart';

/// "Your Path" tab: the roadmap built from the chosen goal + years, as an
/// ordered list of stages. The first stage is highlighted as what to work on now.
class YourPathScreen extends StatelessWidget {
  const YourPathScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppViewModel>();
    final goal = app.goalId == null ? null : goalById(app.goalId!);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Your path'),
        actions: const [BeatsPill()],
      ),
      body: goal == null
          ? const _NoGoal()
          : _Roadmap(goal: goal, years: app.years),
    );
  }
}

class _Roadmap extends StatelessWidget {
  const _Roadmap({required this.goal, required this.years});

  final BassGoal goal;
  final int years;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final level = experienceFromYears(years);
    final stages = buildRoadmap(goal, level);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          goal.label,
          style:
              theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          '${_levelLabel(level)} · ${stages.length} stages',
          style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white60),
        ),
        const SizedBox(height: 24),
        for (var i = 0; i < stages.length; i++)
          _StageTile(
            index: i + 1,
            stage: stages[i],
            isCurrent: i == 0,
            isLast: i == stages.length - 1,
          ),
      ],
    );
  }

  String _levelLabel(ExperienceLevel level) => switch (level) {
        ExperienceLevel.beginner => 'Beginner',
        ExperienceLevel.intermediate => 'Intermediate',
        ExperienceLevel.advanced => 'Advanced',
      };
}

class _StageTile extends StatelessWidget {
  const _StageTile({
    required this.index,
    required this.stage,
    required this.isCurrent,
    required this.isLast,
  });

  final int index;
  final RoadmapStage stage;
  final bool isCurrent;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Timeline rail: numbered node + connecting line.
          Column(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isCurrent
                      ? AppColors.violetDeep
                      : AppColors.card,
                  border: Border.all(
                    color: isCurrent ? AppColors.violet : AppColors.cardBorder,
                    width: isCurrent ? 2 : 1,
                  ),
                ),
                child: Text(
                  '$index',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isCurrent ? Colors.white : Colors.white54,
                  ),
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(width: 2, color: AppColors.cardBorder),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          stage.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      if (isCurrent)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.violetDeep.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: AppColors.violet.withValues(alpha: 0.6)),
                          ),
                          child: Text(
                            'now',
                            style: TextStyle(
                              color: AppColors.violet,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  for (final item in stage.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        '· $item',
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: Colors.white70),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoGoal extends StatelessWidget {
  const _NoGoal();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Text(
          'No goal set yet.',
          style: theme.textTheme.titleMedium?.copyWith(color: Colors.white60),
        ),
      ),
    );
  }
}
