import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:practice_tracker/data/database_service.dart';
import 'package:practice_tracker/data/metronome_engine.dart';
import 'package:practice_tracker/data/practice_repository.dart';
import 'package:practice_tracker/data/purchase_service.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/main.dart';
import 'package:practice_tracker/models/instrument.dart';
import 'package:practice_tracker/ui/widgets/hold_repeat.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tester, 26.12: holding + on the metronome did nothing; a white dot under
/// the finger on Unlock; Backup swiped away see-through.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('hold, unlock, swipe', (tester) async {
    (await SharedPreferences.getInstance()).clear();
    final settings = SettingsService();
    await settings.completeOnboarding(
      InstrumentFilter.bass,
      years: 3,
      goalId: 'groove',
      dailyGoalSeconds: 30 * 60,
    );
    await settings.rememberTrialStart(
      DateTime.now().subtract(const Duration(days: 9)),
    );
    final repository = SqflitePracticeRepository(DatabaseService());
    await repository.deleteAll();
    await tester.pumpWidget(
      PracticeTrackerApp(
        repository: repository,
        settings: settings,
        purchases: _Backend(),
        metronome: SilentMetronomeEngine(),
        animateBackground: false,
      ),
    );
    await tester.pumpAndSettle();
    await binding.convertFlutterSurfaceToImage();
    await tester.pumpAndSettle();

    // 1. Hold + on the practice screen.
    await tester.tap(find.text('Practice').last);
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a1226-1-before-hold');
    final plus = find.byKey(const ValueKey('tempo-faster'));
    final hold = await tester.startGesture(tester.getCenter(plus));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 30));
    await tester.pump(HoldRepeat.every * 4);
    await binding.takeScreenshot('a1226-2-holding');
    expect(find.text('Faster'), findsNothing);
    await hold.up();
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a1226-3-after-hold');

    // 2. The wall on Path, Unlock pressed.
    await tester.tap(find.text('Path').last);
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a1226-4-wall');
    final unlock = find.textContaining('Unlock for');
    final press = await tester.startGesture(tester.getCenter(unlock));
    await tester.pump(const Duration(milliseconds: 60));
    await binding.takeScreenshot('a1226-5-unlock-pressed');
    await press.up();
    await tester.pump(const Duration(milliseconds: 150));
    await binding.takeScreenshot('a1226-6-unlock-busy');
    _Backend.release?.complete();
    await tester.pumpAndSettle();

    // 3. Backup, swiped half way back.
    await tester.tap(find.text('Back up'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a1226-7-backup');
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    final finger = await tester.startGesture(Offset(4, size.height / 2));
    await finger.moveBy(const Offset(30, 0));
    await finger.moveBy(Offset(size.width * 0.45, 0));
    // The picture is taken a frame behind: draw the dragged page twice.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 120));
    await binding.takeScreenshot('a1226-8-swipe-half');
    await finger.moveBy(Offset(size.width * 0.3, 0));
    await finger.up();
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a1226-9-swiped');
    expect(find.text('Backup'), findsNothing);
  });
}

class _Backend implements PurchaseBackend {
  static Completer<void>? release;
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
      price: r'$11.99',
    ),
  ];
  @override
  Future<void> buy(String productId) {
    release = Completer<void>();
    return release!.future;
  }

  @override
  Future<void> restorePurchases() async {}
  @override
  void dispose() => _c.close();
}
