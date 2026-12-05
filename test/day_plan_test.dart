import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/models/day_plan.dart';

/// The ceiling is the feature. A plan that can be overfilled is the thing a
/// guitarist described breaking his practice — six tasks written down, two
/// half-done, and none of them the guitar.
void main() {
  final today = DateTime(2026, 8, 16);

  group('the ceiling', () {
    test('a fresh plan has the whole budget free', () {
      final plan = DayPlan.empty(today);
      expect(plan.plannedMinutes, 0);
      expect(plan.remaining(20), 20);
      expect(plan.isEmpty, isTrue);
    });

    test('planning spends the budget', () {
      final plan = DayPlan.empty(
        today,
      ).add(exerciseId: 'scales', minutes: 8, budgetMinutes: 20)!;

      expect(plan.plannedMinutes, 8);
      expect(plan.remaining(20), 12);
    });

    test('what does not fit is refused, not trimmed', () {
      // Quietly handing back eight minutes when fifteen were asked for is the
      // app lying about someone's own day.
      final plan = DayPlan.empty(
        today,
      ).add(exerciseId: 'scales', minutes: 12, budgetMinutes: 20)!;

      expect(
        plan.add(exerciseId: 'groove', minutes: 15, budgetMinutes: 20),
        isNull,
      );
      expect(plan.plannedMinutes, 12);
    });

    test('filling the budget exactly is allowed', () {
      final plan = DayPlan.empty(
        today,
      ).add(exerciseId: 'scales', minutes: 20, budgetMinutes: 20);

      expect(plan, isNotNull);
      expect(plan!.remaining(20), 0);
    });

    test('one more minute past a full plan is refused', () {
      final full = DayPlan.empty(
        today,
      ).add(exerciseId: 'scales', minutes: 20, budgetMinutes: 20)!;

      expect(
        full.add(exerciseId: 'groove', minutes: 1, budgetMinutes: 20),
        isNull,
      );
    });

    test('remaining never goes negative, even if the budget shrinks', () {
      // Lowering the daily goal after planning must not produce a nonsense
      // number on screen.
      final plan = DayPlan.empty(
        today,
      ).add(exerciseId: 'scales', minutes: 20, budgetMinutes: 20)!;

      expect(plan.remaining(10), 0);
    });

    test('zero and negative minutes are not a plan', () {
      final plan = DayPlan.empty(today);
      expect(
        plan.add(exerciseId: 'scales', minutes: 0, budgetMinutes: 20),
        isNull,
      );
      expect(
        plan.add(exerciseId: 'scales', minutes: -5, budgetMinutes: 20),
        isNull,
      );
    });
  });

  group('the same exercise twice', () {
    test('lengthens the line instead of repeating it', () {
      final plan = DayPlan.empty(today)
          .add(exerciseId: 'scales', minutes: 5, budgetMinutes: 20)!
          .add(exerciseId: 'scales', minutes: 5, budgetMinutes: 20)!;

      expect(plan.items, hasLength(1));
      expect(plan.items.single.minutes, 10);
    });

    test('and still respects the ceiling', () {
      final plan = DayPlan.empty(
        today,
      ).add(exerciseId: 'scales', minutes: 15, budgetMinutes: 20)!;

      expect(
        plan.add(exerciseId: 'scales', minutes: 10, budgetMinutes: 20),
        isNull,
      );
    });
  });

  group('removing', () {
    test('frees the budget again', () {
      final plan = DayPlan.empty(
        today,
      ).add(exerciseId: 'scales', minutes: 12, budgetMinutes: 20)!.removeAt(0);

      expect(plan.isEmpty, isTrue);
      expect(plan.remaining(20), 20);
    });

    test('an index that is not there changes nothing', () {
      final plan = DayPlan.empty(
        today,
      ).add(exerciseId: 'scales', minutes: 12, budgetMinutes: 20)!;

      expect(plan.removeAt(5).items, hasLength(1));
      expect(plan.removeAt(-1).items, hasLength(1));
    });
  });

  group('a plan belongs to its day', () {
    test('yesterday is stale', () {
      // Today starts empty rather than inheriting yesterday's intentions.
      final plan = DayPlan.empty(DateTime(2026, 8, 15));
      expect(plan.isStale(DateTime(2026, 8, 16, 9)), isTrue);
    });

    test('any hour of the same day is not', () {
      final plan = DayPlan.empty(today);
      expect(plan.isStale(DateTime(2026, 8, 16, 0, 1)), isFalse);
      expect(plan.isStale(DateTime(2026, 8, 16, 23, 59)), isFalse);
    });

    test('the date is kept at midnight whatever it was built from', () {
      final plan = DayPlan.empty(DateTime(2026, 8, 16, 17, 42));
      expect(plan.date, DateTime(2026, 8, 16));
    });
  });

  group('storage', () {
    test('round-trips', () {
      final plan = DayPlan.empty(today)
          .add(exerciseId: 'scales', minutes: 8, budgetMinutes: 20)!
          .add(exerciseId: 'groove', minutes: 7, budgetMinutes: 20)!;

      final back = DayPlan.fromMap(plan.toMap())!;

      expect(back.date, plan.date);
      expect(back.plannedMinutes, 15);
      expect(back.items.map((i) => i.exerciseId), ['scales', 'groove']);
    });

    test('junk is dropped line by line, the plan survives', () {
      final back = DayPlan.fromMap({
        'date': today.millisecondsSinceEpoch,
        'items': [
          {'exerciseId': 'scales', 'minutes': 8},
          {'exerciseId': '', 'minutes': 5},
          {'exerciseId': 'groove', 'minutes': 0},
          {'exerciseId': 'groove', 'minutes': 'ten'},
          'not an object',
        ],
      })!;

      expect(back.items, hasLength(1));
      expect(back.items.single.exerciseId, 'scales');
    });

    test('a plan with no date at all is not a plan', () {
      expect(DayPlan.fromMap({'items': <Object?>[]}), isNull);
      expect(DayPlan.fromMap('nonsense'), isNull);
    });
  });
}
