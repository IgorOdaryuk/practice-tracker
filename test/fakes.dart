import 'package:practice_tracker/data/practice_repository.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/models/instrument.dart';
import 'package:practice_tracker/models/practice_session.dart';

/// In-memory fake so widget/unit tests don't touch SQLite.
class FakePracticeRepository implements PracticeRepository {
  final List<PracticeSession> _sessions = [];
  int _nextId = 1;

  @override
  Future<PracticeSession> addSession(PracticeSession session) async {
    final saved = session.copyWith(id: _nextId++);
    _sessions.insert(0, saved);
    return saved;
  }

  @override
  Future<void> updateSession(PracticeSession session) async {
    final i = _sessions.indexWhere((s) => s.id == session.id);
    if (i != -1) _sessions[i] = session;
  }

  @override
  Future<void> deleteSession(int id) async =>
      _sessions.removeWhere((s) => s.id == id);

  @override
  Future<void> deleteAll() async => _sessions.clear();

  @override
  Future<List<PracticeSession>> getSessions() async => List.of(_sessions);

  @override
  Future<List<PracticeSession>> getSessionsSince(DateTime since) async =>
      _sessions.where((s) => !s.startedAt.isBefore(since)).toList();

  @override
  Future<int?> bestTempoFor(String exerciseId) async {
    int? best;
    for (final s in _sessions) {
      if (s.exerciseId != exerciseId) continue;
      final tempo = s.tempoBpm;
      if (tempo != null && (best == null || tempo > best)) best = tempo;
    }
    return best;
  }

  @override
  Future<int> getTotalSeconds() async =>
      _sessions.fold<int>(0, (sum, s) => sum + s.durationSeconds);
}

/// A repository whose writes always fail — for exercising error paths.
class ThrowingPracticeRepository extends FakePracticeRepository {
  @override
  Future<PracticeSession> addSession(PracticeSession session) async {
    throw StateError('write failed');
  }
}

/// Settings that refuse to record the end of onboarding.
///
/// Storage does fail in the wild — a full disk, a device mid-restore — and the
/// last screen of the funnel is the worst place for it: the callback returns
/// void, so without handling, the button appears dead with every answer about to
/// be lost. Reads still go to the real (mocked) preferences, so only the one
/// write under test behaves badly.
///
/// [attempts] counts the calls, which is how a test can tell a retry apart from
/// a button that has quietly stopped responding.
class ThrowingSettingsService extends SettingsService {
  int attempts = 0;

  /// Fails while true; flip it to let a retry succeed.
  bool failing = true;

  @override
  Future<void> completeOnboarding(
    InstrumentFilter filter, {
    int? years,
    String? goalId,
    int? dailyGoalSeconds,
  }) async {
    attempts++;
    if (failing) throw StateError('no space left on device');
    return super.completeOnboarding(
      filter,
      years: years,
      goalId: goalId,
      dailyGoalSeconds: dailyGoalSeconds,
    );
  }
}
