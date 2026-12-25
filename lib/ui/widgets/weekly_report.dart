import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/exercise.dart';
import '../../models/instrument.dart';
import '../../theme/app_theme.dart';
import '../../utils/duration_format.dart';
import '../../viewmodels/plan_view_model.dart';
import '../../viewmodels/report_view_model.dart';
import 'exercise_names.dart';

/// The exercises this week's report is about.
///
/// The built-in ones are always listed, played or not: they are the daily set
/// and the "not yet" tag is the point. The user's own are a personal library of
/// up to twenty, not a daily duty, so one is listed only once it was played
/// this week or stands in today's plan. A tester added an exercise in Settings
/// and found it in her statistics without having played or planned it.
/// A removed exercise played this week keeps its line, under its old name.
List<Exercise> exercisesInReport(
  InstrumentFilter filter, {
  required int Function(String id) secondsFor,
  required Set<String> planned,
}) {
  bool shown(Exercise e) =>
      !isCustomExercise(e.id) || secondsFor(e.id) > 0 || planned.contains(e.id);
  return [
    for (final e in exercisesFor(filter))
      if (shown(e)) e,
    for (final e in retiredExercises)
      if (countsFor(filter, e) && secondsFor(e.id) > 0) e,
  ];
}

/// The weekly graph: one horizontal bar per exercise in the chosen instrument's
/// catalogue. Practiced exercises fill proportionally; untouched ones show a
/// "gap" tag so the user sees exactly what they skipped.
class WeeklyReport extends StatelessWidget {
  const WeeklyReport({super.key, required this.filter});

  final InstrumentFilter filter;

  @override
  Widget build(BuildContext context) {
    watchExerciseNames(context);
    final report = context.watch<ReportViewModel>();
    final exercises = exercisesInReport(
      filter,
      secondsFor: report.secondsFor,
      planned: {
        for (final line in context.watch<PlanViewModel>().plan.items)
          line.exerciseId,
      },
    );
    final maxSeconds = report.maxSeconds;

    return Column(
      children: [
        for (final exercise in exercises)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: _ExerciseBar(
              name: exercise.name,
              exerciseId: exercise.id,
              seconds: report.secondsFor(exercise.id),
              maxSeconds: maxSeconds,
            ),
          ),
      ],
    );
  }
}

class _ExerciseBar extends StatelessWidget {
  const _ExerciseBar({
    required this.name,
    required this.exerciseId,
    required this.seconds,
    required this.maxSeconds,
  });

  final String name;
  final String exerciseId;
  final int seconds;
  final int maxSeconds;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final practiced = seconds > 0;
    final fraction = maxSeconds > 0 ? seconds / maxSeconds : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: practiced ? Colors.white : AppColors.textDim,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (practiced)
              Text(
                Duration(seconds: seconds).compact,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: AppColors.violet,
                  fontWeight: FontWeight.w700,
                ),
              )
            else
              const _GapTag(),
          ],
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Stack(
                children: [
                  Container(height: 12, width: width, color: Colors.white10),
                  if (practiced)
                    Container(
                      height: 12,
                      width: (width * fraction).clamp(12.0, width),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(colors: AppColors.barFill),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _GapTag extends StatelessWidget {
  const _GapTag();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.gap.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gap.withValues(alpha: 0.5)),
      ),
      // "gap" read as jargon to a tester; this is an exercise not played yet.
      child: Text(
        'not played',
        style: TextStyle(
          color: AppColors.gap,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
