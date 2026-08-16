import 'package:shared_preferences/shared_preferences.dart';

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

/// Small persisted-preferences wrapper (onboarding flag, chosen instrument, the
/// daily practice goal, and the in-progress session draft used for crash/kill
/// recovery).
class SettingsService {
  static const String _kOnboarded = 'onboarding_complete';
  static const String _kFilter = 'instrument_filter';
  static const String _kDailyGoal = 'daily_goal_seconds';
  static const String _kYears = 'experience_years';
  static const String _kGoalId = 'roadmap_goal_id';
  static const String _kDraftExercise = 'draft_exercise_id';
  static const String _kDraftStartedAt = 'draft_started_at';
  static const String _kDraftElapsed = 'draft_elapsed_seconds';
  static const String _kUnlocked = 'entitlement_unlocked';
  static const String _kTrialStartedAt = 'trial_started_at';
  static const String _kLastSeenAt = 'last_seen_at';

  /// Default daily goal: 20 minutes — a realistic, keepable habit target.
  static const int defaultDailyGoalSeconds = 20 * 60;

  Future<bool> isOnboarded() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kOnboarded) ?? false;
  }

  Future<InstrumentFilter> instrumentFilter() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_kFilter);
    return name == null
        ? InstrumentFilter.all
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

  Future<void> setDailyGoalSeconds(int seconds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kDailyGoal, seconds);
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
    await prefs.remove(_kYears);
    await prefs.remove(_kGoalId);
    await clearSessionDraft();
  }
}
