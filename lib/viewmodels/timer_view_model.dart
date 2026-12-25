import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/practice_repository.dart';
import '../data/click_track.dart';
import '../data/practice_signal.dart';
import '../data/review_prompt.dart';
import '../data/settings_service.dart';
import '../models/exercise.dart';
import '../models/practice_session.dart';

enum TimerStatus { idle, running, review }

/// UI logic for the practice timer (architecture guide: ViewModel).
///
/// Elapsed time is derived from a wall-clock start timestamp, not from counting
/// ticks: a `Timer.periodic` only *nudges the UI* once a second, so a dropped,
/// late, or backgrounded tick can never make the count drift. When the app is
/// paused (locked / backgrounded) the session keeps accruing real time, and on
/// resume the value is recomputed from the clock.
///
/// The active session is mirrored to [SettingsService] so a kill/crash before
/// Save leaves a recoverable draft instead of losing the practice.
class TimerViewModel extends ChangeNotifier {
  TimerViewModel(
    this._repository, {
    this._settings,
    PracticeSignal? signal,
    this._reviewPrompt,
    DateTime Function()? now,
  }) : _signalPlayer = signal,
       _now = now ?? DateTime.now {
    if (_settings != null) unawaited(_restoreDraft());
  }

  final PracticeRepository _repository;
  final SettingsService? _settings;
  final PracticeSignal? _signalPlayer;
  final ReviewPrompt? _reviewPrompt;
  final DateTime Function() _now;

  Timer? _ticker;
  Exercise? _exercise;
  TimerStatus _status = TimerStatus.idle;
  Duration _elapsed = Duration.zero;
  DateTime? _startedAt;
  bool _saving = false;
  Object? _error;

  /// A session recovered from a previous run is surfaced so the UI can tell the
  /// user "we picked up where you left off".
  bool _restoredFromDraft = false;

  /// How long this run is meant to last, when it was started from a line of
  /// today's plan. Null for an open-ended session, which is still the default.
  Duration? _target;

  /// True once a targeted run has hit its time and stopped itself.
  bool _hitTarget = false;

  /// Tempo the user attached to this session in the review state, if any.
  int? _tempoBpm;

  Exercise? get exercise => _exercise;
  TimerStatus get status => _status;
  Duration get elapsed => _elapsed;
  bool get saving => _saving;
  Object? get error => _error;
  bool get isRunning => _status == TimerStatus.running;
  bool get restoredFromDraft => _restoredFromDraft;

  /// The planned length of this run, if it came from the plan.
  Duration? get target => _target;

  int? get tempoBpm => _tempoBpm;

  /// Records the tempo for the session under review. Out-of-range values are
  /// dropped rather than stored: a stray keystroke should not become a personal
  /// best that never happened.
  void setTempo(int? bpm) {
    _tempoBpm =
        (bpm != null && bpm >= ClickTrack.minBpm && bpm <= ClickTrack.maxBpm)
        ? bpm
        : null;
    notifyListeners();
  }

  /// Whether the run ended by reaching its planned time rather than by a press
  /// of Stop. The review screen says so, which is the difference between "you
  /// gave up" and "that is your time".
  bool get hitTarget => _hitTarget;

  /// Arms a run for a planned length. Ignored once the timer is going, so a
  /// rebuild cannot move the finish line mid-session.
  void setTarget(Duration? target) {
    if (_status != TimerStatus.idle) return;
    _target = target;
    _hitTarget = false;
    // The "Stops by itself" line under the clock follows this value.
    notifyListeners();
  }

  /// Whether the per-second UI ticker is armed. Elapsed time never depends on
  /// it (that comes from the clock) — it only drives repaints, so this exists
  /// to assert that a backgrounded app stops ticking.
  @visibleForTesting
  bool get tickerActive => _ticker?.isActive ?? false;

  /// Picking an exercise is only allowed before the timer starts.
  void selectExercise(Exercise exercise) {
    if (_status != TimerStatus.idle) return;
    if (_exercise?.id == exercise.id) return;
    _exercise = exercise;
    notifyListeners();
  }

  /// Lets go of an exercise the user just removed, unless it is being timed.
  void forgetExercise(String id) {
    if (_status != TimerStatus.idle || _exercise?.id != id) return;
    _exercise = null;
    notifyListeners();
  }

  /// The user renamed the exercise on the timer: show the new name, keep
  /// everything else (it may be running).
  void refreshExercise(String id) {
    if (_exercise?.id != id) return;
    final fresh = exerciseById(id);
    if (fresh == null) return;
    _exercise = fresh;
    notifyListeners();
  }

  void start() {
    if (_exercise == null || _status == TimerStatus.running) return;
    _status = TimerStatus.running;
    _startedAt ??= _now();
    _restoredFromDraft = false;
    _syncElapsed();
    _startTicker();
    unawaited(_persistDraft());
    notifyListeners();
  }

  void stop() {
    _stopTicker();
    _syncElapsed();
    if (_elapsed.inSeconds == 0) {
      _reset();
      return;
    }
    _status = TimerStatus.review;
    notifyListeners();
  }

  /// Recomputes elapsed from the wall clock. Call when the app resumes: the UI
  /// thread was frozen while backgrounded, so the ticker missed those seconds.
  void refreshFromClock() {
    if (_status != TimerStatus.running) return;
    _syncElapsed();
    // Checked here too, not only on the tick: the app may have been in the
    // background for the whole planned stretch, and the ticker is stopped
    // while it is. Time is measured from the clock, so the target is reached
    // whether or not anything was running to notice.
    if (_checkTarget()) return;
    // The ticker was cancelled on the way out (see [handleAppPaused]), so it
    // has to be restarted here or the readout would sit frozen after resume.
    _startTicker();
    notifyListeners();
  }

