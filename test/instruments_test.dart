import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/models/exercise.dart';
import 'package:practice_tracker/models/instrument.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('instrument filters', () {
    test('picker order is guitar, bass, drums, piano, vocals, other', () {
      expect(InstrumentFilter.values.map((f) => f.label).toList(), [
        'Guitar',
        'Bass',
        'Drums',
        'Piano',
        'Vocals',
        'Other instrument',
      ]);
    });

    test('every filter round-trips through its stored name', () {
      for (final filter in InstrumentFilter.values) {
        expect(InstrumentFilter.fromName(filter.name), filter);
      }
      expect(InstrumentFilter.fromName('piano'), InstrumentFilter.piano);
      expect(InstrumentFilter.fromName('vocals'), InstrumentFilter.vocals);
      expect(InstrumentFilter.fromName('other'), InstrumentFilter.other);
    });

    test('old and unknown stored values still fall back to bass', () {
      expect(InstrumentFilter.fromName('all'), InstrumentFilter.bass);
      expect(InstrumentFilter.fromName(''), InstrumentFilter.bass);
      expect(InstrumentFilter.fromName('banjo'), InstrumentFilter.bass);
    });

    test('a filter includes its own instrument and nothing else', () {
      for (final filter in InstrumentFilter.values) {
        for (final instrument in Instrument.values) {
          expect(
            filter.includes(instrument),
            filter.name == instrument.name,
            reason: '${filter.name} vs ${instrument.name}',
          );
        }
      }
    });

    test('new filters persist through settings', () async {
      for (final filter in [
        InstrumentFilter.piano,
        InstrumentFilter.vocals,
        InstrumentFilter.other,
      ]) {
        SharedPreferences.setMockInitialValues({
          'instrument_filter': filter.name,
        });
        expect(await SettingsService().instrumentFilter(), filter);
      }
    });
  });

  group('preset exercises', () {
    List<String> names(InstrumentFilter f) =>
        exercisesFor(f).map((e) => e.name).toList();

    test('piano has its presets', () {
      expect(names(InstrumentFilter.piano), [
        'Scales',
        'Arpeggios',
        'Finger Technique',
        'Pieces',
        'Sight-reading',
      ]);
    });

    test('vocals has its presets', () {
      expect(names(InstrumentFilter.vocals), [
        'Vocal warm-up',
        'Breathing',
        'Scales',
        'Songs',
      ]);
    });

    test('other instrument has its presets', () {
      expect(names(InstrumentFilter.other), [
        'Warm-up',
        'Scales',
        'Technique',
        'Pieces',
        'Sight-reading',
      ]);
    });

    test('every instrument has presets and ids stay unique', () {
      for (final filter in InstrumentFilter.values) {
        expect(exercisesFor(filter), isNotEmpty, reason: filter.name);
      }
      final ids = kExercises.map((e) => e.id).toList();
      expect(ids.toSet().length, ids.length);
    });

    test('preset copy has no em dashes', () {
      for (final e in kExercises) {
        expect(
          e.name.contains('—') || e.blurb.contains('—'),
          isFalse,
          reason: e.id,
        );
      }
    });

    test('custom exercises for new instruments survive storage', () {
      final exercise = Exercise(
        id: newCustomExerciseId(DateTime(2026, 11, 13)),
        name: 'Long tones',
        instrument: Instrument.other,
        blurb: '',
      );
      final back = readCustomExercise(writeCustomExercise(exercise));
      expect(back?.instrument, Instrument.other);
    });
  });
}
