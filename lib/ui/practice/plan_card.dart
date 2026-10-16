import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/day_plan.dart';
import '../../models/exercise.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/app_view_model.dart';
import '../../viewmodels/plan_view_model.dart';
import '../../viewmodels/timer_view_model.dart';

/// Today's plan, sitting above the timer.
///
/// Optional on purpose. Press Start and play, exactly as before, is the path
/// that has to survive: the app is a timer that tells the truth, not a to-do
/// list. What the plan adds is a ceiling — you cannot write down a day you have
/// not got time for — which is the one thing a guitarist said would have kept
/// him from giving up on his own lists.
class PlanCard extends StatelessWidget {
  const PlanCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plan = context.watch<PlanViewModel>();

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.checklist, color: AppColors.violet, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "Today's plan",
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  plan.isEmpty
                      ? '${plan.budgetMinutes} min free'
                      : '${plan.plannedMinutes}/${plan.budgetMinutes} min',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: Colors.white60),
                ),
              ],
            ),
            if (plan.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Optional. Line up what you mean to play, and it will not let '
                  'you write down more than your day holds.',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: Colors.white60, height: 1.3),
                ),
              )
            else
              for (var i = 0; i < plan.plan.items.length; i++)
                _PlanRow(item: plan.plan.items[i], index: i),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              // Zero padding so the plus sits on the same left edge as the
              // icon and text above it.
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 40),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: plan.remainingMinutes <= 0
                    ? null
                    : () => _addSheet(context),
                icon: const Icon(Icons.add, size: 20),
                label: Text(
                  plan.remainingMinutes <= 0
                      ? 'Your day is full'
                      : 'Add (${plan.remainingMinutes} min left)',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addSheet(BuildContext context) async {
    final planModel = context.read<PlanViewModel>();
    final filter = context.read<AppViewModel>().filter;
    final current = context.read<TimerViewModel>().exercise?.id;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ChangeNotifierProvider<PlanViewModel>.value(
        value: planModel,
        child: _AddToPlanSheet(
          exercises: exercisesFor(filter),
          initialExerciseId: current,
        ),
      ),
    );
  }
}

class _PlanRow extends StatelessWidget {
  const _PlanRow({required this.item, required this.index});

  final PlanItem item;
  final int index;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plan = context.watch<PlanViewModel>();
    final done = plan.isDone(item);
    final name = exerciseById(item.exerciseId)?.name ?? item.exerciseId;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      // Selects the exercise on the timer below; starting is still a deliberate
      // press, never something the plan does on your behalf.
      onTap: () {
        final exercise = exerciseById(item.exerciseId);
        if (exercise == null) return;
        final timer = context.read<TimerViewModel>();
        timer.selectExercise(exercise);
        // Arm the run for what is left of this line, so it ends itself and
        // says so. Starting is still a deliberate press.
        final left = item.minutes - plan.doneMinutesFor(item);
        timer.setTarget(left > 0 ? Duration(minutes: left) : null);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(
              done ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 18,
              color: done ? AppColors.violet : Colors.white24,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: done ? Colors.white54 : Colors.white,
                  decoration: done ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
            Text(
              '${plan.doneMinutesFor(item)}/${item.minutes} min',
              style: theme.textTheme.bodySmall?.copyWith(
                color: done ? AppColors.violet : Colors.white60,
              ),
            ),
            // Trailing edge flush with the "N min free" label above it.
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              alignment: Alignment.centerRight,
              icon: const Icon(Icons.close, size: 16),
              tooltip: 'Remove from plan',
              onPressed: () => context.read<PlanViewModel>().removeAt(index),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddToPlanSheet extends StatefulWidget {
  const _AddToPlanSheet({required this.exercises, this.initialExerciseId});

  final List<Exercise> exercises;

  /// The exercise already on the timer: the likeliest pick, so the sheet opens
  /// ready to add rather than with a disabled button.
  final String? initialExerciseId;

  @override
  State<_AddToPlanSheet> createState() => _AddToPlanSheetState();
}

class _AddToPlanSheetState extends State<_AddToPlanSheet> {
  late String? _exerciseId = widget.initialExerciseId;
  int _minutes = 5;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plan = context.watch<PlanViewModel>();
    final left = plan.remainingMinutes;
    // Only offer lengths that actually fit; a choice that is refused when you
    // press it should not have been offered.
    final choices = [5, 10, 15, 20, 30, 45].where((m) => m <= left).toList();
    final selected = widget.exercises.any((e) => e.id == _exerciseId)
        ? _exerciseId
        : null;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Add to today',
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              '$left min left of your ${plan.budgetMinutes}',
              style:
                  theme.textTheme.bodySmall?.copyWith(color: Colors.white60),
            ),
            const SizedBox(height: 12),
            // Plain rows with a radio glyph rather than RadioListTile, whose
            // built-in radio padding pushed the list in from the title's edge.
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final exercise in widget.exercises)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      minLeadingWidth: 0,
                      horizontalTitleGap: 12,
                      leading: Icon(
                        exercise.id == selected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        size: 22,
                        color: exercise.id == selected
                            ? AppColors.violet
                            : Colors.white38,
                      ),
                      title: Text(exercise.name),
                      // Keeps "selected" in the accessibility tree that the
                      // RadioListTile used to provide.
                      selected: exercise.id == selected,
                      selectedColor: Colors.white,
                      onTap: () => setState(() => _exerciseId = exercise.id),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final minutes in choices)
                  ChoiceChip(
                    label: Text('$minutes min'),
                    selected: _minutes == minutes,
                    onSelected: (_) => setState(() => _minutes = minutes),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: selected == null || !choices.contains(_minutes)
                  ? null
                  : () async {
                      final navigator = Navigator.of(context);
                      await context
                          .read<PlanViewModel>()
                          .add(selected, _minutes);
                      navigator.pop();
                    },
              style:
                  FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              child: const Text('Add to plan'),
            ),
          ],
        ),
      ),
    );
  }
}
