import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/analytics.dart';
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
  AccessViewModel(this._backend, this._settings, {DateTime Function()? now})
    : _now = now ?? DateTime.now {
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
  bool _offerDismissed = false;
  DateTime? _highWater;
  List<StoreProduct> _products = const [];

  /// Product ids delivered while a launch-time restore is in flight.
  Set<String>? _restoreSeen;

  /// Purchases delivered while a Restore tap is in flight, and what to say
  /// when the store found nothing: a silent Restore looks broken.
  int _restoreHits = 0;
  bool _restoring = false;
  String? _restoreNote;
  String? get restoreNote => _restoreNote;

  bool get loading => _loading;

  /// A purchase or restore is in flight; the buttons should be inert.
  bool get busy => _busy;
  Object? get error => _error;

  /// Bought outright — permanent.
  bool get unlocked => _unlocked;
  bool get trialStarted => _trialStartedAt != null;

  /// The free-period offer was put aside; the app opens on the timer instead.
  bool get offerDismissed => _offerDismissed;
  List<StoreProduct> get products => _products;

  /// The clock, but never allowed to run backwards.
  ///
  /// Setting the device clock back is the standard way to keep a local trial
  /// alive forever. Measuring against the latest time ever seen makes that
  /// pointless: the past cannot buy more days.
  DateTime _clock() {
    final now = _now();
    final high = _highWater;
    if (high == null || now.isAfter(high)) {
      // Only persist real forward movement; a minute of granularity keeps this
      // from writing to disk on every rebuild.
      if (high == null || now.difference(high) > const Duration(minutes: 1)) {
        _highWater = now;
        unawaited(_settings.rememberSeen(now));
      }
      return now;
    }
    return high;
  }

  /// Whole days left in the free period, floored at zero and capped at the
  /// period's own length — a clock that jumped cannot mint extra days.
  int get trialDaysLeft {
    final startedAt = _trialStartedAt;
    if (startedAt == null) return 0;
    var left = Products.trialLength - _clock().difference(startedAt);
    if (left.isNegative) return 0;
    if (left > Products.trialLength) left = Products.trialLength;
    return left.inDays + (left.inHours % 24 > 0 ? 1 : 0);
  }

  /// Exact time left in the free period, for the notice that shows hours.
  Duration get trialTimeLeft {
    final startedAt = _trialStartedAt;
    if (startedAt == null) return Duration.zero;
    var left = Products.trialLength - _clock().difference(startedAt);
    if (left.isNegative) return Duration.zero;
    if (left > Products.trialLength) left = Products.trialLength;
    return left;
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
      _offerDismissed = await _settings.trialOfferDismissed();
      _highWater = await _settings.lastSeenAt();
      // Show whatever is already known before the store answers, so a paid user
      // never blinks past a locked screen on a slow network.
      notifyListeners();

      _purchases ??= _backend.purchases.listen(
        _apply,
        onError: (Object e) {
          _error = e;
          notifyListeners();
        },
      );

      if (await _backend.isAvailable()) {
        _products = await _backend.loadProducts(Products.all);
        // Ask the store what this account already owns: a reinstall must not
        // restart the free period, and a paid user must not pay twice.
        _restoreSeen = <String>{};
        await _backend.restorePurchases();
        // The store answers in one batch; let it land before reading it.
        await Future<void>.delayed(Duration.zero);
        await _revokeIfRefunded(_restoreSeen!);
      }
    } catch (error) {
      _error = error;
    } finally {
      _restoreSeen = null;
      _loading = false;
      notifyListeners();
    }
  }

  /// The trial may only start once the price it leads to is on screen
  /// (guideline 3.1.1). The debug build with no products starts it locally, so
  /// there is no price to wait for.
  bool get canStartTrial =>
      unlockPrice != null || (kDebugMode && _products.isEmpty);

  Future<void> dismissOffer() async {
    _offerDismissed = true;
    notifyListeners();
    await _settings.setTrialOfferDismissed();
  }

  /// Starts the free period by "buying" the zero-priced trial product.
  ///
  /// In a debug build with no product on offer — the app launched on a
  /// simulator straight from the command line, where no StoreKit configuration
  /// is attached — the period is started locally instead. Without this the
  /// paywall is a dead end during development. Release builds always have real
  /// products, so this branch cannot let a shipped app give itself access.
  Future<void> startTrial() => _run('trial', () async {
    if (kDebugMode && _products.isEmpty) {
      await _settings.rememberTrialStart(_now());
      _trialStartedAt = await _settings.trialStartedAt();
      return;
    }
    await _backend.buy(Products.trial);
  });

  Future<void> unlock() => _run('unlock', () => _backend.buy(Products.unlock));

  Future<void> restore() => _run('restore', () async {
    _restoreNote = null;
    _restoreHits = 0;
    _restoring = true;
    try {
      await _backend.restorePurchases();
      // The store answers on the purchase stream; give it a moment to land.
      for (var i = 0; i < 30 && _restoreHits == 0; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    } finally {
      _restoring = false;
    }
    if (_restoreHits == 0 && !_unlocked) {
      _restoreNote = 'No purchase found for this Apple ID';
    }
  });

  Future<void> _run(String what, Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    _error = null;
    notifyListeners();
    Analytics.track(
      what == 'restore' ? 'purchase_restore_tapped' : 'purchase_started',
      {'product': what, 'price': unlockPrice},
    );
    try {
      await action();
    } catch (error) {
      _error = error;
      Analytics.track('purchase_failed', {'product': what});
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// A refunded unlock drops out of what the store reports as owned. Access is
  /// only taken back when the store demonstrably answered (it delivered the
  /// account's other purchase in the same batch) and the unlock was not in it:
  /// silence, an error or no network never locks out someone who paid.
  Future<void> _revokeIfRefunded(Set<String> seen) async {
    if (!_unlocked || seen.isEmpty || seen.contains(Products.unlock)) return;
    _unlocked = false;
    await _settings.setUnlocked(false);
  }

  Future<void> _apply(List<PurchaseRecord> records) async {
    _restoreSeen?.addAll(records.map((r) => r.productId));
    if (_restoring) _restoreHits += records.length;
    // Only purchases the user just made: the silent restore on every launch
    // runs with _restoreSeen set and must not count as a sale.
    if (_busy && _restoreSeen == null) {
      for (final r in records) {
        Analytics.track(
          r.productId == Products.unlock
              ? 'purchase_completed'
              : 'trial_started',
          {'product': r.productId, 'price': unlockPrice},
        );
      }
    }
    for (final record in records) {
      if (record.productId == Products.unlock) {
        _unlocked = true;
        await _settings.setUnlocked(true);
      } else if (record.productId == Products.trial) {
        final startedAt = record.purchasedAt ?? _clock();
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
