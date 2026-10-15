import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/models/bass_roadmap.dart';
import 'package:practice_tracker/viewmodels/path_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final stages = buildRoadmap(goalById('groove')!, ExperienceLevel.beginner);

  test('nothing done: the first stage is now', () async {
    final vm = PathViewModel(SettingsService());
    await vm.ready;
    expect(vm.current(stages)?.id, stages.first.id);
    expect(vm.isDone(stages.first.id), isFalse);
  });

  test('ticking a stage moves now to the next one, and persists', () async {
    final vm = PathViewModel(SettingsService());
    await vm.ready;
    await vm.toggle(stages[0].id);
    expect(vm.isDone(stages[0].id), isTrue);
    expect(vm.current(stages)?.id, stages[1].id);

    final again = PathViewModel(SettingsService());
    await again.ready;
    expect(again.isDone(stages[0].id), isTrue);
    expect(again.current(stages)?.id, stages[1].id);
  });

  test('ticking again undoes it', () async {
    final vm = PathViewModel(SettingsService());
    await vm.ready;
    await vm.toggle(stages[0].id);
    await vm.toggle(stages[0].id);
    expect(vm.isDone(stages[0].id), isFalse);
    expect(vm.current(stages)?.id, stages[0].id);
  });

  test('now skips over stages done out of order', () async {
    final vm = PathViewModel(SettingsService());
    await vm.ready;
    await vm.toggle(stages[0].id);
    await vm.toggle(stages[2].id);
    expect(vm.current(stages)?.id, stages[1].id);
    await vm.toggle(stages[1].id);
    expect(vm.current(stages)?.id, stages[3].id);
  });

  test('everything done: there is no now', () async {
    final vm = PathViewModel(SettingsService());
    await vm.ready;
    for (final s in stages) {
      await vm.toggle(s.id);
    }
    expect(vm.current(stages), isNull);
  });

  test('corrupt storage reads as nothing done', () async {
    SharedPreferences.setMockInitialValues({
      'roadmap_done_stages': '{not json',
    });
    final vm = PathViewModel(SettingsService());
    await vm.ready;
    expect(vm.current(stages)?.id, stages.first.id);
  });
}
