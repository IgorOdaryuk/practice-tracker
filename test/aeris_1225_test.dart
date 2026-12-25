import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/metronome_engine.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/main.dart';
import 'package:practice_tracker/models/day_plan.dart';
import 'package:practice_tracker/models/exercise.dart';
import 'package:practice_tracker/models/instrument.dart';
import 'package:practice_tracker/models/practice_session.dart';
import 'package:practice_tracker/ui/report/report_screen.dart';
import 'package:practice_tracker/ui/widgets/weekly_report.dart';
import 'package:practice_tracker/viewmodels/plan_view_model.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

/// Tester, 24.12: an own exercise tagged with another instrument than the one
/// picked at onboarding was counted nowhere; titles, the Beats pill and the
/// tab bar did not line up with the cards; Settings had no swipe back.
/// Tester, 25.12: own exercises could only be deleted and typed again, and a
/// picked own exercise opened into an empty block with Change in a corner.
void main() {
  const own = Exercise(
    id: 'custom_1',
    name: 'g yea',
    instrument: Instrument.guitar,
    blurb: '',
  );

  tearDown(() {
    setCustomExercises(const []);
    setRetiredExercises(const []);
  });

  Future<SettingsService> seed() async {
    SharedPreferences.setMockInitialValues({
      'onboarding_complete': true,
      'instrument_filter': 'bass',
    });
    setCustomExercises(const []);
    setRetiredExercises(const []);
    final settings = SettingsService();
    await settings.setDailyGoalSeconds(60 * 60);
    await settings.setCustomExercises(const [own]);
    await settings.setDayPlan(
      DayPlan.empty(DateTime.now())
          .add(exerciseId: own.id, minutes: 15, budgetMinutes: 60)!
          .add(exerciseId: 'bass_pluck', minutes: 5, budgetMinutes: 60)!,
    );
    return settings;
  }

  Future<void> open(WidgetTester tester, SettingsService settings) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      PracticeTrackerApp(
        repository: FakePracticeRepository(),
        settings: settings,
        metronome: SilentMetronomeEngine(),
        animateBackground: false,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a tap on an own exercise in Settings renames it everywhere', (
    tester,
  ) async {
    final settings = await seed();
    await open(tester, settings);
    expect(find.text('g yea'), findsWidgets);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tap an exercise to rename it'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('own-custom_1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('own-custom_1')));
    await tester.pumpAndSettle();
    expect(find.text('Edit exercise'), findsOneWidget);

    final field = find.byKey(const ValueKey('edit-exercise-name'));
    // An empty name is refused and says why.
    await tester.enterText(field, '   ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Give it a name first'), findsOneWidget);

    await tester.enterText(field, 'G major scale');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Bass').last);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Edit exercise'), findsNothing);

    final stored = await settings.customExercises();
    expect(stored.single.id, 'custom_1');
    expect(stored.single.name, 'G major scale');
    expect(stored.single.instrument, Instrument.bass);
    expect(customExercises.single.name, 'G major scale');

    // Back on Practice the plan already shows the new name.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('g yea'), findsNothing);
    expect(find.text('G major scale'), findsWidgets);
  });

  testWidgets('a picked own exercise stays one row with Change in it', (
    tester,
  ) async {
    await open(tester, await seed());
    final row = find.byKey(const ValueKey('plan-line-custom_1'));
    final before = tester.getSize(row).height;
    await tester.tap(row);
    await tester.pumpAndSettle();
    final after = tester.getSize(row).height;
    expect(after, before);
    expect(find.byKey(const ValueKey('plan-change-custom_1')), findsOneWidget);

    // A built-in still opens with its description and Change below.
    final builtIn = find.byKey(const ValueKey('plan-line-bass_pluck'));
    final builtBefore = tester.getSize(builtIn).height;
    await tester.tap(builtIn);
    await tester.pumpAndSettle();
    expect(tester.getSize(builtIn).height, greaterThan(builtBefore));
    expect(find.byKey(const ValueKey('plan-change-bass_pluck')), findsNothing);
    expect(find.text('Change'), findsOneWidget);
  });

  testWidgets('Report Exercises counts today\'s plan and follows it at once', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'onboarding_complete': true,
      'instrument_filter': 'bass',
    });
    setCustomExercises(const []);
    setRetiredExercises(const []);
    final settings = SettingsService();
    await settings.setDailyGoalSeconds(45 * 60);
    await settings.setCustomExercises(const [own]);
    final repository = FakePracticeRepository();
    // Five minutes of Plucking already played today.
    await repository.addSession(
      PracticeSession(
        exerciseId: 'bass_pluck',
        startedAt: DateTime.now().subtract(const Duration(minutes: 6)),
        durationSeconds: 5 * 60,
      ),
    );
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      PracticeTrackerApp(
        repository: repository,
        settings: settings,
        metronome: SilentMetronomeEngine(),
        animateBackground: false,
      ),
    );
    await tester.pumpAndSettle();
    Future<void> report() async {
      await tester.tap(find.text('Report'));
      await tester.pumpAndSettle();
    }

    await report();
    expect(
      find.text('0/0'),
      findsOneWidget,
      reason: 'empty plan, no library count',
    );
    // The bars below follow the plan too: only what was played this week.
    final pluck = exerciseById('bass_pluck')!.name;
    final fingers = exerciseById('bass_fingers')!.name;
    Finder bar(String name) => find.descendant(
      of: find.byType(WeeklyReport),
      matching: find.text(name),
    );
    Future<void> toTop() async {
      await tester.drag(
        find
            .descendant(
              of: find.byType(ReportScreen),
              matching: find.byType(Scrollable),
            )
            .first,
        const Offset(0, 4000),
      );
      await tester.pumpAndSettle();
    }

    Future<void> toBars() => tester.scrollUntilVisible(
      find.byType(WeeklyReport),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ReportScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await toBars();
    expect(bar(pluck), findsOneWidget);
    expect(bar(fingers), findsNothing, reason: 'not planned, not played');
    expect(find.text('not played'), findsNothing);

    final plan = tester
        .element(find.byType(ReportScreen))
        .read<PlanViewModel>();
    await plan.add('bass_fingers', 5);
    await plan.add('bass_pluck', 5);
    await tester.pumpAndSettle();
    await toTop();
    expect(
      find.text('1/2'),
      findsOneWidget,
      reason: 'plucking done, warm-up not',
    );
    expect(find.text('1 left today'), findsOneWidget);
    await toBars();
    expect(bar(fingers), findsOneWidget, reason: 'planned shows up at once');
    expect(find.text('not played'), findsOneWidget);

    await plan.add(own.id, 15);
    await tester.pumpAndSettle();
    await toTop();
    expect(
      find.text('1/3'),
      findsOneWidget,
      reason: 'own exercise in the plan counts once',
    );

    await plan.removeAt(0);
    await tester.pumpAndSettle();
    await toTop();
    expect(
      find.text('1/2'),
      findsOneWidget,
      reason: 'removing a line updates at once',
    );
    await toBars();
    expect(bar(fingers), findsNothing, reason: 'taken out of the plan');
    expect(bar(own.name), findsOneWidget);
    expect(bar(pluck), findsOneWidget, reason: 'played this week stays');
  });
}
