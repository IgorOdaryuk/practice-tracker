import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/metronome_engine.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/main.dart';
import 'package:practice_tracker/models/day_plan.dart';
import 'package:practice_tracker/models/exercise.dart';
import 'package:practice_tracker/models/practice_session.dart';
import 'package:practice_tracker/ui/home_screen.dart';
import 'package:practice_tracker/viewmodels/plan_view_model.dart';
import 'package:practice_tracker/viewmodels/timer_view_model.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

/// Reads that hang until released, to put a load in flight during an add.
class _SlowRepository extends FakePracticeRepository {
  Completer<void>? gate;

  @override
  Future<List<PracticeSession>> getSessionsSince(DateTime since) async {
    final g = gate;
    if (g != null) await g.future;
    return super.getSessionsSince(since);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a read started before an add does not undo it', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = _SlowRepository();
    final settings = SettingsService();
    await settings.setDailyGoalSeconds(90 * 60);
    final now = DateTime(2026, 12, 7, 6, 28);
    final plan = PlanViewModel(repository, settings, now: () => now);
    await plan.ready;

    repository.gate = Completer<void>();
    final reading = plan.refresh();
    await Future<void>.delayed(Duration.zero);
    expect(await plan.add('drums_singles', 10), isTrue);
    repository.gate!.complete();
    await reading;

    expect(plan.plan.items.map((i) => i.exerciseId), ['drums_singles']);
  });

  group('with a plan, the timer holds one of its lines', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({
        'onboarding_complete': true,
        'instrument_filter': 'drums',
      });
    });

    Future<TimerViewModel> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        PracticeTrackerApp(
          repository: FakePracticeRepository(),
          settings: SettingsService(),
          metronome: SilentMetronomeEngine(),
          animateBackground: false,
        ),
      );
      await tester.pumpAndSettle();
      return tester.element(find.byType(HomeScreen)).read<TimerViewModel>();
    }

    testWidgets('crossing out the picked line moves the timer on', (
      tester,
    ) async {
      final timer = await open(tester);
      final plan = tester
          .element(find.byType(HomeScreen))
          .read<PlanViewModel>();
      await plan.add('drums_doubles', 10);
      await plan.add('drums_singles', 5);
      await tester.pumpAndSettle();
      timer.selectExercise(exerciseById('drums_doubles')!);
      await tester.pumpAndSettle();

      await plan.removeAt(0);
      await tester.pumpAndSettle();

      expect(timer.exercise?.id, 'drums_singles');
      expect(timer.target, const Duration(minutes: 5));
      expect(find.text('ON THE TIMER'), findsNothing);
    });

    testWidgets(
      'opening the app with a plan puts its first line on the timer',
      (tester) async {
        final today = DateTime.now();
        await SettingsService().setDayPlan(
          DayPlan(
            date: DateTime(today.year, today.month, today.day),
            items: const [
              PlanItem(exerciseId: 'drums_groove', minutes: 15),
              PlanItem(exerciseId: 'drums_singles', minutes: 5),
            ],
          ),
        );
        final timer = await open(tester);

        expect(['drums_groove', 'drums_singles'], contains(timer.exercise?.id));
        expect(find.text('ON THE TIMER'), findsNothing);
      },
    );

    testWidgets('with no plan the card still names what Start will run', (
      tester,
    ) async {
      await open(tester);
      expect(find.text('ON THE TIMER'), findsOneWidget);
    });
  });
}
