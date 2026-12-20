import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/settings_service.dart';
import '../models/exercise.dart';
import '../models/instrument.dart';

/// Top-level app state: is onboarding done, and which instrument is tracked.
/// Decides whether the root shows onboarding, the home shell, or an error retry.
class AppViewModel extends ChangeNotifier {
  AppViewModel(this._settings) {
    unawaited(load());
  }

  final SettingsService _settings;

  bool _loading = true;
  Object? _error;
  bool _onboarded = false;
  InstrumentFilter _filter = InstrumentFilter.bass;
  int _years = 0;
  String? _goalId;

  bool get loading => _loading;
  Object? get error => _error;
  bool get onboarded => _onboarded;
  InstrumentFilter get filter => _filter;

  /// Years of experience the user reported (0 until onboarded).
  int get years => _years;

  /// The roadmap goal the user chose during onboarding (null until set).
  String? get goalId => _goalId;

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _onboarded = await _settings.isOnboarded();
      _filter = await _settings.instrumentFilter();
      _years = await _settings.experienceYears();
      _goalId = await _settings.goalId();
      // The user's own exercises join the catalogue before any screen is
      // drawn. They used to be read only when Settings was opened: until then
      // the plan showed them as "Removed exercise" and the picker did not
      // offer them (tester, 19.12).
      final own = await _settings.customExercises();
      final retired = await _settings.retiredExercises();
      setCustomExercises(own);
      setRetiredExercises(retired);
    } catch (error) {
      // Never strand the user on an infinite spinner: surface the error so the
      // root can offer Retry instead of hanging forever.
      _error = error;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> completeOnboarding(
    InstrumentFilter filter, {
    required int years,
    required String goalId,
    required int dailyGoalSeconds,
  }) async {
    await _settings.completeOnboarding(
      filter,
      years: years,
      goalId: goalId,
      dailyGoalSeconds: dailyGoalSeconds,
    );
    _filter = filter;
    _years = years;
    _goalId = goalId;
    _onboarded = true;
    notifyListeners();
  }
}
