import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/metronome_engine.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/main.dart';
import 'package:practice_tracker/ui/home_screen.dart';
import 'package:practice_tracker/viewmodels/metronome_view_model.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'onboarding_complete': true,
      'instrument_filter': 'bass',
    });
  });

  Widget app() => PracticeTrackerApp(
    repository: FakePracticeRepository(),
    settings: SettingsService(),
    metronome: SilentMetronomeEngine(),
    animateBackground: false,
  );

  MetronomeViewModel metronomeOf(WidgetTester tester) =>
      tester.element(find.byType(HomeScreen)).read<MetronomeViewModel>();

  for (final tab in ['Path', 'Report', 'Rewards']) {
    testWidgets('leaving Practice for $tab stops the click', (tester) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();

      final metronome = metronomeOf(tester);
      await metronome.start();
      await tester.pump();
      expect(metronome.playing, isTrue);

      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();

      expect(metronome.playing, isFalse);
    });
  }

  testWidgets('tapping Practice again keeps the click going', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    final metronome = metronomeOf(tester);
    await metronome.start();
    await tester.pump();

    await tester.tap(find.text('Practice'));
    await tester.pumpAndSettle();

    expect(metronome.playing, isTrue);
  });
}
