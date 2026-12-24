import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:practice_tracker/data/database_service.dart';
import 'package:practice_tracker/data/metronome_engine.dart';
import 'package:practice_tracker/data/practice_repository.dart';
import 'package:practice_tracker/data/purchase_service.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/main.dart';
import 'package:practice_tracker/models/day_plan.dart';
import 'package:practice_tracker/models/exercise.dart';
import 'package:practice_tracker/models/instrument.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 19.12 tester notes, on a device: own exercises after a cold start, the
/// press highlight of a plan line, what Add says about the plan, and the ink
/// on the bright blocks.
/// 24.12 tester notes, on a device: welcome cards, own guitar exercise for a
/// bassist, long names in the plan, Report and Rewards edges.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const own = Exercise(
    id: 'custom_1',
    name: 'Slow sixteenth notes on the open strings with a metronome',
    instrument: Instrument.guitar,
    blurb: '',
  );

  Future<void> open(WidgetTester tester, SettingsService settings) async {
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
  }

  testWidgets('aeris 24.12 welcome', (tester) async {
    (await SharedPreferences.getInstance()).clear();
    await open(tester, SettingsService());
    await binding.convertFlutterSurfaceToImage();
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a24-0-welcome');
  });

  testWidgets('aeris 24.12 shots', (tester) async {
    (await SharedPreferences.getInstance()).clear();
    final settings = SettingsService();
    await settings.completeOnboarding(
      InstrumentFilter.bass,
      years: 3,
      goalId: 'groove',
      dailyGoalSeconds: 30 * 60,
    );
    await settings.rememberTrialStart(DateTime.now().subtract(const Duration(days: 2)));
    await settings.setCustomExercises(const [own]);
    await settings.setDayPlan(
      DayPlan.empty(DateTime.now()).add(exerciseId: own.id, minutes: 10, budgetMinutes: 30)!,
    );
    setCustomExercises(const []);
    setRetiredExercises(const []);
    await open(tester, settings);
    await binding.convertFlutterSurfaceToImage();
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a24-1-practice');
    await tester.ensureVisible(find.textContaining('Add ('));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Add ('));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.textContaining('Slow sixteenth').last, 80, scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a24-2-add');
    await tester.tapAt(const Offset(20, 60));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a24-3-report');
    await tester.tap(find.text('Rewards'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a24-4-rewards');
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
