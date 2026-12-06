import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'package:in_app_purchase/in_app_purchase.dart';

/// Store products this app sells.
///
/// The trial is a real, zero-priced non-consumable rather than a local flag:
/// App Store guideline 3.1.1 asks for exactly that ("XX-day Trial" at price
/// tier 0), and it buys us something a local flag cannot — the purchase is
/// attached to the Apple Account, so deleting and reinstalling the app does not
/// hand the user a fresh week.
class Products {
  static const String trial = 'com.odaryuk.practiceTracker.trial7';
  static const String unlock = 'com.odaryuk.practiceTracker.unlock';

  static const Set<String> all = {trial, unlock};

  /// Length of the free period. Also stated in the paywall copy — the guideline
  /// requires the duration to be spelled out before the trial starts.
  static const Duration trialLength = Duration(days: 7);
}

/// What the store knows about one product, reduced to what the UI needs.
class StoreProduct {
  const StoreProduct({
    required this.id,
    required this.title,
    required this.price,
  });

  final String id;
  final String title;

  /// Already formatted in the user's currency by the store — never build a
  /// price string by hand, the store knows the locale and the tax rules.
  final String price;
}

/// One completed purchase, as far as entitlement is concerned.
class PurchaseRecord {
  const PurchaseRecord({required this.productId, required this.purchasedAt});

  final String productId;
  final DateTime? purchasedAt;
}

/// The store, behind a seam. The app talks to this; tests substitute a fake, so
/// the entitlement rules can be exercised without StoreKit or a live account.
abstract class PurchaseBackend {
  /// Whether this platform sells anything at all.
  ///
  /// Distinct from [isAvailable], which is about the store being reachable
  /// *right now*: a phone in flight mode still has a store, and must stay
  /// locked. Only a platform with no store implementation at all — the macOS
  /// build used for development — reports false here and runs wide open.
  bool get hasStore;

  /// Restored and newly completed purchases arrive here.
  Stream<List<PurchaseRecord>> get purchases;

  Future<bool> isAvailable();

  Future<List<StoreProduct>> loadProducts(Set<String> ids);

  Future<void> buy(String productId);

  /// Required by App Review for non-consumables: a user on a new device must be
  /// able to get back what they already paid for, without paying again.
  Future<void> restorePurchases();

  void dispose();
}

/// Stands in on platforms with no store — the macOS build used for development,
/// and anywhere else `in_app_purchase` has no implementation. Nothing is for
/// sale there, so the app runs with everything open rather than crashing.
class UnsupportedPurchaseBackend implements PurchaseBackend {
  @override
  bool get hasStore => false;

  @override
  Stream<List<PurchaseRecord>> get purchases => const Stream.empty();

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<List<StoreProduct>> loadProducts(Set<String> ids) async => const [];

  @override
  Future<void> buy(String productId) async {}

  @override
  Future<void> restorePurchases() async {}

  @override
  void dispose() {}
}

/// [PurchaseBackend] over the real store (StoreKit / Play Billing).
class StorePurchaseBackend implements PurchaseBackend {
  StorePurchaseBackend({InAppPurchase? store})
    : _store = store ?? InAppPurchase.instance {
    _subscription = _store.purchaseStream.listen(
      _onPurchases,
      onError: _controller.addError,
    );
  }

  final InAppPurchase _store;
  final _controller = StreamController<List<PurchaseRecord>>.broadcast();
  late final StreamSubscription<List<PurchaseDetails>> _subscription;

  @override
  bool get hasStore => true;

  @override
  Stream<List<PurchaseRecord>> get purchases => _controller.stream;

  @override
  Future<bool> isAvailable() => _store.isAvailable();

  @override
  Future<List<StoreProduct>> loadProducts(Set<String> ids) async {
    final response = await _store.queryProductDetails(ids);
    return [
      for (final product in response.productDetails)
        StoreProduct(
          id: product.id,
          title: product.title,
          price: displayPrice(
            product.price,
            product.currencyCode,
            product.rawPrice,
          ),
        ),
    ];
  }

  @override
  Future<void> buy(String productId) async {
    final response = await _store.queryProductDetails({productId});
    if (response.productDetails.isEmpty) {
      throw StateError('Product $productId is not available in the store');
    }
    // Both products are non-consumable: bought once, owned forever.
    await _store.buyNonConsumable(
      purchaseParam: PurchaseParam(
        productDetails: response.productDetails.first,
      ),
    );
  }

  @override
  Future<void> restorePurchases() => _store.restorePurchases();

  Future<void> _onPurchases(List<PurchaseDetails> details) async {
    final records = <PurchaseRecord>[];
    for (final purchase in details) {
      if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        records.add(
          PurchaseRecord(
            productId: purchase.productID,
            purchasedAt: _transactionDate(purchase),
          ),
        );
      }
      // Every purchase must be completed, including failures — an unfinished
      // transaction is replayed on every launch and blocks later purchases.
      if (purchase.pendingCompletePurchase) {
        await _store.completePurchase(purchase);
      }
    }
    if (records.isNotEmpty) _controller.add(records);
  }

  /// The store reports the transaction date as epoch milliseconds in a string;
  /// it is absent on some platforms, and the caller falls back to "now".
  DateTime? _transactionDate(PurchaseDetails purchase) {
    final raw = purchase.transactionDate;
    if (raw == null) return null;
    final ms = int.tryParse(raw);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  @override
  void dispose() {
    _subscription.cancel();
    _controller.close();
  }
}

/// Dollars always read as "$11.99". The store formats by the phone's region,
/// so an English screen on a Ukrainian iPhone showed "11,99 USD".
@visibleForTesting
String displayPrice(String storePrice, String currencyCode, double rawPrice) =>
    currencyCode == 'USD' ? '\$${rawPrice.toStringAsFixed(2)}' : storePrice;
