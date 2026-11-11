import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  setUp(() {
    // Onboarded straight onto a Fundamentals-led path (F4 has the long,
    // wrap-prone "Mute unused strings…" line that used to overflow).
    SharedPreferences.setMockInitialValues({
      'onboarding_complete': true,
      'instrument_filter': 'bass',
      'roadmap_goal_id': 'groove',
      'experience_years': 1,
    });
  });

  Widget app() => PracticeTrackerApp(
    repository: FakePracticeRepository(),
    settings: SettingsService(),
    animateBackground: false,
  );

  testWidgets('roadmap tiles render on a narrow screen without overflow', (
    tester,
  ) async {
    // A narrow phone width forces the long stage item to wrap onto two lines —
    // the case that previously overflowed the timeline tile by ~20px.
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(app());
    await tester.pumpAndSettle(); // throws if any RenderFlex overflows
    await tester.tap(find.text('Path'));
    await tester.pumpAndSettle();

    // The roadmap is on screen.
    expect(find.text('Your path'), findsOneWidget);
    expect(find.text('Fretting-hand basics'), findsOneWidget);
    // The long, wrap-prone item is present (scrolled to: the header is tall).
    await tester.scrollUntilVisible(
      find.textContaining('Mute unused strings'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.textContaining('Mute unused strings'), findsOneWidget);
  });

  testWidgets('tapping a stage ticks it and moves "now" to the next one', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Path'));
    await tester.pumpAndSettle();

    // "now" starts on the first stage, nothing ticked.
    expect(find.text('now'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNothing);
    expect(find.textContaining('0 of'), findsOneWidget);

    await tester.tap(find.text('Fretting-hand basics'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.textContaining('1 of'), findsOneWidget);
    // "now" is still shown exactly once — on the next stage, not the ticked one.
    expect(find.text('now'), findsOneWidget);
    final nowRow = find.ancestor(
      of: find.text('now'),
      matching: find.byType(Row),
    );
    expect(
      find.descendant(
        of: nowRow.first,
        matching: find.text('Fretting-hand basics'),
      ),
      findsNothing,
    );

    // A second tap unticks it.
    await tester.tap(find.text('Fretting-hand basics'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsNothing);
    expect(find.textContaining('0 of'), findsOneWidget);

    // And it survives a restart.
    await tester.tap(find.text('Fretting-hand basics'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Path'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsOneWidget);
  });
}
