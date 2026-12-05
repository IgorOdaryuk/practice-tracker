import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/models/day_plan.dart';

void main() {
  final day = DateTime(2026, 12, 5);
  final plan = DayPlan(
    date: day,
    items: const [
      PlanItem(exerciseId: 'a', minutes: 15),
      PlanItem(exerciseId: 'b', minutes: 15),
      PlanItem(exerciseId: 'c', minutes: 15),
    ],
  );

  test('changes exercise and length of one line in place', () {
    final next = plan.replaceAt(
      1,
      exerciseId: 'd',
      minutes: 10,
      budgetMinutes: 45,
    )!;
    expect(next.items[1].exerciseId, 'd');
    expect(next.items[1].minutes, 10);
    expect(next.plannedMinutes, 40);
  });

  test('a line can keep its exercise and only change length', () {
    final next = plan.replaceAt(
      0,
      exerciseId: 'a',
      minutes: 5,
      budgetMinutes: 45,
    )!;
    expect(next.items[0].minutes, 5);
  });

  test('refuses an exercise already on another line', () {
    expect(
      plan.replaceAt(0, exerciseId: 'b', minutes: 15, budgetMinutes: 45),
      isNull,
    );
  });

  test('refuses a length past the budget', () {
    expect(
      plan.replaceAt(0, exerciseId: 'a', minutes: 20, budgetMinutes: 45),
      isNull,
    );
  });
}
