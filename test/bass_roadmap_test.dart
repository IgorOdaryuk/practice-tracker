import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/models/bass_roadmap.dart';

List<String> ids(List<RoadmapStage> stages) => stages.map((s) => s.id).toList();

void main() {
  group('experienceFromYears', () {
    test('buckets exact years into levels', () {
      expect(experienceFromYears(1), ExperienceLevel.beginner);
      expect(experienceFromYears(2), ExperienceLevel.intermediate);
      expect(experienceFromYears(4), ExperienceLevel.intermediate);
      expect(experienceFromYears(5), ExperienceLevel.advanced);
      expect(experienceFromYears(25), ExperienceLevel.advanced);
    });
  });

  group('buildRoadmap — goal maps to cluster + prerequisites', () {
    final groove = goalById('groove')!; // target T, prereq [F]

    test('beginner gets the full prerequisite chain then the target', () {
      final stages = buildRoadmap(groove, ExperienceLevel.beginner);
      expect(ids(stages), [
        'F1', 'F2', 'F3', 'F4', 'F5', // prerequisite: Fundamentals
        'T1', 'T2', 'T3', 'T4', 'T5', // target: Timing
      ]);
    });

    test('intermediate drops the two most basic stages', () {
      final stages = buildRoadmap(groove, ExperienceLevel.intermediate);
      expect(ids(stages).first, 'F3'); // F1, F2 assumed known
      expect(ids(stages), containsAll(['T1', 'T2', 'T3', 'T4', 'T5']));
    });

    test('advanced skips prerequisites and starts mid-target', () {
      final stages = buildRoadmap(groove, ExperienceLevel.advanced);
      // No Fundamentals at all; target cluster starts ~2 in.
      expect(ids(stages).any((id) => id.startsWith('F')), isFalse);
      expect(ids(stages), ['T3', 'T4', 'T5']);
    });
  });

  group('advanced-only stages gate by level', () {
    final improv = goalById('improv')!; // target I, prereq [F, Th]

    test('beginner never sees advanced-only stages', () {
      final stages = buildRoadmap(improv, ExperienceLevel.beginner);
      expect(ids(stages), isNot(contains('Th6'))); // key theory — advanced only
      expect(
        ids(stages),
        isNot(contains('I5')),
      ); // writing lines — advanced only
      // Still walks the whole prerequisite chain (Fundamentals → Theory → Improv).
      expect(ids(stages).first, 'F1');
      expect(ids(stages), containsAll(['I1', 'I2', 'I3', 'I4']));
    });

    test('advanced sees the advanced-only target stages', () {
      final stages = buildRoadmap(improv, ExperienceLevel.advanced);
      expect(ids(stages), contains('I5')); // advanced-only, now visible
      expect(
        ids(stages).any((id) => id.startsWith('F')),
        isFalse,
      ); // prereqs skipped
    });
  });

  group('catalogue integrity', () {
    test('every goal points at real clusters', () {
      for (final goal in kBassGoals) {
        expect(
          clusterById(goal.targetClusterId),
          isNotNull,
          reason: '${goal.id} target',
        );
        for (final pid in goal.prereqClusterIds) {
          expect(clusterById(pid), isNotNull, reason: '${goal.id} prereq $pid');
        }
      }
    });

    test('stage ids are unique across all clusters', () {
      final seen = <String>{};
      for (final cluster in kClusters) {
        for (final stage in cluster.stages) {
          expect(seen.add(stage.id), isTrue, reason: 'duplicate ${stage.id}');
        }
      }
    });
  });
}
