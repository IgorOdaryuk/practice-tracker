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
import 'package:practice_tracker/viewmodels/timer_view_model.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Screens behind the 06.12 tester notes: practice with an exercise off the
/// plan, then planned, and the paywall after the free period.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('aeris 06.12 shots', (tester) async {
    (await SharedPreferences.getInstance()).clear();
    final settings = SettingsService();
    await settings.completeOnboarding(
      InstrumentFilter.drums,
      years: 3,
      goalId: 'groove',
      dailyGoalSeconds: 90 * 60,
    );
    await settings.rememberTrialStart(
      DateTime.now().subtract(const Duration(days: 9)),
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

    final timer = tester.element(find.byType(HomeScreen)).read<TimerViewModel>();
    timer.selectExercise(exerciseById('drums_paradiddle')!);
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a6-1-practice-off-plan');

    await tester.tap(find.textContaining('Add ('));
    await tester.pumpAndSettle();
    await tester.tap(find.text(exerciseById('drums_singles')!.name).last);
    await tester.tap(find.text('10'));
    await tester.pump();
    await tester.tap(find.text('Add to plan'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a6-2-practice-planned');

    await tester.tap(find.text('Path'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a6-3-paywall');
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
