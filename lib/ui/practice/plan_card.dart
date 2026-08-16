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
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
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
                      ?.copyWith(color: Colors.white38, height: 1.3),
                ),
              )
            else
              for (var i = 0; i < plan.plan.items.length; i++)
                _PlanRow(item: plan.plan.items[i], index: i),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: plan.remainingMinutes <= 0
                    ? null
                    : () => _addSheet(context),
                icon: const Icon(Icons.add, size: 18),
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
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1B0F38),
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => ChangeNotifierProvider<PlanViewModel>.value(
        value: planModel,
        child: _AddToPlanSheet(exercises: exercisesFor(filter)),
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
              '${plan.doneMinutesFor(item)}/${item.minutes}m',
              style: theme.textTheme.bodySmall?.copyWith(
                color: done ? AppColors.violet : Colors.white60,
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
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
  const _AddToPlanSheet({required this.exercises});

  final List<Exercise> exercises;

  @override
  State<_AddToPlanSheet> createState() => _AddToPlanSheetState();
}

class _AddToPlanSheetState extends State<_AddToPlanSheet> {
  String? _exerciseId;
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
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: RadioGroup<String>(
                groupValue: selected,
                onChanged: (value) => setState(() => _exerciseId = value),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final exercise in widget.exercises)
                      RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: exercise.id,
                        title: Text(exercise.name),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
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
