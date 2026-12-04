import '../models/practice_session.dart';
import 'database_service.dart';

/// Data-layer contract for practice sessions. ViewModels depend on this, not on
/// sqflite, so a fake can be swapped in for tests.
abstract interface class PracticeRepository {
  Future<List<PracticeSession>> getSessions();
  Future<List<PracticeSession>> getSessionsSince(DateTime since);
  Future<PracticeSession> addSession(PracticeSession session);

  /// Overwrites an existing session (matched by [PracticeSession.id]).
  Future<void> updateSession(PracticeSession session);

  /// Removes a single session by its id.
  Future<void> deleteSession(int id);

  /// Sum of all recorded practice time, in seconds (drives Beats).
  Future<int> getTotalSeconds();

  /// The fastest tempo ever logged for one exercise, or null if none was.
  ///
  /// This is the number that actually shows an instrumentalist getting better:
  /// minutes say you turned up, tempo says the thing you could not play is
  /// closer to playable.
  Future<int?> bestTempoFor(String exerciseId);
  Future<void> deleteAll();
}

class SqflitePracticeRepository implements PracticeRepository {
  SqflitePracticeRepository(this._db);

  final DatabaseService _db;

  @override
  Future<List<PracticeSession>> getSessions() async {
    final db = await _db.database;
    final rows = await db.query(
      DatabaseService.sessionsTable,
      orderBy: 'started_at DESC',
    );
    return rows.map(PracticeSession.fromMap).toList();
  }

  @override
  Future<List<PracticeSession>> getSessionsSince(DateTime since) async {
    final db = await _db.database;
    final rows = await db.query(
      DatabaseService.sessionsTable,
      where: 'started_at >= ?',
      whereArgs: [since.millisecondsSinceEpoch],
      orderBy: 'started_at DESC',
    );
    return rows.map(PracticeSession.fromMap).toList();
  }

  @override
  Future<PracticeSession> addSession(PracticeSession session) async {
    if (session.exerciseId.isEmpty) {
      throw ArgumentError.value(
        session.exerciseId,
        'exerciseId',
        'must not be empty',
      );
    }
    if (session.durationSeconds < 0) {
      throw ArgumentError.value(
        session.durationSeconds,
        'durationSeconds',
        'must not be negative',
      );
    }
    final db = await _db.database;
    final id = await db.insert(DatabaseService.sessionsTable, session.toMap());
    return session.copyWith(id: id);
  }

  @override
  Future<void> updateSession(PracticeSession session) async {
    if (session.id == null) {
      throw ArgumentError.notNull('session.id');
    }
    if (session.exerciseId.isEmpty) {
      throw ArgumentError.value(
        session.exerciseId,
        'exerciseId',
        'must not be empty',
      );
    }
    if (session.durationSeconds < 0) {
      throw ArgumentError.value(
        session.durationSeconds,
        'durationSeconds',
        'must not be negative',
      );
    }
    final db = await _db.database;
    await db.update(
      DatabaseService.sessionsTable,
      session.toMap(),
      where: 'id = ?',
      whereArgs: [session.id],
    );
  }

  @override
  Future<void> deleteSession(int id) async {
    final db = await _db.database;
    await db.delete(
      DatabaseService.sessionsTable,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<int> getTotalSeconds() async {
    final db = await _db.database;
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(duration_seconds), 0) AS total '
      'FROM ${DatabaseService.sessionsTable}',
    );
    return (rows.first['total'] as int?) ?? 0;
  }

  @override
  Future<int?> bestTempoFor(String exerciseId) async {
    final db = await _db.database;
    final rows = await db.rawQuery(
      'SELECT MAX(tempo_bpm) AS best FROM ${DatabaseService.sessionsTable} '
      'WHERE exercise_id = ?',
      [exerciseId],
    );
    return rows.first['best'] as int?;
  }

  @override
  Future<void> deleteAll() async {
    final db = await _db.database;
    await db.delete(DatabaseService.sessionsTable);
  }
}
