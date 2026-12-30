import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:practice_tracker/data/database_service.dart';
import 'package:practice_tracker/data/metronome_engine.dart';
import 'package:practice_tracker/data/practice_repository.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/main.dart';
import 'package:practice_tracker/models/instrument.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tester, 30.12: the ground got lighter going from Backup back to Report and
/// from Settings back to the timer. Film the simulator while this runs.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('pages open and close on one ground', (tester) async {
    (await SharedPreferences.getInstance()).clear();
    final settings = SettingsService();
    await settings.completeOnboarding(
      InstrumentFilter.bass,
      years: 3,
      goalId: 'groove',
      dailyGoalSeconds: 30 * 60,
    );
    await tester.pumpWidget(
      PracticeTrackerApp(
        repository: SqflitePracticeRepository(DatabaseService()),
        settings: settings,
        metronome: SilentMetronomeEngine(),
        animateBackground: false,
      ),
    );
    Future<void> hold(int ms) =>
        Future<void>.delayed(Duration(milliseconds: ms));
    // From the left edge, held a moment in the middle, then let go.
    Future<void> swipeBack() async {
      final height = tester.view.physicalSize.height / tester.view.devicePixelRatio;
      final finger = await tester.startGesture(Offset(4, height / 2));
      for (var i = 0; i < 20; i++) {
        await finger.moveBy(const Offset(15, 0));
        await hold(16);
      }
      await hold(700);
      await finger.up();
      await hold(1500);
    }

    await hold(1500);
    await tester.tap(find.byTooltip('Settings'));
    await hold(1200);
    expect(find.text('Daily goal'), findsWidgets);
    await swipeBack();
    expect(find.text('Daily goal'), findsNothing);
    await tester.tap(find.text('Report').last);
    await hold(700);
    await tester.scrollUntilVisible(
      find.textContaining('Backup'),
      300,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await hold(500);
    await tester.tap(find.textContaining('Backup').last);
    await hold(1200);
    expect(find.textContaining('Keep a copy'), findsOneWidget);
    await swipeBack();
    expect(find.textContaining('Keep a copy'), findsNothing);
  });
}
