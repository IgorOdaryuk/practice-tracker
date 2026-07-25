import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/instrument.dart';
import '../../viewmodels/app_view_model.dart';
import 'instrument_select_screen.dart';
import 'onboarding_steps.dart';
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

  // Collected answers.
  InstrumentFilter _filter = InstrumentFilter.bass;
  int _dailyMinutes = 20;
  int _years = 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    _controller.nextPage(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _finish(String goalId) {
    return context.read<AppViewModel>().completeOnboarding(
          _filter,
          years: _years,
          goalId: goalId,
          dailyGoalSeconds: _dailyMinutes * 60,
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: PageView(
          controller: _controller,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            WelcomeScreen(onNext: _next),
            InstrumentSelectScreen(onDone: (filter) {
              _filter = filter;
              _next();
            }),
            DailyTimeStep(onDone: (minutes) {
              _dailyMinutes = minutes;
              _next();
            }),
            FocusStep(onReady: _next),
            YearsStep(onDone: (years) {
              _years = years;
              _next();
            }),
            GoalStep(onDone: _finish),
          ],
        ),
      ),
    );
  }
}
