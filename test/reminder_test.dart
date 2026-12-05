import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/reminder_plan.dart';
import 'package:practice_tracker/data/reminder_service.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/models/practice_session.dart';
import 'package:practice_tracker/viewmodels/reminder_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

class _RecordingScheduler implements ReminderScheduler {
  List<DateTime> scheduled = [];
  int cancels = 0;
  int permissionAsks = 0;
  bool grant = true;

  @override
  Future<bool> requestPermission() async {
    permissionAsks++;
    return grant;
  }

  @override
  Future<void> schedule(List<DateTime> times, {required String body}) async {
    scheduled = times;
  }

  @override
  Future<void> cancelAll() async {
    cancels++;
    scheduled = [];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('when it is allowed to interrupt', () {
    final now = DateTime(2026, 8, 16, 12, 0); // Sunday midday

    test('books one a day, starting today when the time is still ahead', () {
      final times = ReminderPlan.occurrences(
        now: now,
        hour: 19,
        minute: 0,
        goalMetToday: false,
      );

      expect(times, hasLength(ReminderPlan.horizonDays));
      expect(times.first, DateTime(2026, 8, 16, 19, 0));
      expect(times[1], DateTime(2026, 8, 17, 19, 0));
      // Exactly one per calendar day — the whole point is not to nag twice.
      expect(times.map((t) => t.day).toSet(), hasLength(times.length));
    });

    test('skips today once the time has already gone by', () {
      // A reminder about a day that is already spent is noise.
      final times = ReminderPlan.occurrences(
        now: now,
        hour: 9,
        minute: 0,
        goalMetToday: false,
      );

      expect(times.first, DateTime(2026, 8, 17, 9, 0));
    });

    test('skips today when the goal is already met', () {
      // Being told to do the thing you just did is how an app teaches you to
      // ignore it.
      final times = ReminderPlan.occurrences(
        now: now,
        hour: 19,
        minute: 0,
        goalMetToday: true,
      );

      expect(times.first, DateTime(2026, 8, 17, 19, 0));
    });

    test('the exact minute counts as past, not as still ahead', () {
      final times = ReminderPlan.occurrences(
        now: DateTime(2026, 8, 16, 19, 0),
        hour: 19,
        minute: 0,
        goalMetToday: false,
      );

      expect(times.first, DateTime(2026, 8, 17, 19, 0));
    });

    test('keeps the wall-clock time across a change of clocks', () {
      // Stepping by whole days through the DateTime constructor, rather than by
      // adding 24 hours, is what keeps 19:00 at 19:00 through a DST change. A
      // reminder that slides an hour is a reminder people switch off.
      final times = ReminderPlan.occurrences(
        now: DateTime(2026, 10, 24, 12, 0),
        hour: 19,
        minute: 0,
        goalMetToday: false,
      );

      for (final at in times) {
        expect(at.hour, 19);
        expect(at.minute, 0);
      }
    });

    test('refuses a time that is not a time', () {
      expect(
        () => ReminderPlan.occurrences(
          now: now,
          hour: 24,
          minute: 0,
          goalMetToday: false,
        ),
        throwsArgumentError,
      );
      expect(
        () => ReminderPlan.occurrences(
          now: now,
          hour: 9,
          minute: 60,
          goalMetToday: false,
        ),
        throwsArgumentError,
      );
    });
  });

  group('turning it on and off', () {
    late _RecordingScheduler scheduler;
    late FakePracticeRepository repository;
    late SettingsService settings;
    final now = DateTime(2026, 8, 16, 12, 0);

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      scheduler = _RecordingScheduler();
      repository = FakePracticeRepository();
      settings = SettingsService();
    });

    ReminderViewModel build() =>
        ReminderViewModel(scheduler, settings, repository, now: () => now);

    test('off by default — nothing is scheduled behind the user', () async {
      final reminder = build();
      await reminder.ready;

      expect(reminder.enabled, isFalse);
      expect(scheduler.scheduled, isEmpty);
    });

    test('turning it on asks permission and then books the week', () async {
      final reminder = build();
      await reminder.setEnabled(true);

      expect(scheduler.permissionAsks, 1);
      expect(reminder.enabled, isTrue);
      expect(scheduler.scheduled, hasLength(ReminderPlan.horizonDays));
    });

    test('a refused permission leaves the switch off, not lying', () async {
      // A switch that stays on while the OS silently drops every notification
      // is worse than one that never turned on.
      scheduler.grant = false;
      final reminder = build();
      await reminder.setEnabled(true);

      expect(reminder.enabled, isFalse);
      expect(reminder.permissionRefused, isTrue);
      expect(scheduler.scheduled, isEmpty);
    });

    test('turning it off cancels everything pending', () async {
      final reminder = build();
      await reminder.setEnabled(true);
      await reminder.setEnabled(false);

      expect(scheduler.cancels, greaterThanOrEqualTo(1));
      expect(scheduler.scheduled, isEmpty);
    });

    test('a day already practised drops out of the schedule', () async {
      // The reminder disappears once the day is done, rather than arriving to
      // congratulate nobody.
      await settings.setDailyGoalSeconds(20 * 60);
      await repository.addSession(
        PracticeSession(
          exerciseId: 'scales',
          durationSeconds: 25 * 60,
          startedAt: DateTime(2026, 8, 16, 10, 0),
        ),
      );

      final reminder = build();
      await reminder.setEnabled(true);

      expect(scheduler.scheduled.first.day, 17);
    });

    test('changing the time rebooks at the new one', () async {
      final reminder = build();
      await reminder.setEnabled(true);
      await reminder.setTime(hour: 21, minute: 30);

      expect(reminder.hour, 21);
      expect(reminder.minute, 30);
      expect(scheduler.scheduled.first, DateTime(2026, 8, 16, 21, 30));
    });

    test('changing the time while off schedules nothing', () async {
      final reminder = build();
      await reminder.ready;
      await reminder.setTime(hour: 8, minute: 0);

      expect(scheduler.scheduled, isEmpty);
    });

    test('the time survives a restart', () async {
      final reminder = build();
      await reminder.setEnabled(true);
      await reminder.setTime(hour: 7, minute: 15);

      final reopened = ReminderViewModel(
        _RecordingScheduler(),
        SettingsService(),
        repository,
        now: () => now,
      );
      await reopened.ready;

      expect(reopened.enabled, isTrue);
      expect(reopened.hour, 7);
      expect(reopened.minute, 15);
    });
  });
}
