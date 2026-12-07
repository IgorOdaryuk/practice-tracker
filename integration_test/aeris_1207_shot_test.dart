import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:practice_tracker/data/database_service.dart';
import 'package:practice_tracker/data/metronome_engine.dart';
import 'package:practice_tracker/data/practice_repository.dart';
import 'package:practice_tracker/data/purchase_service.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/main.dart';
import 'package:practice_tracker/models/exercise.dart';
import 'package:practice_tracker/models/instrument.dart';
import 'package:practice_tracker/ui/home_screen.dart';
import 'package:practice_tracker/viewmodels/plan_view_model.dart';
import 'package:practice_tracker/viewmodels/timer_view_model.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 07.12 tester notes: crossing out the line on the timer left an "On the
/// timer" card under the plan, and added exercises did not always show.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('aeris 07.12 shots', (tester) async {
    (await SharedPreferences.getInstance()).clear();
    final settings = SettingsService();
    await settings.completeOnboarding(
      InstrumentFilter.drums,
      years: 3,
      goalId: 'groove',
      dailyGoalSeconds: 90 * 60,
    );
    await settings.rememberTrialStart(
      DateTime.now().subtract(const Duration(days: 2)),
    );
    await tester.pumpWidget(
      PracticeTrackerApp(
        repository: SqflitePracticeRepository(DatabaseService()),
        settings: settings,
        purchases: _Backend(),
        metronome: SilentMetronomeEngine(),
        animateBackground: false,
      ),
    );
    await tester.pumpAndSettle();
    await binding.convertFlutterSurfaceToImage();
    await tester.pumpAndSettle();

    final home = tester.element(find.byType(HomeScreen));
    final plan = home.read<PlanViewModel>();
    final timer = home.read<TimerViewModel>();
    await plan.add('drums_doubles', 35);
    await plan.add('drums_singles', 5);
    await plan.add('drums_groove', 15);
    await tester.pumpAndSettle();
    timer.selectExercise(exerciseById('drums_doubles')!);
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a7-1-doubles-picked');

    // The tester crossed out the line that was on the timer.
    await tester.tap(find.byTooltip('Remove from plan').first);
    await tester.pumpAndSettle();
    expect(find.text('ON THE TIMER'), findsNothing);
    await binding.takeScreenshot('a7-2-after-cross');

    // Add two more through the sheet: both show at once.
    await tester.ensureVisible(find.textContaining('Add ('));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Add ('));
    await tester.pumpAndSettle();
    await tester.tap(find.text(exerciseById('drums_paradiddle')!.name).last);
    await tester.ensureVisible(
      find.text(exerciseById('drums_independence')!.name).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(exerciseById('drums_independence')!.name).last);
    await tester.tap(find.text('10'));
    await tester.pump();
    await tester.tap(find.textContaining('to plan'));
    await tester.pumpAndSettle();
    expect(plan.plan.items.length, 4);
    expect(find.text(exerciseById('drums_independence')!.name), findsOneWidget);
    await tester.ensureVisible(find.text(exerciseById('drums_independence')!.name));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a7-3-after-add');
  });
}

class _Backend implements PurchaseBackend {
  final _c = StreamController<List<PurchaseRecord>>.broadcast();
  @override
  bool get hasStore => true;
  @override
  Stream<List<PurchaseRecord>> get purchases => _c.stream;
  @override
  Future<bool> isAvailable() async => true;
  @override
  Future<List<StoreProduct>> loadProducts(Set<String> ids) async => const [
    StoreProduct(id: Products.trial, title: '7-day Trial', price: 'Free'),
    StoreProduct(
      id: Products.unlock,
      title: 'Unlock everything',
      price: r'$9.99',
    ),
  ];
  @override
  Future<void> buy(String productId) async {}
  @override
  Future<void> restorePurchases() async {}
  @override
  void dispose() => _c.close();
}
