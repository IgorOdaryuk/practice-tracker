import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/purchase_service.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/models/exercise.dart';
import 'package:practice_tracker/models/practice_session.dart';
import 'package:practice_tracker/models/rewards.dart';
import 'package:practice_tracker/viewmodels/access_view_model.dart';
import 'package:practice_tracker/viewmodels/report_view_model.dart';
import 'package:practice_tracker/viewmodels/streak_view_model.dart';
import 'package:practice_tracker/viewmodels/timer_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'access_view_model_test.dart' show FakePurchaseBackend;
import 'fakes.dart';

/// Adversarial pass: each group states a way the app could be wrong and then
/// tries to make it happen. These are not confirmations that the happy path
/// works — the happy paths already have tests. Everything here is a hypothesis
/// about a boundary, a clock, or a user doing something out of order.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final exercise = kExercises.first;

  PracticeSession session(DateTime at, int minutes) => PracticeSession(
    exerciseId: exercise.id,
    durationSeconds: minutes * 60,
    startedAt: at,
  );

  group('the clock moves', () {
    late DateTime clock;
    DateTime now() => clock;

    setUp(() {
      clock = DateTime(2026, 8, 16, 12);
      SharedPreferences.setMockInitialValues({});
    });

    test(
      'a device clock set backwards mid-session cannot show a negative time',
      () {
        final vm = TimerViewModel(FakePracticeRepository(), now: now);
        addTearDown(vm.dispose);
        vm.selectExercise(exercise);
        vm.start();

        // The user (or the network) moves the clock back an hour mid-session.
        clock = clock.subtract(const Duration(hours: 1));
        vm.refreshFromClock();

        expect(vm.elapsed, Duration.zero);
        expect(vm.elapsed.isNegative, isFalse);
      },
    );

    test(
      'a session logged one minute before midnight counts on its own day',
      () async {
        final repo = FakePracticeRepository();
        await repo.addSession(session(DateTime(2026, 8, 15, 23, 59), 40));
        final streak = StreakViewModel(repo, SettingsService(), now: now);
        addTearDown(streak.dispose);
        await streak.load();

        expect(streak.secondsOn(DateTime(2026, 8, 15)), 40 * 60);
        expect(streak.secondsOn(DateTime(2026, 8, 16)), 0);
      },
    );
  });

  group('week boundaries', () {
    test(
      'a session exactly at Monday midnight belongs to the new week',
      () async {
        final monday = ReportViewModel.startOfWeek(DateTime(2026, 8, 16, 12));
        final repo = FakePracticeRepository();
        await repo.addSession(session(monday, 30));
        await repo.addSession(
          session(monday.subtract(const Duration(seconds: 1)), 45),
        );

        final report = ReportViewModel(
          repo,
          now: () => DateTime(2026, 8, 16, 12),
        );
        addTearDown(report.dispose);
        await report.load();

        expect(report.sessionCount, 1, reason: 'the second one is last week');
        expect(report.total, const Duration(minutes: 30));
      },
    );
  });

  group('streak boundaries', () {
    late DateTime clock;
    DateTime now() => clock;

    setUp(() {
      clock = DateTime(2026, 8, 16, 20);
      SharedPreferences.setMockInitialValues({});
    });

    test('practice exactly equal to the goal counts as met', () async {
      final repo = FakePracticeRepository();
      await repo.addSession(session(DateTime(2026, 8, 16, 9), 20));
      final streak = StreakViewModel(repo, SettingsService(), now: now);
      addTearDown(streak.dispose);
      await streak.load();

      expect(streak.goalMinutes, 20, reason: 'the default goal');
      expect(streak.goalMetToday, isTrue);
      expect(streak.currentStreak, 1);
    });

    test(
      'lowering the goal counts from today, past days keep their goal',
      () async {
        final repo = FakePracticeRepository();
        for (var daysAgo = 0; daysAgo < 4; daysAgo++) {
          await repo.addSession(
            session(DateTime(2026, 8, 16 - daysAgo, 9), 12),
          );
        }
        final streak = StreakViewModel(repo, SettingsService(), now: now);
        addTearDown(streak.dispose);
        await streak.load();

        expect(
          streak.currentStreak,
          0,
          reason: '12 min is under the 20 min goal',
        );

        await streak.setGoalMinutes(10);
        expect(
          streak.currentStreak,
          1,
          reason: 'only today meets the new goal; past days had 20 min',
        );
      },
    );

    test('several short sessions in one day add up to the goal', () async {
      final repo = FakePracticeRepository();
      await repo.addSession(session(DateTime(2026, 8, 16, 9), 7));
      await repo.addSession(session(DateTime(2026, 8, 16, 14), 7));
      await repo.addSession(session(DateTime(2026, 8, 16, 19), 6));

      final streak = StreakViewModel(repo, SettingsService(), now: now);
      addTearDown(streak.dispose);
      await streak.load();

      expect(streak.goalMetToday, isTrue);
    });

    test('a gap of one day breaks the streak', () async {
      final repo = FakePracticeRepository();
      await repo.addSession(session(DateTime(2026, 8, 16, 9), 30)); // today
      await repo.addSession(session(DateTime(2026, 8, 14, 9), 30)); // skip 15th
      await repo.addSession(session(DateTime(2026, 8, 13, 9), 30));

      final streak = StreakViewModel(repo, SettingsService(), now: now);
      addTearDown(streak.dispose);
      await streak.load();

      expect(streak.currentStreak, 1);
      expect(streak.longestStreak, 2);
    });
  });

  group('the trial cannot be gamed', () {
    late DateTime clock;
    DateTime now() => clock;

    setUp(() {
      clock = DateTime(2026, 8, 16, 12);
      SharedPreferences.setMockInitialValues({});
    });

    Future<AccessViewModel> build(FakePurchaseBackend backend) async {
      final vm = AccessViewModel(backend, SettingsService(), now: now);
      addTearDown(vm.dispose);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return vm;
    }

    test(
      'winding the device clock back does not extend the free period',
      () async {
        final vm = await build(FakePurchaseBackend(boughtAt: clock));
        await vm.startTrial();
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // Four days in, the user sets the clock back a year to keep the trial.
        clock = clock.add(const Duration(days: 4));
        expect(vm.trialDaysLeft, 3);

        clock = clock.subtract(const Duration(days: 365));
        expect(
          vm.trialDaysLeft,
          lessThanOrEqualTo(Products.trialLength.inDays),
          reason: 'a rolled-back clock must not mint extra days',
        );
        expect(
          vm.trialDaysLeft,
          3,
          reason: 'time is measured from the high mark',
        );

        // And once the period is genuinely over, going back does not reopen it.
        clock = clock.add(const Duration(days: 365 + 10));
        expect(vm.hasAccess, isFalse);
        clock = clock.subtract(const Duration(days: 20));
        expect(
          vm.hasAccess,
          isFalse,
          reason: 'the past cannot buy access back',
        );
      },
    );

    test(
      'a trial and a purchase arriving together leave the user unlocked',
      () async {
        final backend = FakePurchaseBackend(boughtAt: clock);
        final vm = await build(backend);

        await vm.startTrial();
        await vm.unlock();
        await Future<void>.delayed(const Duration(milliseconds: 20));

        clock = clock.add(const Duration(days: 999));
        expect(vm.hasAccess, isTrue);
      },
    );

    test('the last hour of the trial still grants access', () async {
      final vm = await build(FakePurchaseBackend(boughtAt: clock));
      await vm.startTrial();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      clock = clock
          .add(const Duration(days: 7))
          .subtract(const Duration(hours: 1));
      expect(vm.hasAccess, isTrue, reason: 'still inside seven days');

      clock = clock.add(const Duration(hours: 2));
      expect(vm.hasAccess, isFalse, reason: 'and out the other side');
    });
  });

  group('rewards thresholds', () {
    test('landing exactly on a tier unlocks it', () {
      final tier = kRewardTiers.first;
      // Beats are earned at one per six seconds.
      final secondsForTier = tier.beats * 6;

      expect(beatsFromSeconds(secondsForTier), tier.beats);
      expect(nextTierAfter(tier.beats)?.beats, kRewardTiers[1].beats);
      expect(nextTierAfter(kRewardTiers.last.beats), isNull);
    });

    test('a partial minute does not round up into free Beats', () {
      expect(beatsFromSeconds(5), 0);
      expect(beatsFromSeconds(11), 1);
    });
  });
}
