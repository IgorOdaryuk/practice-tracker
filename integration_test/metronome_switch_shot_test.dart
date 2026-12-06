import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:practice_tracker/data/database_service.dart';
import 'package:practice_tracker/data/metronome_engine.dart';
import 'package:practice_tracker/data/practice_repository.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/main.dart';
import 'package:practice_tracker/models/instrument.dart';
import 'package:practice_tracker/viewmodels/metronome_view_model.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Metronome on/off switch on the tabs away from Practice: shoots each tab.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('switch on Path, Report and Rewards', (tester) async {
    (await SharedPreferences.getInstance()).clear();
    final settings = SettingsService();
    await settings.completeOnboarding(InstrumentFilter.bass,
        years: 3, goalId: 'groove', dailyGoalSeconds: 30 * 60);
    await settings.rememberTrialStart(DateTime.now());
    final repository = SqflitePracticeRepository(DatabaseService());
    await repository.deleteAll();
    await tester.pumpWidget(PracticeTrackerApp(
      repository: repository,
      settings: settings,
      metronome: SilentMetronomeEngine(),
    ));
    await tester.pumpAndSettle();
    await binding.convertFlutterSurfaceToImage();
    final ctx = tester.element(find.text('Practice').last);
    await Provider.of<MetronomeViewModel>(ctx, listen: false).start();
    await tester.pumpAndSettle();
    await binding.takeScreenshot('ms-0-practice');
    for (final tab in ['Path', 'Report', 'Rewards']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      await binding.takeScreenshot('ms-1-${tab.toLowerCase()}-on');
    }
    await tester.tap(find.byTooltip('Stop the click'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('ms-2-rewards-off');
  });
}
