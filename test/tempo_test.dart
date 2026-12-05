import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/backup_service.dart';
import 'package:practice_tracker/data/click_track.dart';
import 'package:practice_tracker/data/database_service.dart';
import 'package:practice_tracker/data/practice_repository.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/models/exercise.dart';
import 'package:practice_tracker/models/practice_session.dart';
import 'package:practice_tracker/viewmodels/timer_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fakes.dart';

/// Tempo is the measure an instrumentalist actually feels: minutes say you
/// turned up, tempo says the thing you could not play is closer to playable.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('stored on a real database', () {
    late DatabaseService db;
    late SqflitePracticeRepository repository;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() {
      db = DatabaseService(path: inMemoryDatabasePath);
      repository = SqflitePracticeRepository(db);
    });

    tearDown(() => db.close());

    test('a session round-trips its tempo', () async {
      await repository.addSession(
        PracticeSession(
          exerciseId: 'bass_groove',
          durationSeconds: 600,
          startedAt: DateTime(2026, 8, 16, 19),
          tempoBpm: 96,
        ),
      );

      expect((await repository.getSessions()).single.tempoBpm, 96);
    });

    test('most sessions have none, and that is fine', () async {
      await repository.addSession(
        PracticeSession(
          exerciseId: 'bass_groove',
          durationSeconds: 600,
          startedAt: DateTime(2026, 8, 16, 19),
        ),
      );

      expect((await repository.getSessions()).single.tempoBpm, isNull);
      expect(await repository.bestTempoFor('bass_groove'), isNull);
    });

    test('the best is the fastest ever logged, not the latest', () async {
      // Practice is not monotonic: a bad day at a lower tempo must not erase
      // what was reached last week.
      for (final (day, tempo) in [(14, 88), (15, 104), (16, 92)]) {
        await repository.addSession(
          PracticeSession(
            exerciseId: 'bass_groove',
            durationSeconds: 600,
            startedAt: DateTime(2026, 8, day, 19),
            tempoBpm: tempo,
          ),
        );
      }

      expect(await repository.bestTempoFor('bass_groove'), 104);
    });

    test('each exercise keeps its own best', () async {
      await repository.addSession(
        PracticeSession(
          exerciseId: 'bass_groove',
          durationSeconds: 600,
          startedAt: DateTime(2026, 8, 16, 19),
          tempoBpm: 120,
        ),
      );
      await repository.addSession(
        PracticeSession(
          exerciseId: 'bass_scales',
          durationSeconds: 600,
          startedAt: DateTime(2026, 8, 16, 20),
          tempoBpm: 70,
        ),
      );

      expect(await repository.bestTempoFor('bass_groove'), 120);
      expect(await repository.bestTempoFor('bass_scales'), 70);
    });

    test('an untimed session does not count as a best of zero', () async {
      await repository.addSession(
        PracticeSession(
          exerciseId: 'bass_groove',
          durationSeconds: 600,
          startedAt: DateTime(2026, 8, 15, 19),
          tempoBpm: 88,
        ),
      );
      await repository.addSession(
        PracticeSession(
          exerciseId: 'bass_groove',
          durationSeconds: 600,
          startedAt: DateTime(2026, 8, 16, 19),
        ),
      );

      expect(await repository.bestTempoFor('bass_groove'), 88);
    });
  });

  group('recording one', () {
    late FakePracticeRepository repository;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      repository = FakePracticeRepository();
    });

    TimerViewModel running() {
      var now = DateTime(2026, 8, 16, 19);
      final timer = TimerViewModel(repository, now: () => now)
        ..selectExercise(kExercises.first)
        ..start();
      now = now.add(const Duration(minutes: 12));
      timer.stop();
      return timer;
    }

    test('the tempo entered in review is saved with the session', () async {
      final timer = running()..setTempo(112);
      await timer.save('');

      expect((await repository.getSessions()).single.tempoBpm, 112);
    });

    test('nonsense is dropped rather than becoming a personal best', () async {
      // A stray keystroke should not invent a record that never happened.
      final timer = running()..setTempo(ClickTrack.maxBpm + 1);
      await timer.save('');

      expect((await repository.getSessions()).single.tempoBpm, isNull);
    });

    test('a tempo does not leak into the next session', () async {
      final first = running()..setTempo(112);
      await first.save('');
      first.reset();

      expect(first.tempoBpm, isNull);
    });
  });

  group('backup', () {
    test('carries the tempo', () async {
      SharedPreferences.setMockInitialValues({});
      final repository = FakePracticeRepository();
      await repository.addSession(
        PracticeSession(
          exerciseId: 'bass_groove',
          durationSeconds: 600,
          startedAt: DateTime(2026, 8, 16, 19),
          tempoBpm: 132,
        ),
      );
      final file = await BackupService(repository, SettingsService()).export();

      final fresh = FakePracticeRepository();
      await BackupService(fresh, SettingsService()).import(file);

      expect((await fresh.getSessions()).single.tempoBpm, 132);
    });

    test('an impossible tempo is dropped, the session still lands', () async {
      // The practice happened either way; only the number is untrustworthy.
      SharedPreferences.setMockInitialValues({});
      final repository = FakePracticeRepository();
      final raw = jsonEncode({
        'app': 'practice_tracker',
        'format': 1,
        'sessions': [
          {
            'exerciseId': 'bass_groove',
            'durationSeconds': 600,
            'startedAt': DateTime(2026, 8, 16, 19).millisecondsSinceEpoch,
            'tempoBpm': 99999,
          },
        ],
      });

      final result = await BackupService(
        repository,
        SettingsService(),
      ).import(raw);

      expect(result.imported, 1);
      expect((await repository.getSessions()).single.tempoBpm, isNull);
    });
  });
}
