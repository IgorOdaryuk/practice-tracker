import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/models/day_plan.dart';
import 'package:practice_tracker/models/practice_session.dart';
import 'package:practice_tracker/viewmodels/plan_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakePracticeRepository repository;
  late SettingsService settings;
  final now = DateTime(2026, 8, 16, 12);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repository = FakePracticeRepository();
    settings = SettingsService();
  });

  PlanViewModel build() => PlanViewModel(repository, settings, now: () => now);

  test('the budget is the daily goal, not a separate number', () async {
    await settings.setDailyGoalSeconds(45 * 60);
    final plan = build();
    await plan.ready;

    expect(plan.budgetMinutes, 45);
    expect(plan.remainingMinutes, 45);
  });

  test('planning past the goal is refused', () async {
    // The whole point: you cannot write down a day you have not got time for.
    await settings.setDailyGoalSeconds(20 * 60);
    final plan = build();
    await plan.ready;

    expect(await plan.add('bass_scales', 15), isTrue);
    expect(await plan.add('bass_groove', 10), isFalse);
    expect(plan.plannedMinutes, 15);
    expect(plan.remainingMinutes, 5);
  });

  test('left open past midnight, the next add starts a fresh day', () async {
    // A tester added exercises at 00:05 and they were already crossed out:
    // the plan still held yesterday's minutes from when it was read at 23:50.
    await settings.setDailyGoalSeconds(60 * 60);
    var clock = DateTime(2026, 12, 5, 23, 50);
    await repository.addSession(
      PracticeSession(
        exerciseId: 'bass_scales',
        durationSeconds: 10 * 60,
        startedAt: DateTime(2026, 12, 5, 21),
      ),
    );
    final plan = PlanViewModel(repository, settings, now: () => clock);
    await plan.ready;
    await plan.add('bass_scales', 10);
    expect(plan.isDone(plan.plan.items.single), isTrue);

    clock = DateTime(2026, 12, 6, 0, 5);
    expect(await plan.add('bass_scales', 10), isTrue);
    expect(plan.plan.items, hasLength(1));
    expect(plan.doneMinutesFor(plan.plan.items.single), 0);
    expect(plan.isDone(plan.plan.items.single), isFalse);
  });

  test('practice ticks a line off', () async {
    await settings.setDailyGoalSeconds(20 * 60);
    final plan = build();
    await plan.ready;
    await plan.add('bass_scales', 10);

    await repository.addSession(
      PracticeSession(
        exerciseId: 'bass_scales',
        durationSeconds: 10 * 60,
        startedAt: DateTime(2026, 8, 16, 9),
      ),
    );
    await plan.refresh();

    final item = plan.plan.items.single;
    expect(plan.doneMinutesFor(item), 10);
    expect(plan.isDone(item), isTrue);
  });

  test('overplaying a line does not overflow it', () async {
    await settings.setDailyGoalSeconds(20 * 60);
    final plan = build();
    await plan.ready;
    await plan.add('bass_scales', 5);

    await repository.addSession(
      PracticeSession(
        exerciseId: 'bass_scales',
        durationSeconds: 30 * 60,
        startedAt: DateTime(2026, 8, 16, 9),
      ),
    );
    await plan.refresh();

    // "12/5m" would be nonsense on the row.
    expect(plan.doneMinutesFor(plan.plan.items.single), 5);
  });

  test("yesterday's practice does not tick today's plan", () async {
    await settings.setDailyGoalSeconds(20 * 60);
    await repository.addSession(
      PracticeSession(
        exerciseId: 'bass_scales',
        durationSeconds: 30 * 60,
        startedAt: DateTime(2026, 8, 15, 19),
      ),
    );

    final plan = build();
    await plan.ready;
    await plan.add('bass_scales', 10);

    expect(plan.doneMinutesFor(plan.plan.items.single), 0);
  });

  test("yesterday's plan does not carry over", () async {
    // Today starts empty rather than inheriting intentions that already went
    // unmet once.
    await settings.setDayPlan(
      DayPlan.empty(
        DateTime(2026, 8, 15),
      ).add(exerciseId: 'bass_scales', minutes: 10, budgetMinutes: 20)!,
    );

    final plan = build();
    await plan.ready;

    expect(plan.isEmpty, isTrue);
    expect(plan.remainingMinutes, 20);
  });

  test("today's plan survives a restart", () async {
    final plan = build();
    await plan.ready;
    await plan.add('bass_scales', 10);

    final reopened = PlanViewModel(repository, settings, now: () => now);
    await reopened.ready;

    expect(reopened.plan.items.single.exerciseId, 'bass_scales');
    expect(reopened.plannedMinutes, 10);
  });

  test(
    'lowering the goal below what is planned shows no negative time',
    () async {
      await settings.setDailyGoalSeconds(45 * 60);
      final plan = build();
      await plan.ready;
      await plan.add('bass_scales', 40);

      await settings.setDailyGoalSeconds(20 * 60);
      await plan.refresh();

      expect(plan.remainingMinutes, 0);
      // And nothing more can be added on top of an already-over plan.
      expect(await plan.add('bass_groove', 5), isFalse);
    },
  );

  test('removing frees the time again', () async {
    await settings.setDailyGoalSeconds(20 * 60);
    final plan = build();
    await plan.ready;
    await plan.add('bass_scales', 15);
    await plan.removeAt(0);

    expect(plan.isEmpty, isTrue);
    expect(plan.remainingMinutes, 20);
    expect(await plan.add('bass_groove', 20), isTrue);
  });
}
