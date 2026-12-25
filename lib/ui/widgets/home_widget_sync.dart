import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../data/home_widget_bridge.dart';
import '../../models/exercise.dart';
import '../../viewmodels/exercises_view_model.dart';
import '../../viewmodels/plan_view_model.dart';
import '../../viewmodels/streak_view_model.dart';

/// Keeps the home screen widget in step with the app: after a session is
/// saved, the plan changes or the goal moves, and when the app goes to the
/// background.
class HomeWidgetSync extends StatefulWidget {
  const HomeWidgetSync({super.key, required this.child, this.bridge});

  final Widget child;
  final HomeWidgetBridge? bridge;

  @override
  State<HomeWidgetSync> createState() => _HomeWidgetSyncState();
}

class _HomeWidgetSyncState extends State<HomeWidgetSync>
    with WidgetsBindingObserver {
  late final HomeWidgetBridge _bridge = widget.bridge ?? HomeWidgetBridge();
  late final StreakViewModel _streak;
  late final PlanViewModel _plan;
  ExercisesViewModel? _exercises;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _streak = context.read<StreakViewModel>();
    _plan = context.read<PlanViewModel>();
    _streak.addListener(_publish);
    _plan.addListener(_publish);
    // A renamed exercise shows its new name on the widget too.
    try {
      _exercises = context.read<ExercisesViewModel>()..addListener(_publish);
    } on ProviderNotFoundException {
      _exercises = null;
    }
    _publish();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _streak.removeListener(_publish);
    _plan.removeListener(_publish);
    _exercises?.removeListener(_publish);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _publish();
  }

  void _publish() {
    if (_streak.loading) return;
    final plan = _plan;
    _bridge.publish(
      HomeWidgetSnapshot(
        day: _streak.today,
        todayMinutes: _streak.todaySeconds ~/ 60,
        goalMinutes: _streak.goalMinutes,
        streak: _streak.currentStreak,
        plan: [
          for (final item in plan.plan.items)
            HomeWidgetPlanLine(
              name: exerciseName(item.exerciseId),
              doneMinutes: plan.doneMinutesFor(item),
              minutes: item.minutes,
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
