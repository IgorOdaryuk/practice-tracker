import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/backup_service.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/models/exercise.dart';
import 'package:practice_tracker/models/instrument.dart';
import 'package:practice_tracker/viewmodels/exercises_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:practice_tracker/models/practice_session.dart';

import 'fakes.dart';

PracticeSession session(String exerciseId, DateTime at, {int seconds = 600}) =>
    PracticeSession(
      exerciseId: exerciseId,
      durationSeconds: seconds,
      startedAt: at,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SettingsService settings;
  var clock = DateTime(2026, 8, 16, 12);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    settings = SettingsService();
    // The module-level catalogue is global by design; reset it so one test's
    // exercises cannot leak into the next.
    setCustomExercises(const []);
    clock = DateTime(2026, 8, 16, 12);
  });

  ExercisesViewModel build() => ExercisesViewModel(
    settings,
    now: () => clock = clock.add(const Duration(seconds: 1)),
  );

  group('adding', () {
    test('a new exercise joins the catalogue the timer reads', () async {
      final vm = build();
      expect(await vm.add('Paradiddles', Instrument.bass), isTrue);

      // Not just the view model: the picker and the history both go through
      // these module-level functions.
      expect(
        exercisesFor(InstrumentFilter.bass).map((e) => e.name),
        contains('Paradiddles'),
      );
      final id = vm.exercises.single.id;
      expect(exerciseById(id)?.name, 'Paradiddles');
      expect(isCustomExercise(id), isTrue);
    });

    test('the built-in exercises are still there', () async {
      final vm = build();
      await vm.add('Paradiddles', Instrument.bass);

      expect(allExercises.length, kExercises.length + 1);
      expect(exerciseById('bass_groove'), isNotNull);
    });

    test('an empty or oversized name is refused', () async {
      final vm = build();
      expect(await vm.add('   ', Instrument.bass), isFalse);
      expect(
        await vm.add(
          'x' * (ExercisesViewModel.maxNameLength + 1),
          Instrument.bass,
        ),
        isFalse,
      );
      expect(vm.exercises, isEmpty);
    });

    test('the same name twice is refused, whatever the capitals', () async {
      // Two entries differing only in case are one exercise entered twice, and
      // the picker would show it as a mistake.
      final vm = build();
      await vm.add('Rudiments', Instrument.bass);
      expect(await vm.add('rudiments', Instrument.bass), isFalse);
      expect(vm.exercises, hasLength(1));
    });

    test('names are trimmed on the way in', () async {
      final vm = build();
      await vm.add('  Ghost notes  ', Instrument.bass);
      expect(vm.exercises.single.name, 'Ghost notes');
    });

    test('the list is capped', () async {
      final vm = build();
      for (var i = 0; i < ExercisesViewModel.maxCustom; i++) {
        expect(await vm.add('Exercise $i', Instrument.bass), isTrue);
      }
      expect(await vm.add('One too many', Instrument.bass), isFalse);
    });

    test('two exercises never share an id', () async {
      final vm = build();
      await vm.add('One', Instrument.bass);
      await vm.add('Two', Instrument.bass);
      expect(vm.exercises[0].id, isNot(vm.exercises[1].id));
    });
  });

  group('removing', () {
    test('takes it out of the catalogue', () async {
      final vm = build();
      await vm.add('Paradiddles', Instrument.bass);
      await vm.remove(vm.exercises.single.id);

      expect(vm.exercises, isEmpty);
      expect(allExercises.length, kExercises.length);
    });

    test('leaves the sessions logged against it alone', () async {
      // That time was actually spent. Deleting it to tidy a list would rewrite
      // someone's history and their streak behind their back.
      final repository = FakePracticeRepository();
      final vm = build();
      await vm.add('Paradiddles', Instrument.bass);
      final id = vm.exercises.single.id;
      await repository.addSession(
        session(id, DateTime(2026, 8, 15, 19), seconds: 900),
      );

      await vm.remove(id);

      final sessions = await repository.getSessions();
      expect(sessions, hasLength(1));
      expect(sessions.single.exerciseId, id);
      // The name is gone, so the raw id is what the history will show.
      expect(exerciseById(id), isNull);
    });
  });

  group('persistence', () {
    test('survives a restart', () async {
      final vm = build();
      await vm.add('Paradiddles', Instrument.bass);

      setCustomExercises(const []);
      final reopened = ExercisesViewModel(SettingsService());
      await reopened.ready;

      expect(reopened.exercises.single.name, 'Paradiddles');
      expect(
        exercisesFor(InstrumentFilter.bass).map((e) => e.name),
        contains('Paradiddles'),
      );
    });

    test('corrupt storage falls back to the built-ins, not a crash', () async {
      SharedPreferences.setMockInitialValues({
        'custom_exercises': 'not json at all',
      });
      final vm = ExercisesViewModel(SettingsService());
      await vm.ready;

      expect(vm.exercises, isEmpty);
      expect(exerciseById('bass_groove'), isNotNull);
    });

    test('entries missing a field are dropped, the rest survive', () async {
      SharedPreferences.setMockInitialValues({
        'custom_exercises': jsonEncode([
          {'id': 'custom_1', 'name': 'Good', 'instrument': 'bass'},
          {'id': 'custom_2', 'name': '', 'instrument': 'bass'},
          {'id': 'not_custom', 'name': 'Wrong prefix', 'instrument': 'bass'},
          {'id': 'custom_3', 'instrument': 'bass'},
          {'id': 'custom_4', 'name': 'No such thing', 'instrument': 'kazoo'},
        ]),
      });
      final vm = ExercisesViewModel(SettingsService());
      await vm.ready;

      expect(vm.exercises.map((e) => e.name), ['Good']);
    });
  });

  group('backup', () {
    test(
      'carries the exercises, so restored sessions still have names',
      () async {
        final repository = FakePracticeRepository();
        final vm = build();
        await vm.add('Paradiddles', Instrument.bass);
        final id = vm.exercises.single.id;
        await repository.addSession(session(id, DateTime(2026, 8, 15, 19)));
        final file = await BackupService(repository, settings).export();

        // A new phone that has never heard of this exercise.
        SharedPreferences.setMockInitialValues({});
        setCustomExercises(const []);
        final fresh = FakePracticeRepository();
        final freshSettings = SettingsService();
        await BackupService(fresh, freshSettings).import(file);

        expect(
          (await freshSettings.customExercises()).single.name,
          'Paradiddles',
        );
        expect(exerciseById(id)?.name, 'Paradiddles');
      },
    );

    test('importing twice does not duplicate them', () async {
      final repository = FakePracticeRepository();
      final vm = build();
      await vm.add('Paradiddles', Instrument.bass);
      final file = await BackupService(repository, settings).export();

      final service = BackupService(repository, settings);
      await service.import(file);
      await service.import(file);

      expect(await settings.customExercises(), hasLength(1));
    });

    test(
      'a local exercise is not renamed by one arriving from a backup',
      () async {
        // Merge, never replace — the same rule as sessions. The local name is
        // what the local sessions were logged under.
        final repository = FakePracticeRepository();
        final vm = build();
        await vm.add('Paradiddles', Instrument.bass);
        final id = vm.exercises.single.id;

        final raw = jsonEncode({
          'app': 'practice_tracker',
          'format': 1,
          'sessions': <Object?>[],
          'customExercises': [
            {'id': id, 'name': 'Renamed elsewhere', 'instrument': 'guitar'},
          ],
        });
        await BackupService(repository, settings).import(raw);

        final stored = await settings.customExercises();
        expect(stored, hasLength(1));
        expect(stored.single.name, 'Paradiddles');
      },
    );
  });
}
