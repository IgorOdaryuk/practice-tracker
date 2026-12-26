import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/models/practice_session.dart';
import 'package:practice_tracker/viewmodels/streak_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  // Default goal = 20 min. A "met" day needs >= 1200 s; below that is a "gap".
  const goal = SettingsService.defaultDailyGoalSeconds; // 1200
  final now = DateTime(2026, 7, 15, 12); // a Wednesday

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<StreakViewModel> build(FakePracticeRepository repo) async {
    final vm = StreakViewModel(repo, SettingsService(), now: () => now);
    await vm.load();
    return vm;
  }

  // Add a session that lands on the given calendar day (noon, to avoid edges).
  Future<void> practise(
    FakePracticeRepository repo,
    DateTime day, {
    int seconds = goal,
  }) {
    return repo.addSession(
      PracticeSession(
        exerciseId: 'bass_groove',
        durationSeconds: seconds,
        startedAt: DateTime(day.year, day.month, day.day, 12),
      ),
    );
  }

  test('current streak counts consecutive met days ending today', () async {
    final repo = FakePracticeRepository();
    await practise(repo, DateTime(2026, 7, 15)); // today
    await practise(repo, DateTime(2026, 7, 14));
    await practise(repo, DateTime(2026, 7, 13));
    await practise(repo, DateTime(2026, 7, 11)); // gap on the 12th

    final vm = await build(repo);

    expect(vm.currentStreak, 3);
    expect(vm.goalMetToday, isTrue);
  });

  test('an unpracticed today does not break a live streak', () async {
    final repo = FakePracticeRepository();
    // Nothing today (the 15th); yesterday and before are met.
    await practise(repo, DateTime(2026, 7, 14));
    await practise(repo, DateTime(2026, 7, 13));

    final vm = await build(repo);

    expect(vm.currentStreak, 2, reason: 'today in progress must not zero it');
    expect(vm.goalMetToday, isFalse);
  });

  test('streak is zero once yesterday also lapses', () async {
    final repo = FakePracticeRepository();
    await practise(repo, DateTime(2026, 7, 13)); // two days ago, then a gap

    final vm = await build(repo);

    expect(vm.currentStreak, 0);
  });

  test('a day below the goal is a gap, not a streak day', () async {
    final repo = FakePracticeRepository();
    await practise(repo, DateTime(2026, 7, 15), seconds: goal); // met
    await practise(repo, DateTime(2026, 7, 14), seconds: 600); // short → gap

    final vm = await build(repo);

    expect(vm.currentStreak, 1); // only today counts
    expect(vm.progressOn(DateTime(2026, 7, 14)), closeTo(0.5, 0.001));
  });

  test('multiple sessions on one day sum toward the goal', () async {
    final repo = FakePracticeRepository();
    await practise(repo, DateTime(2026, 7, 15), seconds: 700);
    await practise(repo, DateTime(2026, 7, 15), seconds: 700); // 1400 total

    final vm = await build(repo);

    expect(vm.todaySeconds, 1400);
    expect(vm.goalMetToday, isTrue);
    expect(vm.currentStreak, 1);
  });

  test('longest streak spans the best run in history', () async {
    final repo = FakePracticeRepository();
    // A 3-day run in the past.
    await practise(repo, DateTime(2026, 7, 1));
    await practise(repo, DateTime(2026, 7, 2));
    await practise(repo, DateTime(2026, 7, 3));
    // A separate 2-day run ending today.
    await practise(repo, DateTime(2026, 7, 14));
    await practise(repo, DateTime(2026, 7, 15));

    final vm = await build(repo);

    expect(vm.currentStreak, 2);
    expect(vm.longestStreak, 3);
  });

  test('setGoalMinutes re-evaluates met days and persists', () async {
    final repo = FakePracticeRepository();
    await practise(repo, DateTime(2026, 7, 15), seconds: 600);
    await practise(repo, DateTime(2026, 7, 14), seconds: 600);

    final vm = await build(repo);
    expect(vm.currentStreak, 0, reason: '600 s < 20 min goal');

    await vm.setGoalMinutes(
      10,
    ); // today's 600 s now meets it; yesterday kept 20 min
    expect(vm.currentStreak, 1);
    expect(vm.goalMinutes, 10);

    // Persisted for next launch.
    expect(await SettingsService().dailyGoalSeconds(), 600);
  });

  test('goal is clamped to a sane range', () async {
    final vm = await build(FakePracticeRepository());
    await vm.setGoalMinutes(0);
    expect(vm.goalMinutes, 1);
    await vm.setGoalMinutes(9999);
    expect(vm.goalMinutes, 600);
  });

  test('raising the goal keeps the streak already earned', () async {
    final repo = FakePracticeRepository();
    // Three days at the old 20-minute goal, then the goal goes to 45.
    await practise(repo, DateTime(2026, 7, 12));
    await practise(repo, DateTime(2026, 7, 13));
    await practise(repo, DateTime(2026, 7, 14));
    final vm = await build(repo);
    expect(vm.currentStreak, 3);

    await vm.setGoalMinutes(45);
    expect(vm.currentStreak, 3, reason: 'past days keep the goal they had');
    expect(vm.longestStreak, 3);

    // A fresh load reads the stored history the same way.
    final again = await build(repo);
    expect(again.currentStreak, 3);
    expect(again.goalMetToday, isFalse, reason: 'today needs the new 45 min');
  });
}
