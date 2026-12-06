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
import 'package:practice_tracker/ui/widgets/trial_notice.dart';
import 'package:practice_tracker/viewmodels/metronome_view_model.dart';
import 'package:practice_tracker/viewmodels/plan_view_model.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tester, 05.12 late: picking a plan line made its text slide in, and the top
/// bar buttons are glass now. Shoots the pick mid-animation and the page
/// scrolled under the bar.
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

  Future<SettingsService> settingsWith({
    required int trialDaysAgo,
    InstrumentFilter instrument = InstrumentFilter.bass,
  }) async {
    (await SharedPreferences.getInstance()).clear();
    final settings = SettingsService();
    await settings.completeOnboarding(
      instrument,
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

  testWidgets('picking a plan line does not move its text', (tester) async {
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
    final bass = exercisesFor(InstrumentFilter.bass);
    await plan.add(bass[0].id, 10);
    await plan.add(bass[1].id, 10);
    await plan.add(bass[2].id, 10);
    await tester.pumpAndSettle();
    final second = find.text(bass[1].name).first;
    await tester.ensureVisible(second);
    await tester.pumpAndSettle();
    final before = tester.getTopLeft(second);
    await tester.tap(second);
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.getTopLeft(second).dx, before.dx);
    await binding.takeScreenshot('pj11-pick-mid');
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(second).dx, before.dx);
    await binding.takeScreenshot('pj11-pick-done');
    final blurb = find.text(bass[1].blurb);
    expect(
      tester.getTopLeft(blurb).dx,
      tester.getTopLeft(find.text(bass[1].name).first).dx,
    );
    // Page scrolled so the plan sits under the glass buttons.
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -260),
    );
    await tester.pumpAndSettle();
    await binding.takeScreenshot('pj11-under-glass');

    // Metronome tops out at 300, not 400.
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, 400),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byIcon(Icons.graphic_eq));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.graphic_eq));
    await tester.pumpAndSettle();
    final metronome = Provider.of<MetronomeViewModel>(
      tester.element(find.text('BPM')),
      listen: false,
    );
    await metronome.setBpm(295);
    await tester.pumpAndSettle();
    await tester.tap(find.text('+5'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+5'));
    await tester.pumpAndSettle();
    expect(metronome.bpm, 300);
    expect(find.text('300'), findsWidgets);
    await binding.takeScreenshot('pj11-metronome-300');
    await metronome.setBpm(90);
  });

  for (final instrument in [InstrumentFilter.drums, InstrumentFilter.bass]) {
    testWidgets(
      'free-access card sits at one height on every tab, $instrument',
      (tester) async {
        final repository = await seed();
        final settings = await settingsWith(
          trialDaysAgo: 6,
          instrument: instrument,
        );
        await tester.pumpWidget(
          PracticeTrackerApp(
            repository: repository,
            settings: settings,
            purchases: _Backend(store: true),
          ),
        );
        await tester.pumpAndSettle();
        await binding.convertFlutterSurfaceToImage();
      final ys = <String, double>{};
        for (final tab in ['Path', 'Practice', 'Report']) {
          await openTab(tester, tab);
          final card = find.byType(TrialNotice).hitTestable();
          expect(card, findsOneWidget, reason: tab);
          ys[tab] = tester.getTopLeft(card).dy;
          await binding.takeScreenshot('pj11-trial-${instrument.name}-$tab');
        }
        expect(ys.values.toSet().length, 1, reason: '$ys');
      },
    );
  }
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
