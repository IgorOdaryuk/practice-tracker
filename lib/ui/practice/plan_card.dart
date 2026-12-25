import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'practice_screen.dart' show BestTempo;

import '../../models/day_plan.dart';
import '../../models/exercise.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/app_view_model.dart';
import '../../viewmodels/metronome_view_model.dart';
import '../../viewmodels/plan_view_model.dart';
import '../../viewmodels/timer_view_model.dart';
import '../widgets/design_kit.dart';
import '../widgets/exercise_visuals.dart';
import '../widgets/exercise_names.dart';

/// Today's plan, sitting above the timer.
///
/// Optional on purpose. Press Start and play, exactly as before, is the path
/// that has to survive: the app is a timer that tells the truth, not a to-do
/// list. What the plan adds is a ceiling — you cannot write down a day you have
/// not got time for — which is the one thing a guitarist said would have kept
/// him from giving up on his own lists.
class PlanCard extends StatelessWidget {
  const PlanCard({super.key, this.onChange});

  /// Opens the exercise picker; shown as Change inside the open plan line.
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    watchExerciseNames(context);
    final theme = Theme.of(context);
    final plan = context.watch<PlanViewModel>();

    return GlassCard(
      // 8 here and 10 inside each part: a plan line is as wide as its outline,
      // so the press highlight and the outline of the picked line are one
      // shape (the highlight used to be 10 narrower on each side, and picking
      // a line made it jump).
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 10),
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: _inset,
            child: Row(
              children: [
                const Icon(Icons.checklist, color: AppColors.lime, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "Today's plan",
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  plan.isEmpty
                      ? '${plan.budgetMinutes} min open'
                      : '${plan.plannedMinutes}/${plan.budgetMinutes} min',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: AppColors.lime,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (plan.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
              child: Text(
                "Optional: plan what you want to practice\nYou can't plan more than your daily goal",
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.textDim,
                  height: 1.35,
                ),
              ),
            )
          else
            for (var i = 0; i < plan.plan.items.length; i++)
              _PlanRow(item: plan.plan.items[i], index: i, onChange: onChange),
          const SizedBox(height: 6),
          Padding(
            padding: _inset,
            child: Align(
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
          ),
        ],
      ),
    );
  }

  static const EdgeInsets _inset = EdgeInsets.symmetric(horizontal: 10);

  Future<void> _addSheet(BuildContext context) async {
    final planModel = context.read<PlanViewModel>();
    final filter = context.read<AppViewModel>().filter;
    final timer = context.read<TimerViewModel>();
    final metronome = context.read<MetronomeViewModel>();
    final current = timer.exercise?.id;
    await planModel.refreshIfNewDay();
    if (!context.mounted) return;
    final added = await showModalBottomSheet<String>(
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
    // What was just planned goes on the timer, unless the timer already holds
    // a line of the plan. Otherwise the exercise picked before stayed in its
    // own card under the plan, and a tester could not tell what that card was
    // for or why it vanished later.
    if (added == null || timer.status != TimerStatus.idle) return;
    final items = planModel.plan.items;
    if (items.any((i) => i.exerciseId == current)) return;
    final exercise = exerciseById(added);
    if (exercise == null) return;
    if (metronome.playing && current != added) metronome.stop();
    timer.selectExercise(exercise);
    final line = items.firstWhere((i) => i.exerciseId == added);
    final left = line.minutes - planModel.doneMinutesFor(line);
    timer.setTarget(left > 0 ? Duration(minutes: left) : null);
  }
}

class _PlanRow extends StatelessWidget {
  const _PlanRow({required this.item, required this.index, this.onChange});

  final PlanItem item;
  final int index;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plan = context.watch<PlanViewModel>();
    final done = plan.isDone(item);
    final exercise = exerciseById(item.exerciseId);
    final name = exerciseName(item.exerciseId);
    // The picked line is the one on the timer: outlined and opened so it is
    // plain which exercise Start will run.
    final picked =
        context.watch<TimerViewModel>().exercise?.id == item.exerciseId;

