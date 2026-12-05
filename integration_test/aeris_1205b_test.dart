import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:practice_tracker/data/database_service.dart';
import 'package:practice_tracker/data/practice_repository.dart';
import 'package:practice_tracker/data/purchase_service.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/main.dart';
import 'package:practice_tracker/models/exercise.dart';
import 'package:practice_tracker/models/instrument.dart';
import 'package:practice_tracker/models/practice_session.dart';
import 'package:practice_tracker/viewmodels/exercises_view_model.dart';
import 'package:practice_tracker/viewmodels/plan_view_model.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tester, 05.12 evening: own exercise removed while on today's plan, and the
/// slash in the Exercises tile. Walks the fixes from the tester's notes on a real simulator and
/// takes a shot of each.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<PracticeRepository> seed() async {
    final repository = SqflitePracticeRepository(DatabaseService());
    await repository.deleteAll();
    final today = DateTime.now();
    final exercises = exercisesFor(InstrumentFilter.bass);
    for (var daysAgo = 50; daysAgo >= 1; daysAgo--) {
      if (daysAgo % 4 == 0) continue;
      await repository.addSession(
        PracticeSession(
          exerciseId: exercises[daysAgo % exercises.length].id,
          durationSeconds: (10 + (daysAgo * 7) % 30) * 60,
          startedAt: DateTime(today.year, today.month, today.day - daysAgo, 19),
          note: '',
        ),
      );
    }
    return repository;
  }

  Future<SettingsService> settingsWith({required int trialDaysAgo}) async {
    (await SharedPreferences.getInstance()).clear();
    final settings = SettingsService();
    await settings.completeOnboarding(
      InstrumentFilter.bass,
      years: 3,
      goalId: 'groove',
      dailyGoalSeconds: 30 * 60,
    );
    await settings.rememberTrialStart(
      DateTime.now().subtract(Duration(days: trialDaysAgo)),
    );
    return settings;
  }

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets('removed own exercise leaves the plan, keeps its name', (
    tester,
  ) async {
    final repository = await seed();
    final settings = await settingsWith(trialDaysAgo: 1);
    await tester.pumpWidget(
      PracticeTrackerApp(
        repository: repository,
        settings: settings,
        purchases: _Backend(store: false),
      ),
    );
    await tester.pumpAndSettle();
    await binding.convertFlutterSurfaceToImage();
    await openTab(tester, 'Practice');
    final ctx = tester.element(find.text('Practice').last);
    final own = Provider.of<ExercisesViewModel>(ctx, listen: false);
    final plan = Provider.of<PlanViewModel>(ctx, listen: false);
    for (final n in ['a', 'b', 'c']) {
      expect(await own.add(n, Instrument.drums), isTrue);
    }
    // One session logged on an own exercise, so history has to name it later.
    await repository.addSession(
      PracticeSession(
        exerciseId: own.exercises.first.id,
        durationSeconds: 600,
        startedAt: DateTime.now().subtract(const Duration(hours: 1)),
        note: '',
      ),
    );
    await plan.add(exercisesFor(InstrumentFilter.bass).first.id, 15);
    for (final e in own.exercises) {
      await plan.add(e.id, 10);
    }
    await tester.pumpAndSettle();
    await binding.takeScreenshot('pj10-plan-before');

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    while (find.byTooltip('Remove').evaluate().isNotEmpty) {
      await tester.ensureVisible(find.byTooltip('Remove').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Remove').first);
      await tester.pumpAndSettle();
    }
    await binding.takeScreenshot('pj10-settings-after');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await binding.takeScreenshot('pj10-plan-after');
    expect(find.textContaining('custom_'), findsNothing);
    expect(plan.plan.items.length, 1);

    await openTab(tester, 'Report');
    await binding.takeScreenshot('pj10-report-top');
    expect(find.textContaining('custom_'), findsNothing);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('pj10-report-mid');
    final history = find.text('All sessions');
    {
      await tester.scrollUntilVisible(
        history,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(history.first);
      await tester.pumpAndSettle();
      await binding.takeScreenshot('pj10-history');
      expect(find.textContaining('custom_'), findsNothing);
      expect(find.text('a'), findsWidgets);
    }
  });
}

class _Backend implements PurchaseBackend {
  _Backend({required this.store});
  final bool store;
  final _c = StreamController<List<PurchaseRecord>>.broadcast();
  @override
  bool get hasStore => store;
  @override
  Stream<List<PurchaseRecord>> get purchases => _c.stream;
  @override
  Future<bool> isAvailable() async => store;
  @override
  Future<List<StoreProduct>> loadProducts(Set<String> ids) async => store
      ? const [
          StoreProduct(id: Products.trial, title: 'Trial', price: 'Free'),
          StoreProduct(id: Products.unlock, title: 'Unlock', price: r'$9.99'),
        ]
      : const [];
  @override
  Future<void> buy(String productId) async {}
  @override
  Future<void> restorePurchases() async {}
  @override
  void dispose() => _c.close();
}
