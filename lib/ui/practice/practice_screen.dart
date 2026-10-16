import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/practice_repository.dart';
import '../../models/exercise.dart';
import '../../models/rewards.dart';
import '../../theme/app_theme.dart';
import '../../utils/duration_format.dart';
import '../../viewmodels/app_view_model.dart';
import '../../viewmodels/reminder_view_model.dart';
import '../../viewmodels/streak_view_model.dart';
import '../../viewmodels/report_view_model.dart';
import '../../viewmodels/rewards_view_model.dart';
import '../../viewmodels/metronome_view_model.dart';
import '../../viewmodels/timer_view_model.dart';
import '../../viewmodels/plan_view_model.dart';
import '../metronome/metronome_screen.dart';
import '../report/session_report_screen.dart';
import '../settings/settings_screen.dart';
import '../widgets/beats_pill.dart';
import '../widgets/exercise_visuals.dart';
import 'plan_card.dart';

/// Practice tab: pick an exercise, run the timer, save → session report.
class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key});

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen>
    with WidgetsBindingObserver {
  final TextEditingController _noteController = TextEditingController();
  final TextEditingController _tempoController = TextEditingController();
  bool _submitting = false;

  /// Stop stays on screen while today's total reloads; a second tap in that
  /// window would open a second nudge or stop the timer twice.
  bool _stopping = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Default to the first exercise for the chosen instrument.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final timer = context.read<TimerViewModel>();
      if (timer.exercise == null) {
        final list = exercisesFor(context.read<AppViewModel>().filter);
        if (list.isNotEmpty) timer.selectExercise(list.first);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    final timer = context.read<TimerViewModel>();
    // The UI thread is frozen while backgrounded, so the per-second ticker
    // misses those seconds. Recompute from the wall clock on resume, and flush
    // a recoverable draft on the way out.
    if (state == AppLifecycleState.resumed) {
      timer.refreshFromClock();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      timer.handleAppPaused();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _noteController.dispose();
    _tempoController.dispose();
    super.dispose();
  }

  Future<void> _changeExercise() async {
    final timer = context.read<TimerViewModel>();
    final list = exercisesFor(context.read<AppViewModel>().filter);
    final picked = await showModalBottomSheet<Exercise>(
      context: context,
      backgroundColor: const Color(0xFF1B0F38),
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final exercise in list)
              ListTile(
                leading: Icon(iconForExercise(exercise.id),
                    color: AppColors.violet),
                title: Text(exercise.name),
                subtitle: Text(exercise.blurb),
                trailing: exercise.id == timer.exercise?.id
                    ? const Icon(Icons.check, color: AppColors.violet)
                    : null,
                onTap: () => Navigator.pop(context, exercise),
              ),
          ],
        ),
      ),
    );
    if (picked != null) timer.selectExercise(picked);
  }

  Future<void> _handleStop() async {
    if (_stopping) return;
    _stopping = true;
    try {
      await _stop();
    } finally {
      _stopping = false;
    }
  }

  Future<void> _stop() async {
    final timer = context.read<TimerViewModel>();
    final streak = context.read<StreakViewModel>();
    final metronome = context.read<MetronomeViewModel>();
    // Today's total only refreshes when the Report tab opens; without this a
    // session saved a minute ago would not count toward the goal check below.
    await streak.load();
    if (!mounted) return;
    // The "push a little longer" nudge is for stopping short. Once today's
    // goal is covered, or the plan set this run's length, it would only nag.
    final reachesGoal = streak.todaySeconds + timer.elapsed.inSeconds >=
        streak.goalSeconds;
    if (timer.target == null && !reachesGoal) {
      final confirmedStop = await _showStopNudge(context);
      if (confirmedStop != true) return;
    }
    // A click left running into the review state has no stop button on
    // screen. Its tempo is the likeliest answer to "what tempo", so it seeds
    // the field rather than leaving it blank.
    final clickBpm = metronome.playing ? metronome.bpm : null;
    timer.stop();
    if (clickBpm == null) return;
    await metronome.stop();
    // A sub-second run drops straight back to idle; there is no review to
    // fill in then, and the tempo would leak into the next session.
    if (timer.status == TimerStatus.review) {
      _tempoController.text = '$clickBpm';
      timer.setTempo(clickBpm);
    }
  }

  Future<void> _save() async {
    if (_submitting) return;
    // Capture everything that needs `context` before any await, so we never
    // touch a possibly-unmounted context across an async gap.
    final timer = context.read<TimerViewModel>();
    final report = context.read<ReportViewModel>();
    final rewards = context.read<RewardsViewModel>();
    final reminder = context.read<ReminderViewModel>();
    final plan = context.read<PlanViewModel>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final exercise = timer.exercise;
    final streak = context.read<StreakViewModel>();
    // Read before reset() clears it: a planned run that ran its course must
    // not be teased on the report screen either.
    final hitTarget = timer.hitTarget;

    // Keep the button in its loading state for the whole operation so the
    // review UI never flickers back to idle before the report appears.
    setState(() => _submitting = true);

    final saved = await timer.save(_noteController.text);
    if (saved == null || exercise == null) {
      if (!mounted) return;
      setState(() => _submitting = false);
      // A save failure keeps the review state, so the user can just tap again.
      if (timer.error != null) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text("Couldn't save this session — tap Save to retry."),
          ),
        );
      }
      return;
    }

    await report.load();
    await rewards.load();
    // Rebook the nudge: if this session met the day's goal, tonight's reminder
    // drops out rather than arriving to tell someone to do what they just did.
    await reminder.refresh();
    // Ticks off whatever this session just completed on today's plan.
    await plan.refresh();
    // Keeps today's total current for the next stop nudge.
    await streak.load();
    if (!mounted) return;

    _noteController.clear();
    _tempoController.clear();
    // Reset to idle now, then push in the same frame: the report screen covers
    // the transition, so the underlying screen shows a clean idle state (never
    // a half-reset review) both on the way in and on the way back.
    timer.reset();
    await navigator.push(
      MaterialPageRoute(
        builder: (_) => SessionReportScreen(
          exercise: exercise,
          duration: saved.duration,
          hitTarget: hitTarget,
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _submitting = false);
  }

  @override
  Widget build(BuildContext context) {
    final timer = context.watch<TimerViewModel>();
    final theme = Theme.of(context);
    final exercise = timer.exercise;

    // A planned run stops itself, not through _handleStop, so the click has to
    // be caught here too or it plays on into review with no stop on screen.
    if (timer.status == TimerStatus.review) {
      final metronome = context.read<MetronomeViewModel>();
      if (metronome.playing) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !metronome.playing) return;
          if (_tempoController.text.isEmpty) {
            _tempoController.text = '${metronome.bpm}';
            timer.setTempo(metronome.bpm);
          }
          metronome.stop();
        });
      }
    }

    return Scaffold(
      appBar: AppBar(
        // No title: the selected tab already reads "Practice", and repeating it
        // here spent a line of height on saying the same thing twice.
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
          const BeatsPill(),
        ],
      ),
      // Scroll instead of overflowing when vertical room is tight (open
      // keyboard in the review state, short screens, landscape, large system
      // text scale). With room to spare the content still spaces out evenly.
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight - 48),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Two blocks, not three: everything you read sits in this
                    // one, the controls are the other. spaceBetween then leaves
                    // a single gap above the button instead of splitting the
                    // page around the clock.
                    //
                    // The plan is hidden once the timer is running: mid-session
                    // the only thing worth seeing is the clock, and a checklist
                    // over it is the fiddling this feature is meant to remove.
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (timer.status == TimerStatus.idle) ...[
                          const PlanCard(),
                          const SizedBox(height: 16),
                        ],
                        if (exercise != null)
                          _ExerciseCard(
                            exercise: exercise,
                            canChange: timer.status == TimerStatus.idle,
                            onChange: _changeExercise,
                          ),
                        // The clock belongs to this group rather than floating
                        // in the middle: with spaceBetween across three blocks a
                        // 6.9" screen opened two ~460px voids, one above the
                        // clock and one below it. Grouped, the page reads as
                        // content at the top and the button anchored at the
                        // bottom — one gap instead of two.
                        const SizedBox(height: 40),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            timer.elapsed.clock,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.displayLarge?.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                              fontWeight: FontWeight.w700,
                              fontSize: 72,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          switch (timer.status) {
                            TimerStatus.idle => 'Ready when you are',
                            TimerStatus.running => 'Keep going',
                            // A planned run that ran its course is not the same
                            // as giving up early, and must never be teased for
                            // it — the app set that length itself.
                            TimerStatus.review when timer.hitTarget =>
                              "That's your time",
                            TimerStatus.review =>
                              timer.elapsed.inSeconds <= teaseUpToSeconds
                                ? 'Are you serious?'
                                : 'Nice — log it below',
                          },
                          textAlign: TextAlign.center,
                          // white60 on the violet gradient sat around 3:1 —
                          // legible indoors, gone in sunlight.
                          style: theme.textTheme.titleMedium
                              ?.copyWith(color: Colors.white70),
                        ),
                        // A plan row arms the timer to stop by itself. Said
                        // out loud, or the stop comes as a surprise.
                        if (timer.target case final target?
                            when timer.status != TimerStatus.review)
                          _TargetLine(
                            target: target,
                            canClear: timer.status == TimerStatus.idle,
                            onClear: () => timer.setTarget(null),
                          ),
                        // The click lives on the timer screen itself: it is
                        // wanted at the moment you start playing, and a click
                        // behind a push-route is a click that does not get
                        // turned on. Hidden in review — that state is about
                        // logging, and the keyboard needs the room.
                        if (timer.status != TimerStatus.review) ...[
                          const SizedBox(height: 24),
                          const _MetronomeBar(),
                        ],
                      ],
                    ),
                    _Controls(
                      timer: timer,
                      noteController: _noteController,
                      tempoController: _tempoController,
                      submitting: _submitting,
                      onStop: _handleStop,
                      onSave: _save,
                      // Clears the fields too: a tempo left in the box would
                      // show on the next session without being saved with it.
                      onDiscard: () {
                        _noteController.clear();
                        _tempoController.clear();
                        timer.discard();
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The metronome, in the flow of practice: tempo and the click toggle right
/// on the timer screen, with the full screen (slider, time signature) one tap
/// away on the row itself.
class _MetronomeBar extends StatelessWidget {
  const _MetronomeBar();

  @override
  Widget build(BuildContext context) {
    final metronome = context.watch<MetronomeViewModel>();
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const MetronomeScreen()),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          child: Row(
            children: [
              Icon(
                Icons.graphic_eq,
                color: metronome.playing ? AppColors.magenta : AppColors.violet,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${metronome.bpm} BPM',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Slower',
                icon: const Icon(Icons.remove),
                onPressed: () => metronome.nudge(-5),
              ),
              IconButton(
                tooltip: 'Faster',
                icon: const Icon(Icons.add),
                onPressed: () => metronome.nudge(5),
              ),
              const SizedBox(width: 4),
              IconButton.filled(
                tooltip: metronome.playing ? 'Stop the click' : 'Start the click',
                icon: Icon(
                  metronome.playing ? Icons.stop : Icons.play_arrow,
                ),
                onPressed: metronome.toggle,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Stops at 10:00 · Paradiddles"-style line under the clock while a plan row
/// has armed the timer, with a way to disarm it before starting.
class _TargetLine extends StatelessWidget {
  const _TargetLine({
    required this.target,
    required this.canClear,
    required this.onClear,
  });

  final Duration target;
  final bool canClear;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context)
        .textTheme
        .bodyMedium
        ?.copyWith(color: AppColors.violet);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.timer_outlined, size: 16, color: AppColors.violet),
          const SizedBox(width: 6),
          Text('Stops by itself at ${target.clock}', style: style),
          if (canClear)
            IconButton(
              tooltip: 'Run without a time limit',
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              color: Colors.white60,
              icon: const Icon(Icons.close),
              onPressed: onClear,
            ),
        ],
      ),
    );
  }
}

