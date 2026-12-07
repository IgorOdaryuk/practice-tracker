import 'package:flutter/foundation.dart';

import '../data/practice_repository.dart';
import '../data/settings_service.dart';
import '../models/day_plan.dart';

/// Today's plan, and how much of it has actually been played.
///
/// The budget is the daily goal the user already committed to. Using that same
/// number as the ceiling is the whole idea: you cannot plan a day you have not
/// got time for, so the plan can never be the thing that makes you feel behind.
class PlanViewModel extends ChangeNotifier {
  PlanViewModel(this._repository, this._settings, {DateTime Function()? now})
    : _now = now ?? DateTime.now {
    _ready = load();
  }

  final PracticeRepository _repository;
  final SettingsService _settings;
  final DateTime Function() _now;

  DayPlan _plan = DayPlan.empty(DateTime(2000));
  int _budgetMinutes = SettingsService.defaultDailyGoalSeconds ~/ 60;
  Map<String, int> _doneSeconds = const {};
  bool _disposed = false;
  late final Future<void> _ready;

  /// Bumped by every change to the plan. A read that started before a change
  /// lands after it with the old plan, and used to put it back on screen:
  /// a tester added exercises that only showed after restarting (07.12).
  int _edits = 0;

  Future<void> get ready => _ready;

  DayPlan get plan => _plan;
  int get budgetMinutes => _budgetMinutes;
  int get plannedMinutes => _plan.plannedMinutes;
  int get remainingMinutes => _plan.remaining(_budgetMinutes);
  bool get isEmpty => _plan.isEmpty;

  /// Minutes already played today against one planned exercise, capped at what
  /// was planned — a line cannot be more than finished.
  int doneMinutesFor(PlanItem item) {
    final done = (_doneSeconds[item.exerciseId] ?? 0) ~/ 60;
    return done > item.minutes ? item.minutes : done;
  }

  bool isDone(PlanItem item) => doneMinutesFor(item) >= item.minutes;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    final today = _now();
    final edits = _edits;
    final stored = await _settings.dayPlan();
    final goalSeconds = await _settings.dailyGoalSeconds();
    final done = await _todaySeconds(today);
    if (_disposed) return;
    final staleRead = edits != _edits;

    // Yesterday's plan does not carry over. Today starts empty rather than
    // inheriting intentions that already went unmet once.
    if (!staleRead) {
      _plan = (stored == null || stored.isStale(today))
          ? DayPlan.empty(today)
          : stored;
    }
    _budgetMinutes = goalSeconds ~/ 60;
    _doneSeconds = done;
    _notify();
  }

  Future<Map<String, int>> _todaySeconds(DateTime now) async {
    final midnight = DateTime(now.year, now.month, now.day);
    final sessions = await _repository.getSessionsSince(midnight);
    final totals = <String, int>{};
    for (final session in sessions) {
      totals[session.exerciseId] =
          (totals[session.exerciseId] ?? 0) + session.durationSeconds;
    }
    return totals;
  }

  /// Returns false when it will not fit in what is left of the day.
  Future<bool> add(String exerciseId, int minutes) async {
    await _ready;
    await refreshIfNewDay();
    final next = _plan.add(
      exerciseId: exerciseId,
      minutes: minutes,
      budgetMinutes: _budgetMinutes,
    );
    if (next == null) return false;
    _plan = next;
    _edits++;
    _notify();
    await _settings.setDayPlan(next);
    return true;
  }

  /// Changes one line's exercise and length. False when it does not fit.
  Future<bool> replaceAt(int index, String exerciseId, int minutes) async {
    await _ready;
    await refreshIfNewDay();
    final next = _plan.replaceAt(
      index,
      exerciseId: exerciseId,
      minutes: minutes,
      budgetMinutes: _budgetMinutes,
    );
    if (next == null) return false;
    _plan = next;
    _edits++;
    _notify();
    await _settings.setDayPlan(next);
    return true;
  }

  Future<void> removeAt(int index) async {
    await _ready;
    await refreshIfNewDay();
    final next = _plan.removeAt(index);
    if (identical(next, _plan)) return;
    _plan = next;
    _edits++;
    _notify();
    await _settings.setDayPlan(next);
  }

  /// Takes a removed exercise off today's plan: a line for something that no
  /// longer exists can't be started, and showed up as a raw id (tester, 05.12).
  Future<void> dropExercise(String exerciseId) async {
    await _ready;
    await refreshIfNewDay();
    final kept = [
      for (final item in _plan.items)
        if (item.exerciseId != exerciseId) item,
    ];
    if (kept.length == _plan.items.length) return;
    _plan = DayPlan(date: _plan.date, items: kept);
    _edits++;
    _notify();
    await _settings.setDayPlan(_plan);
  }

  Future<void> clear() async {
    await _ready;
    await refreshIfNewDay();
    _plan = DayPlan.empty(_now());
    _edits++;
    _notify();
    await _settings.setDayPlan(_plan);
  }

  /// Called after a session is saved, and when the goal changes: both move the
  /// numbers this screen shows.
  Future<void> refresh() => load();

  /// Reloads when the clock has passed midnight since the plan was read. The
  /// app left open overnight kept yesterday's plan and minutes: a tester added
  /// exercises at 00:05 and they showed as done before she played a note.
  Future<void> refreshIfNewDay() async {
    if (_plan.isStale(_now())) await load();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
