import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/backup_service.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/models/exercise.dart';
import 'package:practice_tracker/models/instrument.dart';
import 'package:practice_tracker/models/practice_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakePracticeRepository repository;
  late SettingsService settings;
  late BackupService backup;

  final now = DateTime(2026, 8, 16, 21, 30);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repository = FakePracticeRepository();
    settings = SettingsService();
    backup = BackupService(repository, settings, now: () => now);
  });

  PracticeSession session(
    String exerciseId,
    DateTime startedAt, {
    int seconds = 600,
    String note = '',
  }) => PracticeSession(
    exerciseId: exerciseId,
    durationSeconds: seconds,
    startedAt: startedAt,
    note: note,
  );

  test(
    'a removed exercise keeps its name through a backup and a restore',
    () async {
      const gone = Exercise(
        id: 'custom_9',
        name: 'Old warm-up',
        instrument: Instrument.bass,
        blurb: '',
      );
      await settings.setRetiredExercises(const [gone]);
      await repository.addSession(session(gone.id, DateTime(2026, 8, 10, 9)));
      final file = await backup.export();

      SharedPreferences.setMockInitialValues({});
      setRetiredExercises(const []);
      addTearDown(() => setRetiredExercises(const []));
      final fresh = SettingsService();
      await BackupService(
        FakePracticeRepository(),
        fresh,
        now: () => now,
      ).import(file);

      expect((await fresh.retiredExercises()).map((e) => e.name), [
        'Old warm-up',
      ]);
      expect(exerciseName(gone.id), 'Old warm-up');
    },
  );

  group('export', () {
    test('carries every session and the onboarding answers', () async {
      await repository.addSession(session('scales', DateTime(2026, 8, 10, 9)));
      await repository.addSession(
        session('groove', DateTime(2026, 8, 11, 18), note: 'hi'),
      );
      await settings.completeOnboarding(
        InstrumentFilter.bass,
        years: 7,
        goalId: 'slap',
        dailyGoalSeconds: 1800,
      );

      final decoded = jsonDecode(await backup.export()) as Map<String, Object?>;

      expect(decoded['app'], 'practice_tracker');
      expect(decoded['format'], BackupService.formatVersion);
      final sessions = decoded['sessions'] as List<Object?>;
      expect(sessions, hasLength(2));
      expect(
        sessions.map((s) => (s as Map)['exerciseId']),
        containsAll(<String>['scales', 'groove']),
      );
      final exported = decoded['settings'] as Map<String, Object?>;
      expect(exported['instrumentFilter'], 'bass');
      expect(exported['dailyGoalSeconds'], 1800);
      expect(exported['experienceYears'], 7);
      expect(exported['goalId'], 'slap');
    });

    test('leaves the purchase out of the file', () async {
      // A backup is made to be copied around. If entitlement travelled with it,
      // one buyer could hand everyone else a paid app, and an expired trial
      // could be reset from an old file.
      await settings.setUnlocked(true);
      await settings.rememberTrialStart(DateTime(2026, 8, 1));
      await repository.addSession(session('scales', DateTime(2026, 8, 10, 9)));

      final raw = await backup.export();

      expect(raw, isNot(contains('unlocked')));
      expect(raw, isNot(contains('trial')));
      expect(raw, isNot(contains('entitlement')));
    });

    test('drops the row id, which means nothing on another device', () async {
      await repository.addSession(session('scales', DateTime(2026, 8, 10, 9)));

      final decoded = jsonDecode(await backup.export()) as Map<String, Object?>;
      final first = (decoded['sessions'] as List<Object?>).first as Map;

      expect(first.containsKey('id'), isFalse);
    });

    test('names the file after the day it was made', () {
      expect(backup.fileName(), 'practice-tracker-2026-08-16.json');
    });
  });

  group('import', () {
    test('round-trips a full export onto an empty device', () async {
      await repository.addSession(session('scales', DateTime(2026, 8, 10, 9)));
      await repository.addSession(
        session(
          'groove',
          DateTime(2026, 8, 11, 18),
          seconds: 900,
          note: 'swing',
        ),
      );
      await settings.completeOnboarding(
        InstrumentFilter.bass,
        years: 7,
        goalId: 'slap',
        dailyGoalSeconds: 1800,
      );
      final file = await backup.export();

      // A new phone: nothing saved, nothing answered.
      SharedPreferences.setMockInitialValues({});
      final fresh = FakePracticeRepository();
      final freshSettings = SettingsService();
      final result = await BackupService(
        fresh,
        freshSettings,
        now: () => now,
      ).import(file);

      expect(result.imported, 2);
      expect(result.duplicates, 0);
      expect(result.rejected, 0);
      expect(result.settingsRestored, isTrue);

      final restored = await fresh.getSessions();
      expect(restored, hasLength(2));
      final groove = restored.firstWhere((s) => s.exerciseId == 'groove');
      expect(groove.durationSeconds, 900);
      expect(groove.note, 'swing');
      expect(groove.startedAt, DateTime(2026, 8, 11, 18));
      expect(await freshSettings.instrumentFilter(), InstrumentFilter.bass);
      expect(await freshSettings.dailyGoalSeconds(), 1800);
      expect(await freshSettings.experienceYears(), 7);
      expect(await freshSettings.goalId(), 'slap');
    });

    test(
      'importing the same file twice adds nothing the second time',
      () async {
        await repository.addSession(
          session('scales', DateTime(2026, 8, 10, 9)),
        );
        final file = await backup.export();

        SharedPreferences.setMockInitialValues({});
        final fresh = FakePracticeRepository();
        final service = BackupService(fresh, SettingsService(), now: () => now);

        final first = await service.import(file);
        final second = await service.import(file);

        expect(first.imported, 1);
        expect(second.imported, 0);
        expect(second.duplicates, 1);
        expect(await fresh.getSessions(), hasLength(1));
        expect(await fresh.getTotalSeconds(), 600);
      },
    );

    test('keeps work done on the new phone before the restore', () async {
      await repository.addSession(session('scales', DateTime(2026, 8, 10, 9)));
      final file = await backup.export();

      SharedPreferences.setMockInitialValues({});
      final fresh = FakePracticeRepository();
      await fresh.addSession(session('groove', DateTime(2026, 8, 15, 20)));

      final result = await BackupService(
        fresh,
        SettingsService(),
        now: () => now,
      ).import(file);

      expect(result.imported, 1);
      final ids = (await fresh.getSessions()).map((s) => s.exerciseId);
      expect(ids, containsAll(<String>['scales', 'groove']));
    });

    test('a session that differs only by note is still a duplicate', () async {
      // The pair (exercise, start) is the identity. Two rows for the same minute
      // are the same practice, however the text around it drifted.
      await repository.addSession(
        session('scales', DateTime(2026, 8, 10, 9), note: 'edited later'),
      );
      final raw = jsonEncode({
        'app': 'practice_tracker',
        'format': 1,
        'sessions': [
          {
            'exerciseId': 'scales',
            'durationSeconds': 600,
            'startedAt': DateTime(2026, 8, 10, 9).millisecondsSinceEpoch,
            'note': 'original',
          },
        ],
      });

      final result = await backup.import(raw);

      expect(result.imported, 0);
      expect(result.duplicates, 1);
      expect((await repository.getSessions()).single.note, 'edited later');
    });
  });

  group('a file that cannot be trusted', () {
    Future<BackupImportResult> importSessions(List<Object?> sessions) =>
        backup.import(
          jsonEncode({
            'app': 'practice_tracker',
            'format': 1,
            'sessions': sessions,
          }),
        );

    test('rejects text that is not JSON', () {
      expect(
        () => backup.import('this is not a backup at all'),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('rejects JSON from some other app', () {
      expect(
        () => backup.import(jsonEncode({'app': 'other', 'sessions': []})),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('rejects our own file with the session list missing', () {
      expect(
        () => backup.import(jsonEncode({'app': 'practice_tracker'})),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('skips bad rows and still restores the good ones', () async {
      final good = {
        'exerciseId': 'scales',
        'durationSeconds': 600,
        'startedAt': DateTime(2026, 8, 10, 9).millisecondsSinceEpoch,
      };
      final result = await importSessions([
        good,
        'not even an object',
        {'exerciseId': '', 'durationSeconds': 60, 'startedAt': 1},
        {'exerciseId': 'x', 'durationSeconds': -5, 'startedAt': 1},
        {'exerciseId': 'x', 'durationSeconds': 'ten', 'startedAt': 1},
        {'exerciseId': 'x', 'durationSeconds': 60, 'startedAt': -1},
        {'durationSeconds': 60, 'startedAt': 1},
      ]);

      expect(result.imported, 1);
      expect(result.rejected, 6);
      expect((await repository.getSessions()).single.exerciseId, 'scales');
    });

    test('rejects a duration no human day could hold', () async {
      // 9999 minutes in one row would poison the streak and the report exactly
      // the way manual entry is already stopped from doing.
      final result = await importSessions([
        {
          'exerciseId': 'scales',
          'durationSeconds': PracticeSession.maxDurationSeconds + 1,
          'startedAt': DateTime(2026, 8, 10, 9).millisecondsSinceEpoch,
        },
      ]);

      expect(result.imported, 0);
      expect(result.rejected, 1);
    });

    test('rejects a session dated well into the future', () async {
      final result = await importSessions([
        {
          'exerciseId': 'scales',
          'durationSeconds': 600,
          'startedAt': DateTime(2027, 1, 1).millisecondsSinceEpoch,
        },
      ]);

      expect(result.imported, 0);
      expect(result.rejected, 1);
    });

    test('accepts a session a few hours ahead — that is a time zone', () async {
      final result = await importSessions([
        {
          'exerciseId': 'scales',
          'durationSeconds': 600,
          'startedAt': now.add(const Duration(hours: 6)).millisecondsSinceEpoch,
        },
      ]);

      expect(result.imported, 1);
    });

    test('ignores a settings block full of nonsense', () async {
      await settings.completeOnboarding(
        InstrumentFilter.bass,
        years: 7,
        goalId: 'slap',
        dailyGoalSeconds: 1800,
      );

      await backup.import(
        jsonEncode({
          'app': 'practice_tracker',
          'format': 1,
          'sessions': <Object?>[],
          'settings': {
            'instrumentFilter': 42,
            'dailyGoalSeconds': 0,
            'experienceYears': -3,
            'goalId': '',
          },
        }),
      );

      // Everything stays as the device had it: a broken daily goal is invisible
      // and would quietly break streaks forever.
      expect(await settings.dailyGoalSeconds(), 1800);
      expect(await settings.experienceYears(), 7);
      expect(await settings.goalId(), 'slap');
      expect(await settings.instrumentFilter(), InstrumentFilter.bass);
    });

    test('a file with no settings block leaves settings alone', () async {
      await settings.setDailyGoalSeconds(1800);

      final result = await importSessions([]);

      expect(result.settingsRestored, isFalse);
      expect(await settings.dailyGoalSeconds(), 1800);
    });
  });
}