/// The "are you sure?" nudge. Returns true if the user still wants to stop.
Future<bool?> _showStopNudge(BuildContext context) {
  final bonus = beatsForExtraMinutes(10);
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: const Color(0xFF1B0F38),
      title: const Text('Stopping already?'),
      content: Text(
        'Practice 10 more minutes and bank +$bonus Beats.\n'
        'The gaps close faster when you push a little longer.',
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Keep going'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Stop'),
        ),
      ],
    ),
  );
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({
    required this.exercise,
    required this.canChange,
    required this.onChange,
  });

  final Exercise exercise;
  final bool canChange;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Icon(iconForExercise(exercise.id),
                color: AppColors.violet, size: 30),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exercise.name,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    exercise.blurb.isEmpty
                        ? 'Your own exercise'
                        : exercise.blurb,
                    // Capped at two lines so a long blurb cannot grow the card
                    // and crowd the Change button, and lifted off white60,
                    // which on this gradient is about 3:1.
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: Colors.white70, height: 1.35),
                  ),
                  _BestTempo(exerciseId: exercise.id),
                ],
              ),
            ),
            if (canChange)
              TextButton(onPressed: onChange, child: const Text('Change')),
          ],
        ),
      ),
    );
  }
}

/// The fastest this exercise has ever been logged at.
///
/// Shown only once there is one: an empty "best: —" on every card would be
/// noise for the majority of practice, which has no tempo attached at all.
class _BestTempo extends StatefulWidget {
  const _BestTempo({required this.exerciseId});

