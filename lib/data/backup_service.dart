import 'dart:convert';

import '../models/exercise.dart';
import 'click_track.dart';
import '../models/instrument.dart';
import '../models/practice_session.dart';
import 'practice_repository.dart';
import 'settings_service.dart';

/// Thrown when a file handed to [BackupService.import] is not a backup this app
/// can read. [message] is written for the user, not for a log.
class BackupFormatException implements Exception {
  const BackupFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// What an import actually did — reported back so the user sees a count rather
/// than a bare "done", which is the only way to tell a real restore from a file
/// that turned out to hold nothing.
class BackupImportResult {
  const BackupImportResult({
    required this.imported,
    required this.duplicates,
    required this.rejected,
    required this.settingsRestored,
  });

  /// Sessions written into the database.
  final int imported;

  /// Sessions already present, skipped.
  final int duplicates;

  /// Entries that were not a usable session and were left out.
  final int rejected;

  final bool settingsRestored;
}

/// Reads and writes the app's own backup file.
///
/// Everything the user has is on this device and nowhere else. The OS backups
/// (iCloud, Android Auto Backup) cover a phone restored from a phone, but not a
/// fresh setup, not a reinstall, and not a move between iOS and Android. A file
/// the user holds covers all of it, needs no account, no server and no network,
/// and keeps the privacy policy's "no data is collected" literally true.
///
/// The file is JSON with its own field names rather than a copy of the SQLite
/// file: it survives schema changes, it can be merged instead of only restored,
/// and a curious user can read it.
class BackupService {
  BackupService(this._repository, this._settings, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final PracticeRepository _repository;
  final SettingsService _settings;
  final DateTime Function() _now;

  /// Marks the file as ours. A picked photo or someone else's export is turned
  /// away on this before anything is written.
  static const String _appTag = 'practice_tracker';

  /// Version of the *file format*, unrelated to the database schema.
  static const int formatVersion = 1;

  static const String _notABackup = "That file isn't a Practice Journal backup";

  /// A sane ceiling for the daily goal, so a corrupt file can't set a target
  /// that no day can satisfy and silently kill every future streak.
  static const int _maxDailyGoalSeconds = PracticeSession.maxDurationSeconds;

  /// Suggested name; the date makes successive backups sort and lets the user
  /// see at a glance how old the one they kept is.
  String fileName() {
    final at = _now();
    final month = at.month.toString().padLeft(2, '0');
    final day = at.day.toString().padLeft(2, '0');
    return 'practice-tracker-${at.year}-$month-$day.json';
  }

  /// Serialises every session plus the onboarding answers.
  Future<String> export() async {
    final sessions = await _repository.getSessions();
    final settings = await _settings.snapshot();
    return const JsonEncoder.withIndent('  ').convert({
      'app': _appTag,
      'format': formatVersion,
      'exportedAt': _now().toIso8601String(),
      'settings': {
        'instrumentFilter': settings.filter.name,
        'dailyGoalSeconds': settings.dailyGoalSeconds,
        'experienceYears': settings.experienceYears,
        if (settings.goalId != null) 'goalId': settings.goalId,
      },
      // Carried so a restored session still has a name. Without them the
      // sessions would arrive pointing at exercises the new phone has never
      // heard of, and every one of them would read as a raw id.
      'customExercises': [
        for (final exercise in await _settings.customExercises())
          writeCustomExercise(exercise),
      ],
      // The ones the user removed: their sessions stay, and so must the name
      // they are shown under ("Removed exercise" after a restore otherwise).
      'retiredExercises': [
        for (final exercise in await _settings.retiredExercises())
          writeCustomExercise(exercise),
      ],
      'sessions': [
        for (final session in sessions)
          {
            // The row id is left out on purpose. It means nothing outside the
            // database it came from, and carrying it would collide with the ids
            // already in use on the device being restored onto.
            'exerciseId': session.exerciseId,
            'durationSeconds': session.durationSeconds,
            'startedAt': session.startedAt.millisecondsSinceEpoch,
            if (session.note.isNotEmpty) 'note': session.note,
            if (session.tempoBpm != null) 'tempoBpm': session.tempoBpm,
          },
      ],
    });
  }

  /// Merges [raw] into what is already here.
  ///
  /// Merge, never replace: the user may have practised on the new phone before
  /// remembering the backup, and that work must survive the restore. A session
  /// is considered already present when the same exercise starts at the same
  /// moment — the one pair that cannot legitimately repeat.
  ///
  /// The same property makes the operation safe to repeat: importing the same
  /// file twice imports nothing the second time, so a user who taps twice, or
  /// retries after a write failed halfway, does not end up with a doubled
  /// streak and doubled Beats.
  ///
  /// Throws [BackupFormatException] if the file is not readable as a backup.
  Future<BackupImportResult> import(String raw) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      throw const BackupFormatException(_notABackup);
    }
    if (decoded is! Map || decoded['app'] != _appTag) {
      throw const BackupFormatException(_notABackup);
    }
    final entries = decoded['sessions'];
    if (entries is! List) {
      throw const BackupFormatException(
        'That backup is damaged\nIts session list is missing',
      );
    }

    // Tomorrow, not now: a backup made in a later time zone is legitimately
    // "ahead" by a few hours, and rejecting those rows would quietly drop a
    // real day of practice.
    final horizon = _now().add(const Duration(days: 1));
    final seen = {
      for (final session in await _repository.getSessions()) _key(session),
    };