  /// Stops the run if its planned time is up. Returns true when it did.
  bool _checkTarget() {
    final target = _target;
    if (target == null || _status != TimerStatus.running) return false;
    if (_elapsed < target) return false;
    _hitTarget = true;
    // Straight to review, exactly as a press of Stop would: the session is
    // never saved without the user, because the app cannot know whether they
    // were still playing when the time ran out.
    _stopTicker();
    _status = TimerStatus.review;
    unawaited(_signalPlayer?.chime());
    notifyListeners();
    return true;
  }

  /// Called when the app is backgrounded: freeze the ticker (the OS may suspend
  /// us) and flush the latest elapsed value to disk so a kill is recoverable.
  void handleAppPaused() {
    if (_status != TimerStatus.running) return;
    // Nothing is on screen, so a per-second tick buys nothing and only keeps
    // waking the app up (visible as battery drain on Android, where a
    // backgrounded isolate can keep running). Elapsed time is derived from the
    // wall clock, so pausing the ticker cannot lose a single second.
    _stopTicker();
    _syncElapsed();
    unawaited(_persistDraft());
    notifyListeners();
  }

  /// Persists the reviewed session and returns it (for the report screen).
  /// Returns `null` on nothing-to-save *or* on failure — check [error] to tell
  /// them apart; on failure the review state is kept so the user can retry.
  Future<PracticeSession?> save(String note) async {
    final exercise = _exercise;
    if (_status != TimerStatus.review || _saving || exercise == null) {
      return null;
    }
    _saving = true;
    _error = null;
    notifyListeners();
    try {
      final saved = await _repository.addSession(
        PracticeSession(
          exerciseId: exercise.id,
          durationSeconds: _elapsed.inSeconds,
          startedAt: _startedAt ?? _now(),
          note: note.trim(),
          tempoBpm: _tempoBpm,
        ),
      );
      await _clearDraft();
      // Fire and forget: the rating sheet never holds up the report screen.
      final reviewPrompt = _reviewPrompt;
      if (reviewPrompt != null) unawaited(reviewPrompt.sessionSaved());
      // Intentionally NOT resetting here — the screen keeps the review state
      // until the post-session report is shown, then calls reset(). This avoids
      // the timer visibly snapping to 0:00 before the report appears.
      return saved;
    } catch (error) {
      _error = error;
      return null;
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  void discard() {
    unawaited(_clearDraft());
    _reset(keepExercise: true);
  }

  /// Clears the timer back to idle (keeps the chosen exercise). Called once the
  /// post-session report has been presented.
  void reset() {
    unawaited(_clearDraft());
    _reset(keepExercise: true);
  }

  // --- internals ---

  void _syncElapsed() {
    final startedAt = _startedAt;
    if (startedAt == null) return;
    final delta = _now().difference(startedAt);
    _elapsed = delta.isNegative ? Duration.zero : delta;
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _syncElapsed();
      // A planned run ends itself here. _checkTarget already stops the ticker
      // and notifies, so there is nothing left to do this tick.
      if (_checkTarget()) return;
      // Cheap throttled checkpoint so a kill loses at most a few seconds.
      if (_elapsed.inSeconds % 10 == 0) unawaited(_persistDraft());
      notifyListeners();
    });
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  void _reset({bool keepExercise = false}) {
    _stopTicker();
    _status = TimerStatus.idle;
    _elapsed = Duration.zero;
    _startedAt = null;
    _error = null;
    _restoredFromDraft = false;
    // The planned length belongs to the run that just ended. Leaving it armed
    // would silently cut the *next* session short, whether or not it came from
    // the plan at all.
    _target = null;
    _hitTarget = false;
    _tempoBpm = null;
    if (!keepExercise) _exercise = null;
    notifyListeners();
  }

  Future<void> _persistDraft() async {
    final settings = _settings;
    final startedAt = _startedAt;
    final exercise = _exercise;
    if (settings == null || startedAt == null || exercise == null) return;
    await settings.saveSessionDraft(
      SessionDraft(
        exerciseId: exercise.id,
        startedAt: startedAt,
        elapsedSeconds: _elapsed.inSeconds,
      ),
    );
  }

  Future<void> _clearDraft() async => _settings?.clearSessionDraft();

  /// On launch, recover a session interrupted by a kill/crash. We restore into
  /// the *review* state (not running): we know when it started and how far it
  /// had counted, but not whether the user is still playing — so we surface it
  /// for Save/Discard rather than silently resuming a possibly-stale count.
  Future<void> _restoreDraft() async {
    final settings = _settings;
    if (settings == null) return;
    final draft = await settings.readSessionDraft();
    if (draft == null) return;
    // Reading the draft is asynchronous, and the user can tap Start during that
    // window. Restoring on top of a session that has already begun would wipe
    // it and drop the screen back into review, so a state change while we were
    // loading means the draft has been superseded.
    if (_status != TimerStatus.idle || _startedAt != null) return;
    final exercise = exerciseById(draft.exerciseId);
    if (exercise == null || draft.elapsedSeconds <= 0) {
      await settings.clearSessionDraft();
      return;
    }
    _exercise = exercise;
    _startedAt = draft.startedAt;
    _elapsed = Duration(seconds: draft.elapsedSeconds);
    _status = TimerStatus.review;
    _restoredFromDraft = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _stopTicker();
    super.dispose();
  }
}
