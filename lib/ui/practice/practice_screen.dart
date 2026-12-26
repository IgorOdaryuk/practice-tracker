import '../widgets/button_spinner.dart';
import '../widgets/hold_repeat.dart';
import '../widgets/input_limits.dart';
import '../../data/click_track.dart';
import '../../models/practice_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../widgets/trial_notice.dart';
import '../../viewmodels/metronome_view_model.dart';
import '../../viewmodels/timer_view_model.dart';
import '../../viewmodels/plan_view_model.dart';
import '../metronome/metronome_screen.dart';
import '../report/session_report_screen.dart';
import '../report/streak_card.dart';
import '../settings/settings_screen.dart';
import '../widgets/beats_pill.dart';
import '../widgets/glass.dart';
import '../widgets/exercise_visuals.dart';
import '../widgets/design_kit.dart';
import 'plan_card.dart';
import '../widgets/exercise_names.dart';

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

  late final TimerViewModel _timerModel;
  late final PlanViewModel _planModel;
  bool _syncQueued = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timerModel = context.read<TimerViewModel>();
    _planModel = context.read<PlanViewModel>();
    _timerModel.addListener(_queueKeepTimerOnPlan);
    _planModel.addListener(_queueKeepTimerOnPlan);
    // Default to the first exercise for the chosen instrument.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final timer = context.read<TimerViewModel>();
      if (timer.exercise == null) {
        final list = exercisesFor(context.read<AppViewModel>().filter);
        if (list.isNotEmpty) timer.selectExercise(list.first);
      }
      _keepTimerOnPlan();
    });
  }

  void _queueKeepTimerOnPlan() {
    if (_syncQueued) return;
    _syncQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncQueued = false;
      _keepTimerOnPlan();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// With a plan for today, the timer always holds one of its lines. An
  /// exercise outside the plan showed up as a separate "On the timer" card
  /// under it (after a line was crossed out, or on opening the app), and
  /// both the tester and Igor asked what that card was for (07.12).
  void _keepTimerOnPlan() {
    if (!mounted) return;
    final timer = _timerModel;
    final plan = _planModel;
    if (timer.status != TimerStatus.idle || plan.isEmpty) return;
    final items = plan.plan.items;
    if (items.any((i) => i.exerciseId == timer.exercise?.id)) return;
    final line = items.firstWhere(
      (i) => !plan.isDone(i) && exerciseById(i.exerciseId) != null,
      orElse: () => items.first,
    );
    final exercise = exerciseById(line.exerciseId);
    if (exercise == null) return;
    final metronome = context.read<MetronomeViewModel>();
    if (metronome.playing) metronome.stop();
    timer.selectExercise(exercise);
    final left = line.minutes - plan.doneMinutesFor(line);
    timer.setTarget(left > 0 ? Duration(minutes: left) : null);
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
      // Re-read the plan from storage on every return, not only after
      // midnight: a tester added exercises that only showed up once she
      // closed and reopened the app (07.12).
      context.read<PlanViewModel>().refresh();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      timer.handleAppPaused();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timerModel.removeListener(_queueKeepTimerOnPlan);
    _planModel.removeListener(_queueKeepTimerOnPlan);
    _noteController.dispose();
    _tempoController.dispose();
    super.dispose();
  }

  Future<void> _changeExercise() async {
    final timer = context.read<TimerViewModel>();
    final list = exercisesFor(context.read<AppViewModel>().filter);
    final picked = await showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.8,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            children: [
              const Headline('Pick an exercise', size: 30),
              const SizedBox(height: 16),
              for (final exercise in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ChoiceCard(
                    color: AppColors.violetDeep,
                    selected: exercise.id == timer.exercise?.id,
                    onTap: () => Navigator.pop(context, exercise),
                    leading: Icon(iconForExercise(exercise.id)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          exercise.name,
                          style: const TextStyle(
                            fontFamily: fontFamily,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Opacity(
                          opacity: 0.72,
                          child: Text(
                            exercise.blurb,
                            style: const TextStyle(
                              fontFamily: fontFamily,
                              fontSize: 13,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    if (picked.id != timer.exercise?.id) {
      final metronome = context.read<MetronomeViewModel>();
      if (metronome.playing) metronome.stop();
    }
    timer.selectExercise(picked);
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
    // Only the nudge depends on it: a failed or slow read must never keep
    // Stop from stopping (a tester could not stop the timer until a restart).
    try {
      await streak.load().timeout(const Duration(seconds: 2));
    } catch (_) {}
    if (!mounted) return;
    // The "push a little longer" nudge is for stopping short. Once today's
    // goal is covered, or the plan set this run's length, it would only nag.
    final reachesGoal =
        streak.todaySeconds + timer.elapsed.inSeconds >= streak.goalSeconds;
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
            content: Text("Couldn't save this session\nTap Save to retry"),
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
    watchExerciseNames(context);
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

    final pinControls = timer.status != TimerStatus.review;
    final controls = _Controls(
      timer: timer,
      noteController: _noteController,
      tempoController: _tempoController,
      submitting: _submitting,
      onStop: _handleStop,
      onSave: _save,
      // Clears the fields too: a tempo left in the box would show on the next
      // session without being saved with it.
      onDiscard: () {
        _noteController.clear();
        _tempoController.clear();
        timer.discard();
      },
    );

    return Scaffold(
      appBar: AppBar(
        // No title: the selected tab already reads "Practice", and repeating it
        // here spent a line of height on saying the same thing twice.
        actions: [
          GlassIconButton(
            tooltip: 'Settings',
            icon: Icons.settings_outlined,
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
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    // Top 4 like the other tabs: the free-access card sits at one height.
                    padding: const EdgeInsets.fromLTRB(
                      kPagePadding,
                      4,
                      kPagePadding,
                      16,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight - 16,
                      ),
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
                              // The free period, on the first screen: after "Start my
                              // 7 days" a tester went looking for it in her Apple
                              // subscriptions and found nothing.
                              // Idle only: mid-session it pushed the dial down and
                              // the page scrolled under the top bar.
                              if (timer.status == TimerStatus.idle)
                                const TrialNotice(),
                              // The day reads first, as one big centred dial: how far
                              // today is toward the goal, with the clock in its bowl.
                              _DayArc(
                                timer: timer,
                                status: Text(
                                  switch (timer.status) {
                                    TimerStatus.idle => 'Ready when you are',
                                    TimerStatus.running => 'Keep going',
                                    // A planned run that ran its course is not the
                                    // same as giving up early, and must never be
                                    // teased for it: the app set that length itself.
                                    TimerStatus.review when timer.hitTarget =>
                                      "That's your time",
                                    TimerStatus.review =>
                                      timer.elapsed.inSeconds <=
                                              teaseUpToSeconds
                                          ? 'Are you serious?'
                                          : 'Nice, log it below',
                                  },
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: AppColors.textDim,
                                  ),
                                ),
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
                              const SizedBox(height: 20),
                              // The plan is hidden once the timer is running:
                              // mid-session the only thing worth seeing is the
                              // clock, and a checklist over it is the fiddling this
                              // feature is meant to remove.
                              if (timer.status == TimerStatus.idle) ...[
                                PlanCard(onChange: _changeExercise),
                                const SizedBox(height: 12),
                              ],
                              // A plan line that is picked opens its own details
                              // (what it trains, best tempo, Change) inside the
                              // plan, so the separate card only shows for an
                              // exercise that is not in today's plan.
                              if (exercise != null &&
                                  !(timer.status == TimerStatus.idle &&
                                      context
                                          .watch<PlanViewModel>()
                                          .plan
                                          .items
                                          .any(
                                            (i) => i.exerciseId == exercise.id,
                                          )))
                                _ExerciseCard(
                                  exercise: exercise,
                                  canChange: timer.status == TimerStatus.idle,
                                  onChange: _changeExercise,
                                ),
                              // The click lives on the timer screen itself: it is
                              // wanted at the moment you start playing. Hidden in
                              // review, which is about logging, and the keyboard
                              // needs the room.
                              if (timer.status != TimerStatus.review) ...[
                                const SizedBox(height: 12),
                                const _MetronomeBar(),
                              ],
                              const SizedBox(height: 20),
                            ],
                          ),
                          if (!pinControls) controls,
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            // Start and Stop stay on screen whatever is above them: with the
            // plan, an exercise card and the metronome the page outgrew the
            // phone and Start slid under the tab bar, which a tester read as
            // "the timer does not work". Review keeps its fields in the
            // scroll, where the keyboard can push them up.
            if (pinControls)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: controls,
              ),
          ],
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
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      radius: 24,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: MetronomeScreen.routeName),
          builder: (_) => const MetronomeScreen(),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.graphic_eq,
            color: metronome.playing ? AppColors.magenta : AppColors.violet,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '${metronome.bpm}',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.violet,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'BPM',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: AppColors.textDim,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          for (final step in const [-5, 5])
            HoldRepeat(
              label: step < 0 ? 'Slower' : 'Faster',
              onStep: () => metronome.nudge(step, restart: false),
              onRelease: metronome.settle,
              builder: (context, onLongPress) => IconButton(
                key: ValueKey(step < 0 ? 'tempo-slower' : 'tempo-faster'),
                enableFeedback: false,
                icon: Icon(step < 0 ? Icons.remove : Icons.add),
                onPressed: () => metronome.nudge(step),
                onLongPress: onLongPress,
              ),
            ),
          const SizedBox(width: 2),
          IconButton.filled(
            style: IconButton.styleFrom(
              backgroundColor: AppColors.violetDeep,
              foregroundColor: Colors.white,
              fixedSize: const Size(48, 48),
            ),
            tooltip: metronome.playing ? 'Stop the click' : 'Start the click',
            icon: Icon(metronome.playing ? Icons.stop : Icons.play_arrow),
            onPressed: metronome.toggle,
          ),
        ],
      ),
    );
  }
}

/// Today toward the daily goal, drawn as a gradient arc with the clock in its
/// bowl and a strip of minute ticks under it. Counts the run on screen too, so
/// the knob moves while you play.
class _DayArc extends StatelessWidget {
  const _DayArc({required this.timer, required this.status});

  final TimerViewModel timer;
  final Widget status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final streak = context.watch<StreakViewModel>();
    final live = timer.status == TimerStatus.idle ? 0 : timer.elapsed.inSeconds;
    final seconds = streak.todaySeconds + live;
    final goal = streak.goalSeconds;
    final progress = goal <= 0 ? 1.0 : (seconds / goal).clamp(0.0, 1.0);
    final ticks = streak.goalMinutes.clamp(12, 60);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ArcProgress(
          progress: progress,
          height: 196,
          // Scaled as one block: with the system text at 200% the clock and
          // its status line ran 65 px out of the arc.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    timer.elapsed.clock,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: fontFamily,
                      fontFeatures: [FontFeature.tabularFigures()],
                      fontWeight: FontWeight.w700,
                      fontSize: 68,
                      height: 1,
                      letterSpacing: -2.5,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                status,
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        TickStrip(total: ticks, lit: (progress * ticks).round()),
        const SizedBox(height: 8),
        // Tap to set the daily goal here: it used to live only in Report.
        InkWell(
          borderRadius: BorderRadius.circular(12),
          // Locked while a session runs or waits to be logged: the tester
          // changed the goal mid-session and the dial jumped under her.
          onTap: timer.status == TimerStatus.idle
              ? () => editDailyGoal(context, streak)
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${seconds ~/ 60} of ${streak.goalMinutes} min today',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.textDim,
                    letterSpacing: 0.4,
                  ),
                ),
                if (timer.status == TimerStatus.idle) ...[
                  const SizedBox(width: 6),
                  const Icon(Icons.tune, size: 14, color: AppColors.violet),
                ],
              ],
            ),
          ),
        ),
      ],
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
    final style = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(color: AppColors.violet);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.timer_outlined, size: 16, color: AppColors.violet),
          const SizedBox(width: 6),
          // Shrinks rather than running off the edge with large system text.
          Flexible(
            child: Text(
              'Stops automatically at ${target.clock}',
              style: style,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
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
      title: const Text('Stopping already?'),
      content: Text(
        'Practice 10 more minutes and earn +$bonus Beats\nA little longer makes a big difference',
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
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
      radius: 24,
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.violetDeep,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              iconForExercise(exercise.id),
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Says what the card is: a tester saw it next to the plan and
                // could not tell what it was for.
                Text(
                  canChange ? 'ON THE TIMER' : 'PLAYING',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.violet,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  exercise.name,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  exercise.blurb.isEmpty ? 'Your own exercise' : exercise.blurb,
                  // Capped at two lines so a long blurb cannot grow the card
                  // and crowd the Change button.
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.textDim,
                    height: 1.35,
                  ),
                ),
                BestTempo(exerciseId: exercise.id),
              ],
            ),
          ),
          if (canChange)
            TextButton(onPressed: onChange, child: const Text('Change')),
        ],
      ),
    );
  }
}

