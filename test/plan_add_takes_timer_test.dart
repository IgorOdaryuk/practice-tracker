import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/metronome_engine.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/main.dart';
import 'package:practice_tracker/models/exercise.dart';
import 'package:practice_tracker/ui/home_screen.dart';
import 'package:practice_tracker/viewmodels/timer_view_model.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

/// A tester picked Paradiddles, then planned other exercises, and the
/// Paradiddles card stayed under the plan until she happened to plan it too.
/// What is planned now goes on the timer, and the extra card goes away.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'onboarding_complete': true,
      'instrument_filter': 'drums',
    });
  });

  testWidgets('planning an exercise puts it on the timer', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      PracticeTrackerApp(
        repository: FakePracticeRepository(),
        settings: SettingsService(),
        metronome: SilentMetronomeEngine(),
        animateBackground: false,
      ),
    );
    await tester.pumpAndSettle();

    final timer = tester
        .element(find.byType(HomeScreen))
        .read<TimerViewModel>();
    timer.selectExercise(exerciseById('drums_paradiddle')!);
    await tester.pumpAndSettle();
    expect(find.text('ON THE TIMER'), findsOneWidget);

    await tester.tap(find.textContaining('Add ('));
    await tester.pumpAndSettle();
    await tester.tap(find.text(exerciseById('drums_singles')!.name).last);
    await tester.tap(find.text('10'));
    await tester.pump();
    await tester.tap(find.text('Add to plan'));
    await tester.pumpAndSettle();

    expect(timer.exercise?.id, 'drums_singles');
    expect(timer.target, const Duration(minutes: 10));
    expect(find.text('ON THE TIMER'), findsNothing);
  });
}