  final String exerciseId;

  @override
  State<_BestTempo> createState() => _BestTempoState();
}

class _BestTempoState extends State<_BestTempo> {
  int? _best;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_BestTempo old) {
    super.didUpdateWidget(old);
    // The card is reused when the exercise changes, so the number has to
    // follow it rather than sticking to whatever loaded first.
    if (old.exerciseId != widget.exerciseId) {
      setState(() => _best = null);
      _load();
    }
  }

  Future<void> _load() async {
    final id = widget.exerciseId;
    final best = await context.read<PracticeRepository>().bestTempoFor(id);
    // The exercise may have been changed again while this was in flight.
    if (mounted && id == widget.exerciseId) setState(() => _best = best);
  }

  @override
  Widget build(BuildContext context) {
    final best = _best;
    if (best == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          const Icon(Icons.speed, size: 14, color: AppColors.violet),
          const SizedBox(width: 6),
          Text(
            'Best $best BPM',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: AppColors.violet),
          ),
        ],
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.timer,
    required this.noteController,
    required this.tempoController,
    required this.submitting,
    required this.onStop,
    required this.onSave,
    required this.onDiscard,
  });

  final TimerViewModel timer;
  final TextEditingController noteController;
  final TextEditingController tempoController;
  final bool submitting;
  final VoidCallback onStop;
  final VoidCallback onSave;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    switch (timer.status) {
      case TimerStatus.idle:
        return FilledButton.icon(
          onPressed: timer.exercise == null ? null : timer.start,
          icon: const Icon(Icons.play_arrow),
          label: const Text('Start'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        );
      case TimerStatus.running:
        return FilledButton.icon(
          onPressed: onStop,
          icon: const Icon(Icons.stop),
          label: const Text('Stop'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            backgroundColor: AppColors.gap,
            foregroundColor: Colors.white,
          ),
        );
      case TimerStatus.review:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: noteController,
              enabled: !submitting,
              maxLines: 2,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                hintText: 'What did you work on?',
              ),
            ),
            const SizedBox(height: 12),
            // Optional, and empty by default. Most practice has no single
            // number attached; where it does, that number is the one that
            // shows the thing you could not play getting closer to playable.
            TextField(
              controller: tempoController,
              enabled: !submitting,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              onChanged: (value) => timer.setTempo(int.tryParse(value.trim())),
              decoration: const InputDecoration(
                labelText: 'Tempo (optional)',
                hintText: 'BPM you played it at',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: submitting ? null : onDiscard,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    child: const Text('Discard'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: submitting ? null : onSave,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    child: submitting
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child:
                                CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Save session'),
                  ),
                ),
              ],
            ),
          ],
        );
    }
  }
}
