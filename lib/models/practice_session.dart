/// One completed practice session, tied to an exercise by its id.
///
/// Immutable value object; [toMap]/[fromMap] mirror the `sessions` table.
class PracticeSession {
  const PracticeSession({
    this.id,
    required this.exerciseId,
    required this.durationSeconds,
    required this.startedAt,
    this.note = '',
    this.tempoBpm,
  });

  /// Nobody practises for twelve hours straight; a number that large is a typo
  /// or a corrupt file, and letting it through quietly poisons the streak, the
  /// calendar and the report with no obvious cause. Kept here rather than in the
  /// editor so manual entry and a restored backup are held to the same limit.
  static const int maxDurationSeconds = 12 * 60 * 60;

  /// The longest note a session carries. A note is a line or two about what
  /// was worked on; past this it stops fitting any row that shows it.
  static const int maxNoteLength = 200;

  /// The longest session that can be typed in by hand. Real practice does not
  /// run past three hours (owner's call 05.12); [maxDurationSeconds] stays the
  /// wider bound for data already stored and for backups.
  static const int maxManualSeconds = 3 * 60 * 60;

  /// `null` until inserted; assigned by SQLite.
  final int? id;
  final String exerciseId;
  final int durationSeconds;
  final DateTime startedAt;
  final String note;

  /// The tempo this was played at, if the player recorded one.
  ///
  /// Null is the normal case and always will be — most practice has no single
  /// number attached. Where there is one it measures improvement better than
  /// minutes do: the passage that would not sit is taken up to a tempo, and
  /// next week to a faster one.
  final int? tempoBpm;

  Duration get duration => Duration(seconds: durationSeconds);

  PracticeSession copyWith({
    int? id,
    String? exerciseId,
    int? durationSeconds,
    DateTime? startedAt,
    String? note,
    int? tempoBpm,
  }) {
    return PracticeSession(
      id: id ?? this.id,
      exerciseId: exerciseId ?? this.exerciseId,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      startedAt: startedAt ?? this.startedAt,
      note: note ?? this.note,
      tempoBpm: tempoBpm ?? this.tempoBpm,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'exercise_id': exerciseId,
      'duration_seconds': durationSeconds,
      'started_at': startedAt.millisecondsSinceEpoch,
      'note': note,
      'tempo_bpm': tempoBpm,
    };
  }

  factory PracticeSession.fromMap(Map<String, Object?> map) {
    return PracticeSession(
      id: map['id'] as int?,
      exerciseId: map['exercise_id'] as String,
      durationSeconds: map['duration_seconds'] as int,
      startedAt: DateTime.fromMillisecondsSinceEpoch(map['started_at'] as int),
      note: (map['note'] as String?) ?? '',
      tempoBpm: map['tempo_bpm'] as int?,
    );
  }
}
