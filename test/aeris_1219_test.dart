import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/metronome_engine.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/main.dart';
import 'package:practice_tracker/models/day_plan.dart';
import 'package:practice_tracker/models/exercise.dart';
import 'package:practice_tracker/models/instrument.dart';
import 'package:practice_tracker/theme/app_theme.dart';
import 'package:practice_tracker/ui/widgets/weekly_report.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

/// Tester, 19.12: her own exercises were missing from the plan picker until
/// she opened Settings, a planned one came back as "Removed exercise" after a
/// restart, and one she had only just added showed up in the statistics.
/// The same round: the press highlight of a plan line was narrower than the
/// outline of the picked line, and Add did not say what the day already had.
void main() {
  const own = Exercise(
    id: 'custom_1',
    name: 'Left foot clave',
    instrument: Instrument.drums,
    blurb: '',
  );

  Future<SettingsService> seed({bool planned = false}) async {
    SharedPreferences.setMockInitialValues({
      'onboarding_complete': true,
      'instrument_filter': 'drums',
    });
    // As after a cold start: nothing in memory, everything on disk.
    setCustomExercises(const []);
    setRetiredExercises(const []);
    final settings = SettingsService();
    await settings.setDailyGoalSeconds(60 * 60);
    await settings.setCustomExercises(const [own]);
    if (planned) {
      await settings.setDayPlan(
        DayPlan.empty(
          DateTime.now(),
        ).add(exerciseId: own.id, minutes: 10, budgetMinutes: 60)!,
      );
    }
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

  testWidgets('own exercise is offered for the plan right after launch', (
    tester,
  ) async {
    await open(tester, await seed());
    await tester.tap(find.textContaining('Add ('));
    await tester.pumpAndSettle();
    // Own exercises come after the built-in ones, below the fold of the list.
    await tester.scrollUntilVisible(
      find.text(own.name),
      80,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text(own.name), findsOneWidget);
  });

  testWidgets('a planned own exercise keeps its name after a restart', (
    tester,
  ) async {
    await open(tester, await seed(planned: true));
    expect(find.text('Removed exercise'), findsNothing);
    expect(find.text(own.name), findsWidgets);
  });

  testWidgets('Add marks what is already in the plan', (tester) async {
    await open(tester, await seed(planned: true));
    await tester.tap(find.textContaining('Add ('));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('In plan · 10 min'),
      80,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('In plan · 10 min'), findsOneWidget);
  });

  testWidgets('press highlight of a plan line is the outline of the picked', (
    tester,
  ) async {
    await open(tester, await seed(planned: true));
    final ink = tester.getRect(
      find.byKey(const ValueKey('plan-line-custom_1')),
    );
    final outline = tester.getRect(
      find.byKey(const ValueKey('plan-outline-custom_1')),
    );
    expect(ink, outline);
  });

  test('statistics list an own exercise only once played or planned', () {
    setCustomExercises(const [own]);
    setRetiredExercises(const []);
    addTearDown(() => setCustomExercises(const []));
    List<String> ids({int played = 0, Set<String> planned = const {}}) => [
      for (final e in exercisesInReport(
        InstrumentFilter.drums,
        secondsFor: (id) => id == own.id ? played : 0,
        planned: planned,
      ))
        e.id,
    ];
    expect(ids(), isNot(contains(own.id)));
    expect(ids().length, 5, reason: 'built-ins stay, played or not');
    expect(ids(played: 60), contains(own.id));
    expect(ids(planned: {own.id}), contains(own.id));
  });

  test('a removed exercise played this week keeps its line', () {
    setCustomExercises(const []);
    setRetiredExercises(const [own]);
    addTearDown(() => setRetiredExercises(const []));
    final list = exercisesInReport(
      InstrumentFilter.drums,
      secondsFor: (id) => id == own.id ? 120 : 0,
      planned: const {},
    );
    expect(list.map((e) => e.id), contains(own.id));
  });

  testWidgets('Report counts an own exercise only once it is played or planned', (
    tester,
  ) async {
    await open(tester, await seed());
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    // The Exercises tile follows today's plan (25.12): nothing planned, 0/0.
    expect(find.text('0/0'), findsOneWidget);
    expect(find.text('no plan today'), findsOneWidget);
    expect(find.text(own.name), findsNothing);
  });

  testWidgets('Report counts a planned own exercise', (tester) async {
    await open(tester, await seed(planned: true));
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    // One line in today's plan, not ticked yet.
    expect(find.text('0/1'), findsOneWidget);
    expect(find.text('1 left today'), findsOneWidget);
  });

  testWidgets('In plan sits under the name, not beside it', (tester) async {
    await open(tester, await seed(planned: true));
    await tester.ensureVisible(find.textContaining('Add ('));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Add ('));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('In plan · 10 min'),
      80,
      scrollable: find.byType(Scrollable).last,
    );
    final name = tester.getRect(find.text(own.name).last);
    final note = tester.getRect(find.text('In plan · 10 min'));
    expect(note.top, greaterThanOrEqualTo(name.bottom));
    expect(note.left, name.left);
  });

  test('bright blocks take dark ink, the deep violet keeps white', () {
    for (final c in [AppColors.sky, AppColors.coral, AppColors.pink]) {
      expect(AppColors.inkOn(c), AppColors.navyDeep, reason: '$c');
    }
    expect(AppColors.inkOn(AppColors.violetDeep), Colors.white);
  });
}
