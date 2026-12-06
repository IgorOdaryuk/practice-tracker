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

/// A tester's phone: with the plan card, an exercise that is not on the plan
/// (so its own card shows) and the metronome bar, Start slid below the tab
/// bar and the timer looked dead. Start and Stop must stay on screen.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'onboarding_complete': true,
      'instrument_filter': 'drums',
    });
  });

  testWidgets('Start and Stop stay on screen on a phone with a full page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1179, 2556); // iPhone 15 Pro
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

    final context = tester.element(find.byType(HomeScreen));
    context.read<TimerViewModel>().selectExercise(
      exerciseById('drums_paradiddle')!,
    );
    await tester.pumpAndSettle();

    // The tab bar's top edge: anything below it is covered, not just low.
    final tabBarTop = tester.getRect(find.text('Rewards')).top - 30;
    final start = find.textContaining('Start ·');
    expect(start, findsOneWidget);
    expect(tester.getRect(start).bottom, lessThan(tabBarTop));

    await tester.tap(start);
    await tester.pump();
    expect(context.read<TimerViewModel>().isRunning, isTrue);

    await tester.pump(const Duration(seconds: 3));
    final stop = find.text('Stop');
    expect(tester.getRect(stop).bottom, lessThan(tabBarTop));
    context.read<TimerViewModel>().stop();
    await tester.pumpAndSettle();
  });
}
