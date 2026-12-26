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
import 'package:practice_tracker/models/instrument.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tester, 26.12: the tempo field on "Log this session" took any number of
/// digits.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tempo and note stop at their limits', (tester) async {
    (await SharedPreferences.getInstance()).clear();
    final settings = SettingsService();
    await settings.completeOnboarding(
      InstrumentFilter.bass,
      years: 3,
      goalId: 'groove',
      dailyGoalSeconds: 30 * 60,
    );
    await settings.rememberTrialStart(
      DateTime.now().subtract(const Duration(days: 2)),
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

    await tester.tap(find.text('Practice').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.textContaining('Start'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Start'));
    await tester.pump(const Duration(seconds: 2));
    await tester.ensureVisible(find.text('Stop'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    if (find.text('Stopping already?').evaluate().isNotEmpty) {
      await tester.tap(find.widgetWithText(TextButton, 'Stop'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Save session'), findsOneWidget);

    final tempo = find.widgetWithText(TextField, 'Tempo (optional)');
    final note = find.widgetWithText(TextField, 'Note (optional)');
    String text(Finder f) => tester.widget<TextField>(f).controller!.text;

    // Typed one key at a time, as on the phone: the fourth digit is refused.
    await tester.tap(tempo);
    await tester.pumpAndSettle();
    for (final typed in ['1', '10', '101', '1010', '10101']) {
      await tester.enterText(
        tempo,
        typed.length > 3 ? '${text(tempo)}${typed[typed.length - 1]}' : typed,
      );
      await tester.pump();
    }
    expect(text(tempo), '101');
    await tester.enterText(tempo, '301');
    await tester.pump();
    expect(text(tempo), '101');
    await tester.enterText(tempo, '12a');
    await tester.pump();
    expect(text(tempo), '12');
    await tester.enterText(tempo, '300');
    await tester.pump();
    expect(text(tempo), '300');

    await tester.enterText(note, 'x' * 500);
    await tester.pump();
    expect(text(note).length, 200);
    await tester.pumpAndSettle();
    await tester.pump();
    await binding.takeScreenshot('a1226b-1-log-limits');
    await tester.pump();
    await binding.takeScreenshot('a1226b-1-log-limits');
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
