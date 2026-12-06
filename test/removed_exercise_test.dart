import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/models/exercise.dart';
import 'package:practice_tracker/models/instrument.dart';
import 'package:practice_tracker/viewmodels/exercises_view_model.dart';
import 'package:practice_tracker/viewmodels/plan_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

/// Tester, 05.12: added three own exercises, put them on today's plan, removed
/// them in Settings, and the plan showed `custom_1796…` rows.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    setCustomExercises(const []);
    setRetiredExercises(const []);
  });

  test(
    'removing an exercise takes it off the plan and keeps its name',
    () async {
      final settings = SettingsService();
      await settings.setDailyGoalSeconds(90 * 60);
      final exercises = ExercisesViewModel(settings);
      await exercises.ready;
      expect(await exercises.add('a', Instrument.drums), isTrue);
      final id = exercises.exercises.single.id;

      final plan = PlanViewModel(FakePracticeRepository(), settings);
      await plan.ready;
      expect(await plan.add('bass_scales', 15), isTrue);
      expect(await plan.add(id, 10), isTrue);

      await plan.dropExercise(id);
      await exercises.remove(id);

      expect(plan.plan.items.map((i) => i.exerciseId), ['bass_scales']);
      expect(exerciseById(id), isNull);
      expect(exerciseName(id), 'a');

      // And after a restart the name is still there for old sessions.
      setRetiredExercises(const []);
      final again = ExercisesViewModel(settings);
      await again.ready;
      expect(exerciseName(id), 'a');
      final reloaded = PlanViewModel(FakePracticeRepository(), settings);
      await reloaded.ready;
      expect(reloaded.plan.items.map((i) => i.exerciseId), ['bass_scales']);
    },
  );

  test('an unknown own id never reaches the screen raw', () {
    expect(exerciseName('custom_1796494622980'), 'Removed exercise');
  });
}
