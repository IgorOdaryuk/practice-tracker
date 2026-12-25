import 'dart:async';

import 'package:flutter/material.dart';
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

/// 25.12 tester notes: rename own exercises, compact plan rows,
/// Report bars that follow the plan.
/// 19.12 tester notes, on a device: own exercises after a cold start, the
/// press highlight of a plan line, what Add says about the plan, and the ink
/// on the bright blocks.
/// 24.12 tester notes, on a device: welcome cards, own guitar exercise for a
/// bassist, long names in the plan, Report and Rewards edges.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const own = Exercise(id: 'custom_1', name: 'g yea', instrument: Instrument.guitar, blurb: '');
  const own2 = Exercise(id: 'custom_2', name: 'Slap and pop on the E string', instrument: Instrument.bass, blurb: '');

  testWidgets('aeris 25.12 shots', (tester) async {
    (await SharedPreferences.getInstance()).clear();
    final settings = SettingsService();
    await settings.completeOnboarding(InstrumentFilter.bass, years: 3, goalId: 'groove', dailyGoalSeconds: 60 * 60);
    await settings.rememberTrialStart(DateTime.now().subtract(const Duration(days: 2)));
    await settings.setCustomExercises(const [own, own2]);
    await settings.setDayPlan(
      DayPlan.empty(DateTime.now())
          .add(exerciseId: own.id, minutes: 15, budgetMinutes: 60)!
          .add(exerciseId: own2.id, minutes: 15, budgetMinutes: 60)!
          .add(exerciseId: 'bass_pluck', minutes: 5, budgetMinutes: 60)!,
    );
    setCustomExercises(const []);
    setRetiredExercises(const []);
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
    await tester.tap(find.byKey(const ValueKey('plan-line-custom_2')));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a25-1-own-picked');
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a25-0-report-tile');
    await tester.scrollUntilVisible(find.text('COVERAGE'), 300, scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -250));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a25-0b-report-bars');
    await tester.tap(find.text('Practice'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('plan-line-bass_pluck')));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a25-2-builtin-picked');
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('own-custom_1')));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a25-3-settings');
    await tester.tap(find.byKey(const ValueKey('own-custom_1')));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a25-4-edit');
    await tester.enterText(find.byKey(const ValueKey('edit-exercise-name')), 'G major scale');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a25-5-renamed');
    await tester.dragFrom(const Offset(5, 400), const Offset(300, 0));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a25-6-practice');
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
