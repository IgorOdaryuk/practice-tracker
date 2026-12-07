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
import 'package:practice_tracker/viewmodels/metronome_view_model.dart';
import 'package:practice_tracker/viewmodels/plan_view_model.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Walks the fixes from the tester's 04.12 notes on a real simulator and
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

  testWidgets('full access: plan, metronome, calendar, add session', (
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
    final plan = Provider.of<PlanViewModel>(ctx, listen: false);
    final list = exercisesFor(InstrumentFilter.bass);
    await plan.add(list[0].id, 10);
    await plan.add(list[1].id, 10);
    await tester.pumpAndSettle();

    // Press and hold the cross: the press circle has to sit on the cross.
    final cross = find.byTooltip('Remove from plan').first;
    final gesture = await tester.startGesture(tester.getCenter(cross));
    await tester.pump(const Duration(milliseconds: 250));
    await binding.takeScreenshot('pj-1-cross-pressed');
    await gesture.cancel();
    await tester.pumpAndSettle();

    // Metronome: on, then the app goes to the background with no session.
    final metronome = Provider.of<MetronomeViewModel>(ctx, listen: false);
    await tester.ensureVisible(find.byTooltip('Start the click').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Start the click').first);
    // The real audio engine can take a few seconds to start on a simulator.
    for (var i = 0; i < 30 && !metronome.playing; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(metronome.playing, isTrue);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(milliseconds: 300));
    expect(metronome.playing, isFalse, reason: 'click stops in background');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    // Metronome: on, then another plan line is picked.
    await tester.ensureVisible(find.byTooltip('Start the click').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Start the click').first);
    // The real audio engine can take a few seconds to start on a simulator.
    for (var i = 0; i < 30 && !metronome.playing; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(metronome.playing, isTrue);
    await tester.tap(find.text(list[1].name).first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(metronome.playing, isFalse, reason: 'click stops on switch');
    await tester.pumpAndSettle();

    await openTab(tester, 'Report');
    await binding.takeScreenshot('pj-2-report-top');
    await tester.scrollUntilVisible(find.byTooltip('Previous month'), 300);
    await tester.pumpAndSettle();
    await binding.takeScreenshot('pj-3-calendar-now');
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('pj-4-calendar-prev');

    await tester.dragUntilVisible(
      find.text('All sessions'),
      find.byType(Scrollable).first,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('All sessions'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add session'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).first);
    await tester.enterText(find.byType(TextField).first, '77');
    await tester.pumpAndSettle();
    await binding.takeScreenshot('pj-5-add-session-keyboard');
    if (find.text('Done').evaluate().isNotEmpty) {
      await tester.tap(find.text('Done').last);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byIcon(Icons.calendar_today_outlined).first);
    await tester.pumpAndSettle();
    await binding.takeScreenshot('pj-6-add-session-date');
  });

  testWidgets('free period over: this week only', (tester) async {
    final repository = await seed();
    final settings = await settingsWith(trialDaysAgo: 10);
    await tester.pumpWidget(
      PracticeTrackerApp(
        repository: repository,
        settings: settings,
        purchases: _Backend(store: true),
      ),
    );
    await tester.pumpAndSettle();
    await binding.convertFlutterSurfaceToImage();
    await openTab(tester, 'Report');
    await binding.takeScreenshot('pj-7-free-report-top');
    expect(find.text('CALENDAR'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Every month and every session'),
      300,
    );
    await tester.pumpAndSettle();
    await binding.takeScreenshot('pj-8-free-report-bottom');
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
