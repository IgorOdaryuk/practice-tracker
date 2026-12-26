import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/practice_repository.dart';
import '../data/settings_service.dart';

/// Habit-tracking state: the daily goal, the current and longest streaks, and
/// per-day practice totals that drive the month calendar.
///
/// A day "counts" toward a streak when its total practice meets the daily goal
/// (or, if the goal is somehow 0, when any practice happened). All date math
/// steps through the `DateTime(y, m, d + n)` constructor rather than adding
/// `Duration`s, so it stays anchored to local midnight across DST shifts.
class StreakViewModel extends ChangeNotifier {
  StreakViewModel(this._repository, this._settings, {DateTime Function()? now})
    : _now = now ?? DateTime.now {
    unawaited(load());
  }

  final PracticeRepository _repository;
  final SettingsService _settings;
  final DateTime Function() _now;

  bool _loading = false;
  Object? _error;
  int _goalSeconds = SettingsService.defaultDailyGoalSeconds;
  List<(DateTime, int)> _goalHistory = const [];

  /// The goal that was set on [day]: past days keep the goal they had.
  int _goalOn(DateTime day) {
    var goal = _goalSeconds;
    for (final e in _goalHistory.reversed) {
      if (!e.$1.isAfter(day)) return e.$2;
      goal = e.$2;
    }
    return _goalHistory.isEmpty ? _goalSeconds : goal;
  }

  Map<DateTime, int> _byDay = const {};
  int _currentStreak = 0;
  int _longestStreak = 0;

  bool get loading => _loading;
  Object? get error => _error;

  int get goalSeconds => _goalSeconds;
  int get goalMinutes => (_goalSeconds / 60).round();
  int get currentStreak => _currentStreak;
  int get longestStreak => _longestStreak;

  /// Seconds practiced today (local calendar day).
  int get todaySeconds => _byDay[_today] ?? 0;

  /// The first day with any practice logged, or null before the first session.
  DateTime? get firstPracticeDay {
    final played = _byDay.entries.where((e) => e.value > 0).map((e) => e.key);
    if (played.isEmpty) return null;
    return played.reduce((a, b) => a.isBefore(b) ? a : b);
  }

  /// Today's progress toward the goal, clamped to [0, 1].
  double get todayProgress {
    if (_goalSeconds <= 0) return todaySeconds > 0 ? 1 : 0;
    return (todaySeconds / _goalSeconds).clamp(0.0, 1.0);
  }

  bool get goalMetToday => _met(_today);

  /// Local midnight for the given instant.
  static DateTime _midnight(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Local midnight [n] days from [d]; via the constructor so it normalizes
  /// (month/year rollover) and never drifts off midnight on DST days.
  static DateTime _addDays(DateTime d, int n) =>
      DateTime(d.year, d.month, d.day + n);

  DateTime get _today => _midnight(_now());

  /// Seconds practiced on [day] (any instant within it).
  int secondsOn(DateTime day) => _byDay[_midnight(day)] ?? 0;

  /// A day's progress toward the goal, clamped to [0, 1].
  double progressOn(DateTime day) {
    if (_goalSeconds <= 0) return secondsOn(day) > 0 ? 1 : 0;
    return (secondsOn(day) / _goalSeconds).clamp(0.0, 1.0);
  }

  /// Today, at local midnight — the anchor the calendar highlights.
  DateTime get today => _today;

  bool _met(DateTime day) {
    final secs = _byDay[_midnight(day)] ?? 0;
    final goal = _goalOn(_midnight(day));
    return goal > 0 ? secs >= goal : secs > 0;
  }

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _goalSeconds = await _settings.dailyGoalSeconds();
      _goalHistory = await _settings.goalHistory();
      final sessions = await _repository.getSessions();
      final byDay = <DateTime, int>{};
      for (final session in sessions) {
        final day = _midnight(session.startedAt);
        byDay[day] = (byDay[day] ?? 0) + session.durationSeconds;
      }
      _byDay = byDay;
      _recompute();
    } catch (error) {
      _error = error;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Persists a new goal (clamped to 1–600 min) and recomputes immediately.
  Future<void> setGoalMinutes(int minutes) async {
    final seconds = minutes.clamp(1, 600) * 60;
    if (_goalHistory.isEmpty) _goalHistory = [(DateTime(1970), _goalSeconds)];
    _goalHistory = [
      ..._goalHistory.where((e) => e.$1 != _today),
      (_today, seconds),
    ];
    _goalSeconds = seconds;
    _recompute();
    notifyListeners();
    await _settings.setDailyGoalSeconds(seconds, from: _today);
  }

  void _recompute() {
    _currentStreak = _computeCurrentStreak();
    _longestStreak = _computeLongestStreak();
  }

  /// Consecutive met days ending at today — or yesterday, if today's goal
  /// isn't met yet. An in-progress day therefore never *breaks* the streak; it
  /// just hasn't extended it. The streak is 0 only once yesterday lapses too.
  int _computeCurrentStreak() {
    var cursor = _today;
    if (!_met(cursor)) cursor = _addDays(cursor, -1);
    var streak = 0;
    while (_met(cursor)) {
      streak++;
      cursor = _addDays(cursor, -1);
    }
    return streak;
  }

  /// Longest run of consecutive met days anywhere in history.
  int _computeLongestStreak() {
    final metDays = _byDay.keys.where(_met).toList()..sort();
    if (metDays.isEmpty) return 0;
    var best = 1;
    var run = 1;
    for (var i = 1; i < metDays.length; i++) {
      final consecutive = _addDays(metDays[i - 1], 1) == metDays[i];
      run = consecutive ? run + 1 : 1;
      if (run > best) best = run;
    }
    return best;
  }
}
