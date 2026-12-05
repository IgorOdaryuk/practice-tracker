import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/purchase_service.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/viewmodels/access_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A store that never touches StoreKit: buying simply emits the record the real
/// store would have emitted, so the entitlement rules can be tested on their own.
class FakePurchaseBackend implements PurchaseBackend {
  FakePurchaseBackend({this.available = true, this.boughtAt});

  final bool available;
  final DateTime? boughtAt;
  final _controller = StreamController<List<PurchaseRecord>>.broadcast();

  /// Purchases the account already owns; replayed on [restorePurchases].
  final List<PurchaseRecord> owned = [];

  int restoreCount = 0;

  @override
  bool get hasStore => true;

  @override
  Stream<List<PurchaseRecord>> get purchases => _controller.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<StoreProduct>> loadProducts(Set<String> ids) async => const [
    StoreProduct(id: Products.trial, title: '7-day Trial', price: 'Free'),
    StoreProduct(id: Products.unlock, title: 'Unlock', price: '\$9.99'),
  ];

  @override
  Future<void> buy(String productId) async {
    final record = PurchaseRecord(productId: productId, purchasedAt: boughtAt);
    owned.add(record);
    _controller.add([record]);
  }

  @override
  Future<void> restorePurchases() async {
    restoreCount++;
    if (owned.isNotEmpty) _controller.add(List.of(owned));
  }

  @override
  void dispose() => _controller.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime clock;
  DateTime now() => clock;

  setUp(() {
    clock = DateTime(2026, 8, 16, 12);
    SharedPreferences.setMockInitialValues({});
  });

  /// Builds the view model and waits for its constructor load to settle.
  Future<AccessViewModel> build(FakePurchaseBackend backend) async {
    final vm = AccessViewModel(backend, SettingsService(), now: now);
    addTearDown(vm.dispose);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return vm;
  }

  test('a fresh install has no access until the trial is started', () async {
    final vm = await build(FakePurchaseBackend());

    expect(vm.hasAccess, isFalse);
    expect(vm.trialStarted, isFalse);
    expect(vm.unlockPrice, '\$9.99');
  });

  test(
    '"Not now" opens the app without granting access, and is remembered',
    () async {
      final vm = await build(FakePurchaseBackend());
      expect(vm.offerDismissed, isFalse);

      await vm.dismissOffer();
      expect(vm.offerDismissed, isTrue);
      expect(vm.hasAccess, isFalse);
      expect(vm.trialStarted, isFalse);

      final again = await build(FakePurchaseBackend());
      expect(again.offerDismissed, isTrue);
    },
  );

  test('a refunded unlock is taken back on the next launch', () async {
    final backend = FakePurchaseBackend();
    final vm = await build(backend);
    await vm.startTrial();
    await vm.unlock();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(vm.unlocked, isTrue);

    // Apple refunds the unlock: it no longer appears among what is owned.
    final refunded = FakePurchaseBackend()
      ..owned.addAll(
        backend.owned.where((r) => r.productId != Products.unlock),
      );
    final again = await build(refunded);
    expect(again.unlocked, isFalse);
  });

  test(
    'a store that answers with nothing never takes a paid unlock away',
    () async {
      final backend = FakePurchaseBackend();
      final vm = await build(backend);
      await vm.unlock();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.unlocked, isTrue);

      final again = await build(
        FakePurchaseBackend(),
      ); // owns nothing it reports
      expect(again.unlocked, isTrue);
    },
  );

  test('the trial can start once the unlock price is known', () async {
    final vm = await build(FakePurchaseBackend());
    expect(vm.unlockPrice, '\$9.99');
    expect(vm.canStartTrial, isTrue);
  });

  test('starting the trial opens everything for seven days', () async {
    final vm = await build(FakePurchaseBackend(boughtAt: clock));

    await vm.startTrial();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(vm.hasAccess, isTrue);
    expect(vm.trialDaysLeft, 7);

    // Six days in: still inside the free period.
    clock = clock.add(const Duration(days: 6));
    expect(vm.hasAccess, isTrue);
    expect(vm.trialDaysLeft, 1);

    // Day eight: the progress is behind the wall, the timer is not.
    clock = clock.add(const Duration(days: 2));
    expect(vm.hasAccess, isFalse);
    expect(vm.trialDaysLeft, 0);
  });

  test('unlocking survives the trial running out', () async {
    final vm = await build(FakePurchaseBackend(boughtAt: clock));

    await vm.startTrial();
    await vm.unlock();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    clock = clock.add(const Duration(days: 400));
    expect(vm.unlocked, isTrue);
    expect(vm.hasAccess, isTrue, reason: 'a purchase does not expire');
  });

  test('restoring a trial cannot extend the free period', () async {
    final started = clock;
    final backend = FakePurchaseBackend(boughtAt: started);
    final vm = await build(backend);

    await vm.startTrial();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // Four days later the app is reinstalled and the store replays the trial —
    // but with today's date attached, which would hand out a second week.
    clock = clock.add(const Duration(days: 4));
    backend.owned
      ..clear()
      ..add(PurchaseRecord(productId: Products.trial, purchasedAt: clock));
    await vm.restore();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(vm.trialDaysLeft, 3, reason: 'still counted from the first start');
  });

  test(
    'a returning paid user is not locked out while the store answers',
    () async {
      SharedPreferences.setMockInitialValues({'entitlement_unlocked': true});
      final vm = await build(FakePurchaseBackend(available: false));

      expect(vm.hasAccess, isTrue);
    },
  );
}
