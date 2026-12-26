import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/day_plan.dart';
import '../models/exercise.dart';
import '../models/instrument.dart';

/// A practice session that was in progress when the app was last closed, so it
/// can be recovered instead of silently lost.
class SessionDraft {
  const SessionDraft({
    required this.exerciseId,
    required this.startedAt,
    required this.elapsedSeconds,
  });

  final String exerciseId;
  final DateTime startedAt;
  final int elapsedSeconds;
}

/// The part of the settings that belongs in a backup: the answers the user gave.
///
/// What they *own* is deliberately absent. The entitlement flag and the trial
/// clock are mirrors of the store receipt, and a backup file is made to be
/// copied around — carrying them would turn one purchase into a licence that
/// anyone could pass on, and would let a lapsed trial be reset from an old file.
/// Access is restored the supported way, with the Restore purchases button.
class SettingsSnapshot {
  const SettingsSnapshot({
    required this.filter,
    required this.dailyGoalSeconds,
    required this.experienceYears,
    required this.goalId,
  });

  final InstrumentFilter filter;
  final int dailyGoalSeconds;
  final int experienceYears;
  final String? goalId;
}

/// Small persisted-preferences wrapper (onboarding flag, chosen instrument, the
/// daily practice goal, and the in-progress session draft used for crash/kill
/// recovery).
class SettingsService {
  static const String _kOnboarded = 'onboarding_complete';
  static const String _kFilter = 'instrument_filter';
  static const String _kDailyGoal = 'daily_goal_seconds';
  static const String _kGoalHistory = 'daily_goal_history';
  static const String _kYears = 'experience_years';
  static const String _kGoalId = 'roadmap_goal_id';
  static const String _kDraftExercise = 'draft_exercise_id';
  static const String _kDraftStartedAt = 'draft_started_at';
  static const String _kDraftElapsed = 'draft_elapsed_seconds';
  static const String _kUnlocked = 'entitlement_unlocked';
  static const String _kTrialStartedAt = 'trial_started_at';
  static const String _kLastSeenAt = 'last_seen_at';
  static const String _kOfferDismissed = 'trial_offer_dismissed';
  static const String _kCustomExercises = 'custom_exercises';
  static const String _kRetiredExercises = 'retired_exercises';
  static const String _kDayPlan = 'day_plan';
  static const String _kReminderOn = 'reminder_enabled';
  static const String _kReminderAt = 'reminder_minute_of_day';
  static const String _kMetronomeBpm = 'metronome_bpm';
  static const String _kMetronomeBeats = 'metronome_beats_per_bar';
  static const String _kDoneStages = 'roadmap_done_stages';

  /// Default daily goal: 20 minutes — a realistic, keepable habit target.
  static const int defaultDailyGoalSeconds = 20 * 60;

  /// The daily goals offered after onboarding (Settings and the streak card),
  /// one list so a goal picked in one place is always selectable in the other.
  static const List<int> dailyGoalChoicesMinutes = [10, 15, 20, 30, 45, 60, 90];

