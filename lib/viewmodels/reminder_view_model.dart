import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/practice_repository.dart';
import '../data/reminder_plan.dart';
import '../data/reminder_service.dart';
import '../data/settings_service.dart';

/// The daily nudge: on or off, and at what time.
class ReminderViewModel extends ChangeNotifier {
  ReminderViewModel(
    this._scheduler,
    this._settings,
    this._repository, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    _ready = load();
    unawaited(_ready);
  }

  final ReminderScheduler _scheduler;
  final SettingsService _settings;
  final PracticeRepository _repository;
  final DateTime Function() _now;

  bool _enabled = false;
  int _minuteOfDay = 19 * 60;
  bool _busy = false;
  bool _permissionRefused = false;
  bool _disposed = false;

  /// The initial read of the stored settings.
  ///
  /// Every mutation waits on it first. Without that, a user who reaches the
  /// switch before the read lands has their change quietly undone the moment it
  /// arrives — the load writes the old value back over the new one, and the
  /// screen snaps back on its own.
  late final Future<void> _ready;

  /// Exposed so a test can wait for the first read rather than guessing at how
  /// many microtasks it takes.
  Future<void> get ready => _ready;

  bool get enabled => _enabled;
  int get hour => _minuteOfDay ~/ 60;
  int get minute => _minuteOfDay % 60;
  bool get busy => _busy;

  /// Set when the system said no. The switch has to go back to off, or it sits
  /// there promising something the OS will never deliver.
  bool get permissionRefused => _permissionRefused;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    final enabled = await _settings.reminderEnabled();
    final at = await _settings.reminderMinuteOfDay();
    if (_disposed) return;
    _enabled = enabled;
    _minuteOfDay = at;
    _notify();
    // Rebook on every launch. The horizon is finite by design, and this is also
    // where a day whose goal is already met drops out.
    if (_enabled) await _reschedule();
  }

  Future<void> setEnabled(bool value) async {
    await _ready;
    if (_busy) return;
    _busy = true;
    _permissionRefused = false;
    _notify();
    try {
      if (value) {
        // Asked here rather than at first launch: an app that demands
        // notifications before it has shown why gets a permanent no.
        final granted = await _scheduler.requestPermission();
        if (!granted) {
          _permissionRefused = true;
          _enabled = false;
          return;
        }
      }
      _enabled = value;
      await _settings.setReminder(enabled: value);
      if (value) {
        await _reschedule();
      } else {
        await _scheduler.cancelAll();
      }
    } finally {
      _busy = false;
      _notify();
    }
  }

  Future<void> setTime({required int hour, required int minute}) async {
    await _ready;
    _minuteOfDay = hour * 60 + minute;
    _notify();
    await _settings.setReminder(enabled: _enabled, minuteOfDay: _minuteOfDay);
    if (_enabled) await _reschedule();
  }

  /// Rebooks the whole horizon, skipping today when the goal is already met.
  Future<void> _reschedule() async {
    final now = _now();
    final times = ReminderPlan.occurrences(
      now: now,
      hour: hour,
      minute: minute,
      goalMetToday: await _goalMetToday(now),
    );
    await _scheduler.schedule(
      times,
      body: 'A few minutes counts. Start the timer and play.',
    );
  }

  Future<bool> _goalMetToday(DateTime now) async {
    final midnight = DateTime(now.year, now.month, now.day);
    final goal = await _settings.dailyGoalSeconds();
    final today = await _repository.getSessionsSince(midnight);
    final seconds = today.fold<int>(0, (sum, s) => sum + s.durationSeconds);
    return seconds >= goal;
  }

  /// Called after a session is saved, so the evening reminder disappears once
  /// the day is done rather than arriving to congratulate nobody.
  Future<void> refresh() async {
    if (_enabled) await _reschedule();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
