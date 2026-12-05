import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/ui/onboarding/onboarding_steps.dart';

/// The years answer decides which stages the roadmap keeps, so getting a value
/// out of this step is not optional. It is a wheel, which only responds to a
/// drag — but a column of numbers invites a tap, and tapping used to do nothing
/// at all, leaving the step looking broken.
void main() {
  Future<int?> pickWith(
    WidgetTester tester,
    Future<void> Function(WidgetTester tester) interact,
  ) async {
    int? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: YearsStep(onDone: (y) => picked = y)),
      ),
    );
    await tester.pumpAndSettle();

    await interact(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    return picked;
  }

  testWidgets('dragging the wheel changes the answer', (tester) async {
    final picked = await pickWith(tester, (tester) async {
      await tester.drag(
        find.byType(ListWheelScrollView),
        const Offset(0, -260),
      );
    });

    expect(picked, isNotNull);
    expect(picked, greaterThan(1));
  });

  testWidgets('tapping a year selects it', (tester) async {
    // Only the few years around the current one are built, so tap one that is
    // genuinely on screen — the same constraint a thumb has.
    final picked = await pickWith(tester, (tester) async {
      await tester.tap(find.text('3 years'));
    });

    expect(picked, 3);
  });

  testWidgets('the default answer is one year', (tester) async {
    final picked = await pickWith(tester, (tester) async {});

    expect(picked, 1);
  });
}
