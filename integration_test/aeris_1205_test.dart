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
import 'package:practice_tracker/viewmodels/timer_view_model.dart';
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

  testWidgets('session: click stops on leaving, report, fade back', (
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
    final metronome = Provider.of<MetronomeViewModel>(ctx, listen: false);
    final timer = Provider.of<TimerViewModel>(ctx, listen: false);

    await tester.ensureVisible(find.textContaining('Start').first);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Start').first);
    await tester.pump(const Duration(seconds: 2));
    expect(timer.isRunning, isTrue);
    await tester.ensureVisible(find.byTooltip('Start the click'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('Start the click'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(metronome.playing, isTrue);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      metronome.playing,
      isFalse,
      reason: 'click stops in background during a session',
    );
    expect(timer.isRunning, isTrue, reason: 'session keeps running');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 1));
    expect(
      metronome.playing,
      isFalse,
      reason: 'stays off until started by hand',
    );

    // Goal line is locked mid-session.
    await tester.tap(find.textContaining('min today').first);
    await tester.pumpAndSettle();
    expect(
      find.text('Daily goal'),
      findsNothing,
      reason: 'goal locked mid-session',
    );
    await binding.takeScreenshot('pj9-running');

    await tester.tap(find.text('Stop').first);
    await tester.pumpAndSettle();
    if (find.text('Stopping already?').evaluate().isNotEmpty) {
      await tester.tap(find.text('Stop').last);
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.text('Save session'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save session'));
    await tester.pumpAndSettle();
    // The "was your phone in your hand?" check can come up first.
    if (find.text('No, locked in').evaluate().isNotEmpty) {
      await tester.tap(find.text('No, locked in'));
      await tester.pumpAndSettle();
    }
    await binding.takeScreenshot('pj9-report');
    await tester.tap(find.text('Done').last);
    for (final ms in [60, 60, 60, 60, 60]) {
      await tester.pump(Duration(milliseconds: ms));
      await binding.takeScreenshot(
        'pj9-pop-${DateTime.now().millisecondsSinceEpoch}',
      );
    }
    await tester.pumpAndSettle();
    await binding.takeScreenshot('pj9-back');
    await openTab(tester, 'Rewards');
    await binding.takeScreenshot('pj9-rewards-top');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -260));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('pj9-rewards-scrolled');
    await openTab(tester, 'Report');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('pj9-report-mid');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('pj9-report-scrolled');
  });

  testWidgets('plan line change sheet and goal floor', (tester) async {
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
    await plan.add(list[2].id, 10);
    await tester.pumpAndSettle();
    await tester.tap(find.text(list[1].name).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change').first);
    await tester.pumpAndSettle();
    await binding.takeScreenshot('pj9-change-sheet');
    await tester.tap(find.text(list[3].name).last);
    await tester.tap(find.text('5').last);
    await tester.pumpAndSettle();
    await binding.takeScreenshot('pj9-change-picked');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(plan.plan.items[1].exerciseId, list[3].id);
    expect(plan.plan.items[1].minutes, 5);
    await binding.takeScreenshot('pj9-change-saved');
    await tester.tap(find.textContaining('min today').first);
    await tester.pumpAndSettle();
    await binding.takeScreenshot('pj9-goal-floor');
  });

  testWidgets(
    'add session: minutes capped, done bar above keyboard, keyboard closes on back',
    (tester) async {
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
      await openTab(tester, 'Report');
      await tester.scrollUntilVisible(
        find.text('All sessions'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('All sessions'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add session'));
      await tester.pumpAndSettle();
      final minutes = find.byType(TextField).first;
      await tester.enterText(minutes, '9999');
      await tester.pump();
      final typed = tester.widget<TextField>(minutes).controller!.text;
      expect(
        (int.tryParse(typed) ?? 0) <= 180,
        isTrue,
        reason: 'minutes capped, got $typed',
      );
      // Software keyboard as on a phone: 336 pt like the iPhone number pad.
      tester.view.viewInsets = FakeViewPadding(
        bottom: 336 * tester.view.devicePixelRatio,
      );
      await tester.ensureVisible(find.byType(TextField).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).last);
      await tester.pumpAndSettle();
      await binding.takeScreenshot('pj9-keyboard-note');
      await tester.tap(minutes);
      await tester.pumpAndSettle();
      await binding.takeScreenshot('pj9-keyboard-minutes');
      expect(find.text('Done'), findsOneWidget);
      // Back while a field is focused: no focus may stay behind on History.
      await tester.pageBack();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(
        FocusManager.instance.primaryFocus?.context?.widget is EditableText,
        isFalse,
        reason: 'keyboard closes when leaving the editor',
      );
      await binding.takeScreenshot('pj9-history-after');
    },
  );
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
