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
void main() {
  // A bass player's own exercise, tagged guitar in Settings.
  const own = Exercise(
    id: 'custom_1',
    name: 'Guitar riff test',
    instrument: Instrument.guitar,
    blurb: '',
  );

  tearDown(() {
    setCustomExercises(const []);
    setRetiredExercises(const []);
  });

  Future<SettingsService> seed({bool planned = false}) async {
    SharedPreferences.setMockInitialValues({
      'onboarding_complete': true,
      'instrument_filter': 'bass',
    });
    setCustomExercises(const []);
    setRetiredExercises(const []);
    final settings = SettingsService();
    await settings.setDailyGoalSeconds(20 * 60);
    await settings.setCustomExercises(const [own]);
    if (planned) {
      await settings.setDayPlan(
        DayPlan.empty(
          DateTime.now(),
        ).add(exerciseId: own.id, minutes: 10, budgetMinutes: 20)!,
      );
    }
    return settings;
  }

  Future<void> open(
    WidgetTester tester,
    SettingsService settings, {
    FakePracticeRepository? repository,
  }) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      PracticeTrackerApp(
        repository: repository ?? FakePracticeRepository(),
        settings: settings,
        metronome: SilentMetronomeEngine(),
        animateBackground: false,
      ),
    );
    await tester.pumpAndSettle();
  }

  PracticeSession playedToday(String id, {int minutes = 20}) {
    final now = DateTime.now();
    // Earlier today, never before midnight.
    final start = now.subtract(Duration(minutes: minutes + 1));
    return PracticeSession(
      exerciseId: id,
      durationSeconds: minutes * 60,
      startedAt: start.day == now.day
          ? start
          : DateTime(now.year, now.month, now.day),
    );
  }

  group('own exercise of another instrument', () {
    test('is in the catalogue of the chosen instrument', () {
      setCustomExercises(const [own]);
      final bass = exercisesFor(InstrumentFilter.bass);
      expect(bass.map((e) => e.id), contains(own.id));
      // Built-ins keep their instrument.
      expect(bass.where((e) => e.instrument == Instrument.guitar), [own]);
      expect(bass.length, 6);
    });

    test('a removed one played this week keeps its report line', () {
      setRetiredExercises(const [own]);
      final list = exercisesInReport(
        InstrumentFilter.bass,
        secondsFor: (id) => id == own.id ? 120 : 0,
        planned: const {},
      );
      expect(list.map((e) => e.id), contains(own.id));
    });

    testWidgets('can be added to the plan', (tester) async {
      await open(tester, await seed());
      await tester.tap(find.textContaining('Add ('));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(own.name),
        80,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text(own.name), findsOneWidget);
    });

    testWidgets('planned, it is on the timer', (tester) async {
      await open(tester, await seed(planned: true));
      expect(find.text('Start · ${own.name}'), findsOneWidget);
    });

    testWidgets('played, it counts in minutes, Report, streak and Beats', (
      tester,
    ) async {
      final repository = FakePracticeRepository();
      // Ten minutes against a goal of 20: the goal-met pill stays off, the
      // test font is too wide for it beside the streak number.
      await repository.addSession(playedToday(own.id, minutes: 10));
      await open(tester, await seed(), repository: repository);

      expect(find.text('10 of 20 min today'), findsOneWidget);

      await tester.tap(find.text('Report'));
      await tester.pumpAndSettle();
      final report = find.byType(ReportScreen);
      // The Exercises tile follows today's plan (25.12), empty here.
      expect(
        find.descendant(of: report, matching: find.text('0/0')),
        findsOneWidget,
      );
      // Today in the streak card.
      expect(
        find.descendant(
          of: find.byType(StreakCard),
          matching: find.text('10 / 20 min', findRichText: true),
        ),
        findsOneWidget,
      );
      final streak = tester.element(report).read<StreakViewModel>();
      // What the streak and the minutes chart (painted, not text) read.
      expect(streak.todaySeconds, 600);
      expect(streak.secondsOn(streak.today), 600);
      // The coverage bars, further down the list.
      final ownBar = find.descendant(
        of: find.byType(WeeklyReport),
        matching: find.text(own.name),
      );
      await tester.scrollUntilVisible(
        ownBar,
        200,
        scrollable: find
            .descendant(of: report, matching: find.byType(Scrollable))
            .first,
      );
      expect(ownBar, findsOneWidget);

      await tester.tap(find.text('Rewards'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(RewardsScreen),
          matching: find.text('10m 00s practiced all-time'),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .element(find.byType(RewardsScreen))
            .read<RewardsViewModel>()
            .beats,
        beatsFromSeconds(600),
      );
      expect(beatsFromSeconds(600), greaterThan(0));
    });

    test('goes through backup and restore with its sessions', () async {
      final settings = await seed();
      setCustomExercises(const [own]);
      final repository = FakePracticeRepository();
      await repository.addSession(playedToday(own.id));
      final file = await BackupService(repository, settings).export();

      SharedPreferences.setMockInitialValues({});
      setCustomExercises(const []);
      final fresh = FakePracticeRepository();
      final freshSettings = SettingsService();
      await BackupService(fresh, freshSettings).import(file);

      final restored = (await freshSettings.customExercises()).single;
      expect(restored.instrument, Instrument.guitar);
      expect(
        exercisesFor(InstrumentFilter.bass).map((e) => e.id),
        contains(own.id),
      );
      expect((await fresh.getSessions()).single.exerciseId, own.id);
    });
  });

  group('lines up with the cards', () {
    Rect tabBar(WidgetTester tester) => tester.getRect(
      find
          .ancestor(of: find.text('Path'), matching: find.byType(GlassCard))
          .first,
    );

    testWidgets('Report: title, Beats pill and tab bar', (tester) async {
      await open(tester, await seed());
      await tester.tap(find.text('Report'));
      await tester.pumpAndSettle();

      final card = tester.getRect(find.byType(StreakCard));
      final title = tester.getRect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Report')),
      );
      final pill = tester.getRect(
        find.descendant(
          of: find.byType(ReportScreen),
          matching: find.textContaining('Beats'),
        ),
      );
      final glass = tester.getRect(
        find
            .ancestor(
              of: find.descendant(
                of: find.byType(ReportScreen),
                matching: find.textContaining('Beats'),
              ),
              matching: find.byType(Padding),
            )
            .first,
      );
      expect(title.left, card.left);
      expect(glass.right, closeTo(card.right, 0.01));
      expect(pill.right, lessThanOrEqualTo(card.right));
      final bar = tabBar(tester);
      expect(bar.left, card.left);
      expect(bar.width, card.width);
    });

    testWidgets('Rewards: title, label and tab bar', (tester) async {
      await open(tester, await seed());
      await tester.tap(find.text('Rewards'));
      await tester.pumpAndSettle();

      final card = tester.getRect(
        find
            .descendant(
              of: find.byType(RewardsScreen),
              matching: find.byType(ColorBlock),
            )
            .first,
      );
      final title = tester.getRect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Rewards'),
        ),
      );
      expect(title.left, card.left);
      final bar = tabBar(tester);
      expect(bar.left, card.left);
      expect(bar.width, card.width);

      // The small label of the Report cards, in sentence case.
      expect(find.text('REWARD LADDER'), findsNothing);
      final label = tester.widget<Text>(find.text('Reward ladder'));
      final context = tester.element(find.text('Reward ladder'));
      expect(label.style, cardLabelStyle(context));
    });
  });

  testWidgets('Settings closes with a swipe from the left edge', (
    tester,
  ) async {
    await open(tester, await seed());
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);

    await tester.dragFrom(const Offset(5, 400), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsNothing);
  });

  testWidgets('a short swipe from the edge leaves Settings open', (
    tester,
  ) async {
    await open(tester, await seed());
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    final gesture = await tester.startGesture(const Offset(5, 400));
    await gesture.moveBy(const Offset(20, 0));
    await tester.pump(const Duration(milliseconds: 500));
    await gesture.moveBy(const Offset(20, 0));
    await tester.pump(const Duration(milliseconds: 500));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('a long name takes two lines in the plan', (tester) async {
    const long = Exercise(
      id: 'custom_2',
      name: 'Slow chromatic walk up and down the neck with a metronome',
      instrument: Instrument.bass,
      blurb: '',
    );
    SharedPreferences.setMockInitialValues({
      'onboarding_complete': true,
      'instrument_filter': 'bass',
    });
    final settings = SettingsService();
    await settings.setCustomExercises(const [long]);
    await settings.setDayPlan(
      DayPlan.empty(
        DateTime.now(),
      ).add(exerciseId: long.id, minutes: 10, budgetMinutes: 20)!,
    );
    await open(tester, settings);

    final line = find.descendant(
      of: find.byKey(const ValueKey('plan-line-custom_2')),
      matching: find.text(long.name),
    );
    expect(tester.widget<Text>(line).maxLines, 2);
  });

  testWidgets('welcome cards: none in the button violet, all in dark ink', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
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
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    final blocks = tester
        .widgetList<ColorBlock>(find.byType(ColorBlock))
        .toList();
    expect(blocks.map((b) => b.color), [
      AppColors.sky,
      AppColors.lime,
      AppColors.coral,
    ]);
    for (final text in [
      'Time every session in a single tap',
      'A weekly report shows what you practiced and what you keep skipping',
      'Earn Beats for every minute and unlock rewards as you grow',
    ]) {
      expect(
        tester.widget<Text>(find.text(text)).style?.color,
        AppColors.navyDeep,
      );
    }
    for (final icon in [Icons.timer_outlined, Icons.bar_chart_rounded]) {
      final context = tester.element(find.byIcon(icon));
      expect(IconTheme.of(context).color, AppColors.navyDeep);
    }
  });
}
