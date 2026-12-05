import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:practice_tracker/ui/onboarding/onboarding_steps.dart';

/// Checks the years wheel on a real device, where the gesture arena, the
/// scroll physics and the fling all behave differently from a widget test.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<int?> run(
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

  testWidgets('a slow drag moves the wheel', (tester) async {
    final picked = await run(tester, (tester) async {
      await tester.drag(
        find.byType(ListWheelScrollView),
        const Offset(0, -260),
      );
    });
    expect(picked, greaterThan(1));
  });

  testWidgets('a fling carries across many years', (tester) async {
    final picked = await run(tester, (tester) async {
      await tester.fling(
        find.byType(ListWheelScrollView),
        const Offset(0, -400),
        3000,
      );
    });
    // A single flick has to cover real distance, or reaching "20 years" would
    // mean twenty separate gestures.
    expect(picked, greaterThan(8));
  });
}