    // The outline is drawn around the line, not by padding it: padding the
    // picked line slid its text sideways while the outline faded in, and a
    // tester saw the words drive into place.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedContainer(
                key: ValueKey('plan-outline-${item.exerciseId}'),
                duration: const Duration(milliseconds: 180),
                decoration: BoxDecoration(
                  color: picked
                      ? AppColors.violet.withValues(alpha: 0.12)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: picked ? AppColors.violet : Colors.transparent,
                    width: 1.4,
                  ),
                ),
              ),
            ),
          ),
          _body(context, theme, plan, done, exercise, name, picked),
        ],
      ),
    );
  }

  Widget _body(
    BuildContext context,
    ThemeData theme,
    PlanViewModel plan,
    bool done,
    Exercise? exercise,
    String name,
    bool picked,
  ) {
    // The user's own exercises have no description, so the picked line does
    // not open below: Change sits in the row itself (aeris 25.12, the opened
    // line was an empty block with Change in a corner).
    final compact = exercise != null && exercise.blurb.isEmpty;
    return InkWell(
      key: ValueKey('plan-line-${item.exerciseId}'),
      // Same corners and the same box as the outline around the picked line.
      borderRadius: BorderRadius.circular(14),
      // Selects the exercise on the timer below; starting is still a deliberate
      // press, never something the plan does on your behalf.
      onTap: () {
        final exercise = exerciseById(item.exerciseId);
        if (exercise == null) return;
        final timer = context.read<TimerViewModel>();
        // A click left running from the last line would carry on over the
        // new one: a tester picked another line and it kept ticking.
        if (timer.exercise?.id != exercise.id) {
          final metronome = context.read<MetronomeViewModel>();
          if (metronome.playing) metronome.stop();
        }
        timer.selectExercise(exercise);
        // Arm the run for what is left of this line, so it ends itself and
        // says so. Starting is still a deliberate press.
        final left = item.minutes - plan.doneMinutesFor(item);
        timer.setTarget(left > 0 ? Duration(minutes: left) : null);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  done ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 18,
                  color: done ? AppColors.violet : Colors.white24,
                ),
                const SizedBox(width: 10),
                Expanded(
                  // Two lines before the ellipsis: one cut a long name short
                  // with half the row still empty.
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: done ? Colors.white54 : Colors.white,
                          decoration: done ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      if (picked && compact) BestTempo(exerciseId: exercise.id),
                    ],
                  ),
                ),
                Text(
                  '${plan.doneMinutesFor(item)}/${item.minutes} min',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: done ? AppColors.violet : Colors.white60,
                  ),
                ),
                if (picked && compact && onChange != null)
                  TextButton(
                    key: ValueKey('plan-change-${item.exerciseId}'),
                    onPressed: () => _changeLine(context),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Change'),
                  ),
                // Trailing edge flush with the "N min open" label above it.
                // The icon stays centred in its button and the whole button
                // is nudged right instead: with the icon pushed to the edge,
                // the press circle was drawn off to the left of the cross.
                Transform.translate(
                  offset: const Offset(10, 0),
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    icon: const Icon(Icons.close, size: 16),
                    tooltip: 'Remove from plan',
                    onPressed: () =>
                        context.read<PlanViewModel>().removeAt(index),
                  ),
                ),
              ],
            ),
            if (picked && exercise != null && !compact)
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 0, 0, 6),
                child: Row(
                  // Centred: with a one-line blurb, end alignment left Change
                  // floating above the text.
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (exercise.blurb.isNotEmpty)
                            Text(
                              exercise.blurb,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.textDim,
                                height: 1.35,
                              ),
                            ),
                          BestTempo(exerciseId: exercise.id),
                        ],
                      ),
                    ),
                    if (onChange != null)
                      TextButton(
                        onPressed: () => _changeLine(context),
                        child: const Text('Change'),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

extension on _PlanRow {
  /// Change on a plan line edits that line: another exercise, another length,
  /// or both. Lines already in the plan are shown dimmed rather than hidden,
  /// so it is clear why they cannot be picked twice.
  Future<void> _changeLine(BuildContext context) async {
    final plan = context.read<PlanViewModel>();
    final timer = context.read<TimerViewModel>();
    final metronome = context.read<MetronomeViewModel>();
    final exercises = exercisesFor(context.read<AppViewModel>().filter);
    await plan.refreshIfNewDay();
    if (!context.mounted) return;
    final saved = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ChangeNotifierProvider.value(
        value: plan,
        child: _ChangeLineSheet(exercises: exercises, index: index, item: item),
      ),
    );
    if (saved == null) return;
    final exercise = exerciseById(saved);
    if (exercise == null) return;
    if (timer.exercise?.id != exercise.id && metronome.playing) {
      metronome.stop();
    }
    timer.selectExercise(exercise);
    final line = plan.plan.items[index];
    final left = line.minutes - plan.doneMinutesFor(line);
    timer.setTarget(left > 0 ? Duration(minutes: left) : null);
  }
}

class _ChangeLineSheet extends StatefulWidget {
  const _ChangeLineSheet({
    required this.exercises,
    required this.index,
    required this.item,
  });

  final List<Exercise> exercises;
  final int index;
  final PlanItem item;

  @override
  State<_ChangeLineSheet> createState() => _ChangeLineSheetState();
}

