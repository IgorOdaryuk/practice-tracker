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
    testWidgets('$tab keeps the click and offers an on/off switch', (
      tester,
    ) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();

      final metronome = metronomeOf(tester);
      await metronome.start();
      await tester.pump();

      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();

      // Still clicking: hands are on the instrument, not on the screen.
      expect(metronome.playing, isTrue);
      expect(find.textContaining('Metronome on'), findsOneWidget);

      await tester.tap(find.byTooltip('Stop the click'));
      await tester.pumpAndSettle();
      expect(metronome.playing, isFalse);
      // The switch stays, now as off, so the click can go back on.
      expect(find.textContaining('Metronome off'), findsOneWidget);

      await tester.tap(find.byTooltip('Start the click'));
      await tester.pumpAndSettle();
      expect(metronome.playing, isTrue);
    });
  }

  testWidgets('no switch on other tabs when the click is off', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Metronome'), findsNothing);
  });

  testWidgets('back on Practice the switch gives way to the full bar', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    final metronome = metronomeOf(tester);
    await metronome.start();
    await tester.pump();

    await tester.tap(find.text('Path'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Practice'));
    await tester.pumpAndSettle();

    expect(metronome.playing, isTrue);
    expect(find.textContaining('Metronome on'), findsNothing);
  });
}
