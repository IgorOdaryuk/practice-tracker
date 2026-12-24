import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/analytics.dart';
import '../../models/bass_roadmap.dart';
import '../../models/instrument.dart';
import '../../viewmodels/app_view_model.dart';
import '../../viewmodels/plan_view_model.dart';
import '../../viewmodels/streak_view_model.dart';
import 'instrument_select_screen.dart';
import 'onboarding_steps.dart';
import 'splash_screen.dart';
import 'welcome_screen.dart';

/// Onboarding funnel: welcome → instrument → daily time → focus → years → goal.
/// Answers are collected here and written once at the end, which flips the root
/// over to the home shell with a ready-built roadmap.
class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({super.key});

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  final PageController _controller = PageController();
  int _page = 0;

  /// The assembling-logo splash runs once, then the funnel takes over.
  bool _showSplash = true;

  // Collected answers.
  InstrumentFilter _filter = InstrumentFilter.bass;
  int _dailyMinutes = 20;
  int _years = 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _back() {
    _controller.previousPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  void _next() {
    _controller.nextPage(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  bool _finishing = false;

  /// Writes the answers and lets the root swap in the home shell.
  ///
  /// The step's callback returns void, so a failure here would otherwise vanish:
  /// the button would appear to do nothing, on the last screen of the funnel,
  /// with every answer about to be lost. A failed write is reported instead, and
  /// tapping again retries.
  Future<void> _finish(String goalId) async {
    if (_finishing) return;
    _finishing = true;
    final messenger = ScaffoldMessenger.of(context);
    // Taken before the save: the save swaps this screen out for the home shell.
    final streak = context.read<StreakViewModel>();
    final plan = context.read<PlanViewModel>();
    try {
      await context.read<AppViewModel>().completeOnboarding(
        _filter,
        years: _years,
        goalId: goalId,
        dailyGoalSeconds: _dailyMinutes * 60,
      );
      // Both were built at launch (the home-screen widget reads them) and
      // had read the default 20 min before there was an answer, so a fresh
      // install showed "0 of 20 min today" whatever was picked.
      // A failed re-read must not claim the answers were lost: they are saved.
      try {
        await Future.wait([streak.load(), plan.refresh()]);
      } catch (_) {}
      Analytics.track('onboarding_completed', {
        'instrument': _filter.name,
        'daily_minutes': _dailyMinutes,
        'years': _years,
        'goal': goalId,
      });
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text("Couldn't save your answers, tap to try again"),
        ),
      );
    } finally {
      _finishing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showSplash) {
      return SplashScreen(onDone: () => setState(() => _showSplash = false));
    }
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            PageView(
              controller: _controller,
              physics: const NeverScrollableScrollPhysics(),
              onPageChanged: (page) => setState(() => _page = page),
              // Kept alive so going back shows the answer already picked
              // rather than a blank step with a disabled button.
              children: [
                WelcomeScreen(onNext: _next),
                InstrumentSelectScreen(
                  onDone: (filter) {
                    _filter = filter;
                    _next();
                  },
                ),
                DailyTimeStep(
                  onDone: (minutes) {
                    _dailyMinutes = minutes;
                    _next();
                  },
                ),
                FocusStep(onReady: _next),
                YearsStep(
                  lead: _filter == InstrumentFilter.bass
                      ? 'Be accurate, your roadmap is based on this'
                      : "A rough answer is fine, it shows where you're "
                            'starting from',
                  // The goals are bass goals: the roadmap exists for bass
                  // only, so other instruments finish here.
                  buttonLabel: _filter == InstrumentFilter.bass
                      ? 'Continue'
                      : 'Start practicing',
                  onDone: (years) {
                    _years = years;
                    if (_filter == InstrumentFilter.bass) {
                      _next();
                    } else {
                      _finish(kBassGoals.first.id);
                    }
                  },
                ),
                GoalStep(onDone: _finish),
              ].map((page) => _KeepAlive(child: page)).toList(),
            ),
            // Every answer after the welcome can be revisited: a wrong
            // instrument or daily goal used to mean reinstalling the app.
            if (_page > 0)
              Positioned(
                left: 8,
                top: 4,
                child: IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                  onPressed: _back,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Holds a funnel page in memory once built, so its selection survives a
/// trip back with the arrow.
class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