class _ChangeLineSheetState extends State<_ChangeLineSheet> {
  late String _id = widget.item.exerciseId;
  late int _minutes = widget.item.minutes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plan = context.watch<PlanViewModel>();
    final inPlan = {
      for (final (i, line) in plan.plan.items.indexed)
        if (i != widget.index) line.exerciseId,
    };
    // This line's own minutes are free to move.
    final room = plan.remainingMinutes + widget.item.minutes;
    final choices = {
      for (final m in _AddToPlanSheetState._lengths)
        if (m <= room) m,
      if (widget.item.minutes <= room) widget.item.minutes,
    }.toList()..sort();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Headline('Change this line', size: 30),
            const SizedBox(height: 4),
            Text(
              'Up to $room min available today',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.textDim,
              ),
            ),
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.45,
              ),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final exercise in widget.exercises)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Opacity(
                        opacity: inPlan.contains(exercise.id) ? 0.38 : 1,
                        child: ChoiceCard(
                          color: AppColors.violetDeep,
                          selected: _id == exercise.id,
                          padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
                          leading: Icon(iconForExercise(exercise.id)),
                          onTap: inPlan.contains(exercise.id)
                              ? () {}
                              : () => setState(() => _id = exercise.id),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  exercise.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: fontFamily,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (inPlan.contains(exercise.id))
                                Text(
                                  'In plan',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: AppColors.textDim,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final (i, minutes) in choices.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _MinuteChip(
                      minutes: minutes,
                      selected: _minutes == minutes,
                      onTap: () => setState(() => _minutes = minutes),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: !choices.contains(_minutes)
                  ? null
                  : () async {
                      final navigator = Navigator.of(context);
                      final ok = await context.read<PlanViewModel>().replaceAt(
                        widget.index,
                        _id,
                        _minutes,
                      );
                      navigator.pop(ok ? _id : null);
                    },
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              child: const Text('Save'),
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

  /// The exercise already on the timer. Not ticked in advance: several can be
  /// picked at once, and a tick nobody made would be added along with them.
  final String? initialExerciseId;

  @override
  State<_AddToPlanSheet> createState() => _AddToPlanSheetState();
}

class _AddToPlanSheetState extends State<_AddToPlanSheet> {
  /// In the order they were tapped, which is the order they join the plan.
  final List<String> _picked = [];
  int _minutes = 5;

  static const _lengths = [5, 10, 15, 20, 30, 45];

  /// Ticks or unticks one. Every picked exercise gets the same length, so the
  /// length shrinks to what still fits, and a pick that fits at no length is
  /// not taken.
  void _toggle(String id, int left) {
    setState(() {
      if (_picked.remove(id)) return;
      final count = _picked.length + 1;
      final fits = _lengths.where((m) => m * count <= left).toList();
      if (fits.isEmpty) return;
      _picked.add(id);
      if (!fits.contains(_minutes)) _minutes = fits.last;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plan = context.watch<PlanViewModel>();
    final left = plan.remainingMinutes;
    // Only offer lengths that actually fit; a choice that is refused when you
    // press it should not have been offered.
    final picked = [
      for (final id in _picked)
        if (widget.exercises.any((e) => e.id == id)) id,
    ];
    final count = picked.isEmpty ? 1 : picked.length;
    final choices = _lengths.where((m) => m * count <= left).toList();
    // Shown on the lines already planned, as in Change: a tester could not
    // tell here which exercises her day already had.
    final planned = {
      for (final line in plan.plan.items) line.exerciseId: line.minutes,
    };

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Headline('Add to today', size: 30),
            const SizedBox(height: 4),
            Text(
              picked.length > 1
                  ? '${picked.length} picked, ${picked.length * _minutes} of $left min left'
                  : '$left of ${plan.budgetMinutes} min left\nPick one or more',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.textDim,
              ),
            ),
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 300),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final exercise in widget.exercises)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Semantics(
                        selected: picked.contains(exercise.id),
                        child: ChoiceCard(
                          color: AppColors.violetDeep,
                          selected: picked.contains(exercise.id),
                          padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
                          leading: Icon(iconForExercise(exercise.id)),
                          onTap: () => _toggle(exercise.id, left),
                          // The note sits under the name, not beside it: beside
                          // it, a large system font squeezed the name into a
                          // column a few letters wide.
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                exercise.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: fontFamily,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (planned.containsKey(exercise.id))
                                Opacity(
                                  opacity: 0.72,
                                  child: Text(
                                    'In plan · ${planned[exercise.id]} min',
                                    style: const TextStyle(
                                      fontFamily: fontFamily,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final (i, minutes) in choices.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _MinuteChip(
                      minutes: minutes,
                      selected: _minutes == minutes,
                      onTap: () => setState(() => _minutes = minutes),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: picked.isEmpty || !choices.contains(_minutes)
                  ? null
                  : () async {
                      final navigator = Navigator.of(context);
                      final model = context.read<PlanViewModel>();
                      for (final id in picked) {
                        await model.add(id, _minutes);
                      }
                      navigator.pop(picked.first);
                    },
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              child: Text(
                picked.length > 1
                    ? 'Add ${picked.length} to plan'
                    : 'Add to plan',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MinuteChip extends StatelessWidget {
  const _MinuteChip({
    required this.minutes,
    required this.selected,
    required this.onTap,
  });

  final int minutes;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = Column(
      children: [
        Text(
          '$minutes',
          style: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 22,
            height: 1,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'min',
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: 11,
            color: selected ? Colors.white70 : AppColors.textDim,
          ),
        ),
      ],
    );
    const pad = EdgeInsets.symmetric(vertical: 10);
    return selected
        ? ColorBlock(
            color: AppColors.violetDeep,
            radius: 18,
            padding: pad,
            onTap: onTap,
            child: label,
          )
        : GlassCard(radius: 18, padding: pad, onTap: onTap, child: label);
  }
}
