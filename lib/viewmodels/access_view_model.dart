import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/purchase_service.dart';
import '../data/settings_service.dart';

/// Who can see what.
///
/// The timer is free forever — practising is never behind a wall, so the habit
/// the app is trying to build cannot be interrupted by a payment screen. What
/// the purchase buys is the *view* of the progress: report, calendar, streak,
/// history and the roadmap. During the free period all of it is open, so by the
/// time the wall appears there are already two weeks of the user's own work
/// behind it.
class AccessViewModel extends ChangeNotifier {
  AccessViewModel(
    this._backend,
    this._settings, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    unawaited(load());
  }

  final PurchaseBackend _backend;
  final SettingsService _settings;
  final DateTime Function() _now;

  StreamSubscription<List<PurchaseRecord>>? _purchases;

  bool _loading = true;
  bool _busy = false;
  Object? _error;
  bool _unlocked = false;
  DateTime? _trialStartedAt;
  List<StoreProduct> _products = const [];

  bool get loading => _loading;

  /// A purchase or restore is in flight; the buttons should be inert.
  bool get busy => _busy;
  Object? get error => _error;

  /// Bought outright — permanent.
  bool get unlocked => _unlocked;
  bool get trialStarted => _trialStartedAt != null;
  List<StoreProduct> get products => _products;

  /// Whole days left in the free period, floored at zero.
  int get trialDaysLeft {
    final startedAt = _trialStartedAt;
    if (startedAt == null) return 0;
    final left = Products.trialLength - _now().difference(startedAt);
    return left.isNegative ? 0 : left.inDays + (left.inHours % 24 > 0 ? 1 : 0);
  }

  bool get trialActive => !_unlocked && trialStarted && trialDaysLeft > 0;

  /// False on platforms with nothing to sell — the desktop dev build.
  bool get hasStore => _backend.hasStore;

  /// The single question the UI asks: may this person see their progress?
  ///
  /// Where there is no store to buy from — the desktop build used while
  /// developing — nothing is for sale, so nothing is withheld.
  bool get hasAccess => !_backend.hasStore || _unlocked || trialActive;

  /// Price to show on the paywall, straight from the store (localised), or null
  /// while the store has not answered yet.
  String? get unlockPrice {
    for (final product in _products) {
      if (product.id == Products.unlock) return product.price;
    }
    return null;
  }

  Future<void> load() async {
    _loading = true;
    notifyListeners();
    try {
      _unlocked = await _settings.isUnlocked();
      _trialStartedAt = await _settings.trialStartedAt();
      // Show whatever is already known before the store answers, so a paid user
      // never blinks past a locked screen on a slow network.
      notifyListeners();

      _purchases ??= _backend.purchases.listen(_apply, onError: (Object e) {
        _error = e;
        notifyListeners();
      });

      if (await _backend.isAvailable()) {
        _products = await _backend.loadProducts(Products.all);
        // Ask the store what this account already owns: a reinstall must not
        // restart the free period, and a paid user must not pay twice.
        await _backend.restorePurchases();
      }
    } catch (error) {
      _error = error;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Starts the free period by "buying" the zero-priced trial product.
  ///
  /// In a debug build with no product on offer — the app launched on a
  /// simulator straight from the command line, where no StoreKit configuration
  /// is attached — the period is started locally instead. Without this the
  /// paywall is a dead end during development. Release builds always have real
  /// products, so this branch cannot let a shipped app give itself access.
  Future<void> startTrial() => _run(() async {
        if (kDebugMode && _products.isEmpty) {
          await _settings.rememberTrialStart(_now());
          _trialStartedAt = await _settings.trialStartedAt();
          return;
        }
        await _backend.buy(Products.trial);
      });

  Future<void> unlock() => _run(() => _backend.buy(Products.unlock));

  Future<void> restore() => _run(_backend.restorePurchases);

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await action();
    } catch (error) {
      _error = error;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> _apply(List<PurchaseRecord> records) async {
    for (final record in records) {
      if (record.productId == Products.unlock) {
        _unlocked = true;
        await _settings.setUnlocked(true);
      } else if (record.productId == Products.trial) {
        final startedAt = record.purchasedAt ?? _now();
        await _settings.rememberTrialStart(startedAt);
        _trialStartedAt = await _settings.trialStartedAt();
      }
    }
    _busy = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _purchases?.cancel();
    super.dispose();
  }
}