  Future<bool> isOnboarded() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kOnboarded) ?? false;
  }

  Future<InstrumentFilter> instrumentFilter() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_kFilter);
    return name == null
        ? InstrumentFilter.bass
        : InstrumentFilter.fromName(name);
  }

  /// Years of experience (0 until answered).
  Future<int> experienceYears() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_kYears) ?? 0;
  }

  /// Chosen roadmap goal id, or null until answered.
  Future<String?> goalId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kGoalId);
  }

  Future<void> completeOnboarding(
    InstrumentFilter filter, {
    int? years,
    String? goalId,
    int? dailyGoalSeconds,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    // Write every answer *first*, then flip the completion flag last. If a write
    // fails we simply re-run onboarding; flipping the flag first could leave us
    // "onboarded" with missing answers.
    await prefs.setString(_kFilter, filter.name);
    if (years != null) await prefs.setInt(_kYears, years);
    if (goalId != null) await prefs.setString(_kGoalId, goalId);
    if (dailyGoalSeconds != null) {
      await prefs.setInt(_kDailyGoal, dailyGoalSeconds);
    }
    await prefs.setBool(_kOnboarded, true);
  }

  // --- Daily practice goal (drives streaks) ---

  /// The user's daily target in seconds; [defaultDailyGoalSeconds] until set.
  Future<int> dailyGoalSeconds() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_kDailyGoal) ?? defaultDailyGoalSeconds;
  }

  /// Saves the goal. With [from] (a local midnight) the change is also
  /// written to the goal history, so days before it keep the goal they had:
  /// raising the goal must not wipe out a streak already earned.
  Future<void> setDailyGoalSeconds(int seconds, {DateTime? from}) async {
    final prefs = await SharedPreferences.getInstance();
    if (from != null) {
      final old = prefs.getInt(_kDailyGoal) ?? defaultDailyGoalSeconds;
      final history = await goalHistory();
      if (history.isEmpty) history.add((DateTime(1970), old));
      history.removeWhere((e) => e.$1 == from);
      history.add((from, seconds));
      await prefs.setString(
        _kGoalHistory,
        jsonEncode([
          for (final e in history) [e.$1.millisecondsSinceEpoch, e.$2],
        ]),
      );
    }
    await prefs.setInt(_kDailyGoal, seconds);
  }

  /// Goal changes as (first day, seconds), oldest first; empty if never changed.
  Future<List<(DateTime, int)>> goalHistory() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final raw = jsonDecode(prefs.getString(_kGoalHistory) ?? '[]') as List;
      final out = [
        for (final e in raw)
          (
            DateTime.fromMillisecondsSinceEpoch((e as List)[0] as int),
            e[1] as int,
          ),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      return out;
    } catch (_) {
      return [];
    }
  }

  // --- The user's own exercises ---

  /// Stored as JSON rather than as separate keys: the list is small, it is only
  /// ever read and written whole, and one blob keeps a half-written edit from
  /// leaving an exercise with a name but no instrument.
  Future<List<Exercise>> customExercises() => _readExercises(_kCustomExercises);

  /// Removed ones, kept for their names on old sessions.
  Future<List<Exercise>> retiredExercises() =>
      _readExercises(_kRetiredExercises);

  Future<void> setRetiredExercises(List<Exercise> exercises) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kRetiredExercises,
      jsonEncode([for (final e in exercises) writeCustomExercise(e)]),
    );
  }

  Future<List<Exercise>> _readExercises(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [for (final entry in decoded) ?readCustomExercise(entry)];
    } on FormatException {
      // Corrupt beats crashing on every launch: the built-in exercises still
      // work, and the user can add theirs again.
      return const [];
    }
  }

  Future<void> setCustomExercises(List<Exercise> exercises) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kCustomExercises,
      jsonEncode([for (final e in exercises) writeCustomExercise(e)]),
    );
  }

  // --- Roadmap progress ---
  //
  // The path is built from the goal and years every time it is shown; what the
  // user has ticked off is the only thing that needs remembering. Stage ids are
  // stable catalogue keys, so a set of them survives the roadmap being rebuilt.

  Future<Set<String>> doneStages() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kDoneStages);
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const {};
      return {
        for (final id in decoded)
          if (id is String) id,
      };
    } on FormatException {
      return const {};
    }
  }

  Future<void> setDoneStages(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kDoneStages, jsonEncode(ids.toList()..sort()));
  }

  // --- Today's plan ---

  /// The plan as stored, whichever day it was for. Callers decide whether it is
  /// still today's — see [DayPlan.isStale].
  Future<DayPlan?> dayPlan() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kDayPlan);
    if (raw == null || raw.isEmpty) return null;
    try {
      return DayPlan.fromMap(jsonDecode(raw));
    } on FormatException {
      return null;
    }
  }

  Future<void> setDayPlan(DayPlan plan) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kDayPlan, jsonEncode(plan.toMap()));
  }

  // --- Daily reminder ---

  Future<bool> reminderEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kReminderOn) ?? false;
  }

  /// Minutes past midnight, local time. Default 19:00 — after work, before the
  /// evening is gone.
  Future<int> reminderMinuteOfDay() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_kReminderAt) ?? 19 * 60;
  }

  Future<void> setReminder({required bool enabled, int? minuteOfDay}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kReminderOn, enabled);
    if (minuteOfDay != null) await prefs.setInt(_kReminderAt, minuteOfDay);
  }

  // --- Metronome ---
  //
  // Remembered so the click comes back at the tempo it was left at. Setting a
  // tempo is the one bit of fiddling a metronome demands, and doing it again on
  // every launch is exactly the annoyance that keeps people reaching for a
  // hardware one instead.

  Future<int> metronomeBpm() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_kMetronomeBpm) ?? 90;
  }

  Future<void> setMetronomeBpm(int bpm) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kMetronomeBpm, bpm);
  }

  Future<int> metronomeBeatsPerBar() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_kMetronomeBeats) ?? 4;
  }

  Future<void> setMetronomeBeatsPerBar(int beats) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kMetronomeBeats, beats);
  }

  // --- Backup ---

  /// Everything a backup should carry, read in one go.
  Future<SettingsSnapshot> snapshot() async {
    return SettingsSnapshot(
      filter: await instrumentFilter(),
      dailyGoalSeconds: await dailyGoalSeconds(),
      experienceYears: await experienceYears(),
      goalId: await goalId(),
    );
  }

  /// Writes back the answers found in a backup. Every field is optional: a file
  /// written by an older version simply leaves what it doesn't know alone.
  ///
  /// The onboarding flag is not touched. Restoring is reachable only from inside
  /// the app, which means onboarding is already done, and flipping it here would
  /// be the one write that could strand a user on a screen they can't leave.
  Future<void> restoreSettings({
    InstrumentFilter? filter,
    int? dailyGoalSeconds,
    int? experienceYears,
    String? goalId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (filter != null) await prefs.setString(_kFilter, filter.name);
    if (dailyGoalSeconds != null) {
      await prefs.setInt(_kDailyGoal, dailyGoalSeconds);
      // A restored goal comes without its history: one goal for every day.
      await prefs.remove(_kGoalHistory);
    }
    if (experienceYears != null) await prefs.setInt(_kYears, experienceYears);
    if (goalId != null) await prefs.setString(_kGoalId, goalId);
  }

  // --- In-progress session draft (crash/kill recovery) ---

  Future<void> saveSessionDraft(SessionDraft draft) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kDraftExercise, draft.exerciseId);
    await prefs.setInt(
      _kDraftStartedAt,
      draft.startedAt.millisecondsSinceEpoch,
    );
    await prefs.setInt(_kDraftElapsed, draft.elapsedSeconds);
  }

  Future<SessionDraft?> readSessionDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final exerciseId = prefs.getString(_kDraftExercise);
    final startedAtMs = prefs.getInt(_kDraftStartedAt);
    if (exerciseId == null || startedAtMs == null) return null;
    return SessionDraft(
      exerciseId: exerciseId,
      startedAt: DateTime.fromMillisecondsSinceEpoch(startedAtMs),
      elapsedSeconds: prefs.getInt(_kDraftElapsed) ?? 0,
    );
  }

  Future<void> clearSessionDraft() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kDraftExercise);
    await prefs.remove(_kDraftStartedAt);
    await prefs.remove(_kDraftElapsed);
  }

  // --- Entitlement cache (source of truth is the store, this is the mirror) ---
  //
  // The store is asked on every launch, but it needs the network and a moment
  // to answer. Mirroring the answer here means a user who already paid never
  // sees their own progress locked while the app is still talking to the store.

  Future<bool> isUnlocked() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kUnlocked) ?? false;
  }

  Future<void> setUnlocked(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kUnlocked, value);
  }

  /// When the free period began, or null if it never did.
  Future<DateTime?> trialStartedAt() async {
    final prefs = await SharedPreferences.getInstance();
    final ms = prefs.getInt(_kTrialStartedAt);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// Keeps the *earliest* start ever seen. The store may report the trial again
  /// on a restore, and a later timestamp would silently extend the free period.
  Future<void> rememberTrialStart(DateTime startedAt) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getInt(_kTrialStartedAt);
    final incoming = startedAt.millisecondsSinceEpoch;
    if (existing != null && existing <= incoming) return;
    await prefs.setInt(_kTrialStartedAt, incoming);
  }

  /// Whether the free-period offer after onboarding was put aside with
  /// "Not now". The timer is free, so the app must open without anyone having
  /// to start the trial or reach the store first.
  Future<bool> trialOfferDismissed() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kOfferDismissed) ?? false;
  }

  Future<void> setTrialOfferDismissed() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kOfferDismissed, true);
  }

  /// The latest wall-clock time this app has ever observed.
  ///
  /// Trial expiry is measured against this rather than the raw clock: winding
  /// the device back is the oldest way there is to keep a local trial running
  /// forever, and a high-water mark costs nothing to keep.
  Future<DateTime?> lastSeenAt() async {
    final prefs = await SharedPreferences.getInstance();
    final ms = prefs.getInt(_kLastSeenAt);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> rememberSeen(DateTime at) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getInt(_kLastSeenAt);
    final incoming = at.millisecondsSinceEpoch;
    if (existing != null && existing >= incoming) return;
    await prefs.setInt(_kLastSeenAt, incoming);
  }

  /// Clears everything — used by dev tooling and tests.
  Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kOnboarded);
    await prefs.remove(_kFilter);
    await prefs.remove(_kDailyGoal);
    await prefs.remove(_kGoalHistory);
    await prefs.remove(_kYears);
    await prefs.remove(_kGoalId);
    await prefs.remove(_kOfferDismissed);
    await clearSessionDraft();
  }
}