    var imported = 0;
    var duplicates = 0;
    var rejected = 0;
    for (final entry in entries) {
      final session = _parseSession(entry, horizon);
      if (session == null) {
        rejected++;
        continue;
      }
      if (!seen.add(_key(session))) {
        duplicates++;
        continue;
      }
      await _repository.addSession(session);
      imported++;
    }

    // The user's own exercises, merged by id. Same rule as sessions: what is
    // already here wins, so restoring cannot rename an exercise out from under
    // the sessions that point at it.
    final incomingExercises = _parseExercises(decoded['customExercises']);
    if (incomingExercises.isNotEmpty) {
      final existing = await _settings.customExercises();
      final known = {for (final e in existing) e.id};
      final merged = [
        ...existing,
        for (final e in incomingExercises)
          if (known.add(e.id)) e,
      ];
      await _settings.setCustomExercises(merged);
      setCustomExercises(merged);
    }

    // Removed exercises keep only their names. One that is live on this phone
    // stays live; the rest join the names kept for old sessions.
    final incomingRetired = _parseExercises(decoded['retiredExercises']);
    if (incomingRetired.isNotEmpty) {
      final live = {for (final e in await _settings.customExercises()) e.id};
      final existing = await _settings.retiredExercises();
      final known = {for (final e in existing) e.id};
      final merged = [
        ...existing,
        for (final e in incomingRetired)
          if (!live.contains(e.id) && known.add(e.id)) e,
      ];
      await _settings.setRetiredExercises(merged);
      setRetiredExercises(merged);
    }

    // Settings last. If a write fails partway, the sessions — the part that
    // can't be recreated by hand — are already in, and the goal is left as the
    // user had it rather than half-changed.
    final settings = _parseSettings(decoded['settings']);
    if (settings != null) {
      await _settings.restoreSettings(
        filter: settings.filter,
        dailyGoalSeconds: settings.dailyGoalSeconds,
        experienceYears: settings.experienceYears,
        goalId: settings.goalId,
      );
    }

    return BackupImportResult(
      imported: imported,
      duplicates: duplicates,
      rejected: rejected,
      settingsRestored: settings != null,
    );
  }

  List<Exercise> _parseExercises(Object? raw) {
    if (raw is! List) return const [];
    return [for (final entry in raw) ?readCustomExercise(entry)];
  }

  String _key(PracticeSession session) =>
      '${session.exerciseId}@${session.startedAt.millisecondsSinceEpoch}';

  /// One entry to a session, or null if it can't be trusted.
  ///
  /// A backup is an ordinary file the user can edit, mail to themselves and get
  /// back mangled, so every field is checked rather than cast. A bad row is
  /// dropped and counted, never allowed to abort a restore that is otherwise
  /// fine — losing one line beats losing the year.
  PracticeSession? _parseSession(Object? entry, DateTime horizon) {
    if (entry is! Map) return null;

    final exerciseId = entry['exerciseId'];
    if (exerciseId is! String || exerciseId.isEmpty) return null;

    final durationSeconds = entry['durationSeconds'];
    if (durationSeconds is! int ||
        durationSeconds < 0 ||
        durationSeconds > PracticeSession.maxDurationSeconds) {
      return null;
    }

    final startedAt = entry['startedAt'];
    if (startedAt is! int || startedAt < 0) return null;
    final when = DateTime.fromMillisecondsSinceEpoch(startedAt);
    if (when.isAfter(horizon)) return null;

    final note = entry['note'];
    // A tempo outside what a metronome can play is a corrupt field, not a
    // reason to drop an otherwise good session — the practice still happened.
    final tempo = entry['tempoBpm'];
    final usableTempo =
        tempo is int &&
            tempo >= ClickTrack.minBpm &&
            tempo <= ClickTrack.maxRecordedBpm
        ? tempo
        : null;
    return PracticeSession(
      exerciseId: exerciseId,
      durationSeconds: durationSeconds,
      startedAt: when,
      note: note is String
          ? (note.length > PracticeSession.maxNoteLength
                ? note.substring(0, PracticeSession.maxNoteLength)
                : note)
          : '',
      tempoBpm: usableTempo,
    );
  }

  /// The settings block, with each field dropped if it is out of range. Unlike
  /// a session, a nonsense value here is not visible — a broken daily goal just
  /// makes the streak behave strangely forever — so anything doubtful is left
  /// at what the device already had.
  _RestorableSettings? _parseSettings(Object? raw) {
    if (raw is! Map) return null;

    final filterName = raw['instrumentFilter'];
    final dailyGoal = raw['dailyGoalSeconds'];
    final years = raw['experienceYears'];
    final goalId = raw['goalId'];

    return _RestorableSettings(
      filter: filterName is String
          ? InstrumentFilter.fromName(filterName)
          : null,
      dailyGoalSeconds:
          dailyGoal is int && dailyGoal > 0 && dailyGoal <= _maxDailyGoalSeconds
          ? dailyGoal
          : null,
      experienceYears: years is int && years >= 0 && years <= 100
          ? years
          : null,
      goalId: goalId is String && goalId.isNotEmpty ? goalId : null,
    );
  }
}

/// Settings read out of a file: every field optional, because any of them may
/// have been absent or unusable.
class _RestorableSettings {
  const _RestorableSettings({
    required this.filter,
    required this.dailyGoalSeconds,
    required this.experienceYears,
    required this.goalId,
  });

  final InstrumentFilter? filter;
  final int? dailyGoalSeconds;
  final int? experienceYears;
  final String? goalId;
}
