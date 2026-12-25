import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/backup_service.dart';
import 'package:practice_tracker/data/metronome_engine.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/main.dart';
import 'package:practice_tracker/models/day_plan.dart';
import 'package:practice_tracker/models/exercise.dart';
import 'package:practice_tracker/models/instrument.dart';
import 'package:practice_tracker/models/practice_session.dart';
import 'package:practice_tracker/theme/app_theme.dart';
import 'package:practice_tracker/ui/report/report_screen.dart';
import 'package:practice_tracker/ui/report/rewards_screen.dart';
import 'package:practice_tracker/ui/report/streak_card.dart';
import 'package:practice_tracker/ui/settings/settings_screen.dart';
import 'package:practice_tracker/ui/widgets/design_kit.dart';
import 'package:practice_tracker/ui/widgets/weekly_report.dart';
import 'package:practice_tracker/viewmodels/rewards_view_model.dart';
import 'package:practice_tracker/viewmodels/streak_view_model.dart';
import 'package:practice_tracker/models/rewards.dart';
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
}