/// The fastest this exercise has ever been logged at.
///
/// Shown only once there is one: an empty "best: —" on every card would be
/// noise for the majority of practice, which has no tempo attached at all.
class BestTempo extends StatefulWidget {
  const BestTempo({super.key, required this.exerciseId});

  final String exerciseId;

  @override
  State<BestTempo> createState() => _BestTempoState();
}

class _BestTempoState extends State<BestTempo> {
  int? _best;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(BestTempo old) {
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
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppColors.violet),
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
          label: Text(
            timer.exercise == null
                ? 'Start'
                : 'Start · ${timer.exercise!.name}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        );
      case TimerStatus.running:
        return FilledButton.icon(
          onPressed: onStop,
          icon: const Icon(Icons.stop),
          label: const Text('Stop'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            backgroundColor: AppColors.coral,
            foregroundColor: Colors.white,
          ),
        );
      case TimerStatus.review:
        return GlassCard(
          radius: 28,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'LOG THIS SESSION',
                style: TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 12,
                  letterSpacing: 2,
                  fontWeight: FontWeight.w700,
                  color: AppColors.violet,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteController,
                enabled: !submitting,
                maxLines: 2,
                maxLength: PracticeSession.maxNoteLength,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  hintText: 'What did you work on?',
                  counterText: '',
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
                // Three digits and no further than the metronome goes: a
                // longer number was never saved, it only looked like it was.
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  const MaxValueFormatter(ClickTrack.maxBpm),
                ],
                onChanged: (value) =>
                    timer.setTempo(int.tryParse(value.trim())),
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
                          ? const ButtonSpinner()
                          : const Text('Save session'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
    }
  }
}
