import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Owns the raw SQLite connection and schema (official cookbook: sqflite + path).
class DatabaseService {
  static const String _fileName = 'practice_tracker.db';

  /// Schema history:
  ///  v1 — free `type` column (pre-release, no real user data).
  ///  v2 — sessions keyed by `exercise_id`.
  ///  v3 — added CHECK constraints for row integrity.
  ///  v4 — optional tempo_bpm on a session.
  static const int _version = 4;

  static const String sessionsTable = 'sessions';

  /// Optional path override. Production leaves this null → the app's real file
  /// under `getDatabasesPath()`. Tests pass their own path (a unique file or
  /// `inMemoryDatabasePath`) so suites never contend on one shared on-disk DB.
  final String? _pathOverride;

  /// How the file is opened. Production leaves this null and uses sqflite.
  ///
  /// It exists because the one behaviour worth proving here — that a failed
  /// open is not remembered — cannot be reproduced through the real driver:
  /// sqflite refuses to reopen a path it has already failed on within the same
  /// process, so the recovery never happens and the test can only ever watch it
  /// fail twice. A stand-in opener makes a transient failure expressible.
  final Future<Database> Function(String path)? _openOverride;

  DatabaseService({
    String? path,
    Future<Database> Function(String path)? opener,
  }) : _pathOverride = path,
       _openOverride = opener;

  // Cache the *future*, not the resolved Database: two concurrent first calls
  // must share one `_open()`, otherwise each opens its own connection.
  Future<Database>? _dbFuture;

  Future<Database> get database {
    final cached = _dbFuture;
    if (cached != null) return cached;
    // A failed open must not be cached. Opening can fail for reasons that pass
    // — no space left, a file still locked mid-restore — and holding on to the
    // rejected future would keep replaying that one failure for the rest of the
    // session, turning a moment of bad luck into an app that never works again
    // until it is killed. Clearing it lets the next attempt genuinely retry.
    //
    // The recovery handler has to be part of the future that is handed out, not
    // hung off the side of it: a cascade would attach the handler to a branch
    // nobody awaits, and its rethrow would surface as an unhandled asynchronous
    // error on top of the one the caller is already dealing with.
    final future = _open().onError<Object>((error, stackTrace) {
      _dbFuture = null;
      Error.throwWithStackTrace(error, stackTrace);
    });
    return _dbFuture = future;
  }

  Future<Database> _open() async {
    final path = _pathOverride ?? join(await getDatabasesPath(), _fileName);
    final opener = _openOverride;
    if (opener != null) return opener(path);
    return openDatabase(
      path,
      version: _version,
      onCreate: (db, version) => _createSchema(db),
      onUpgrade: _onUpgrade,
      // App keeps sqflite's shared handle; an overridden path (tests) opens a
      // private connection so parallel suites can't lock each other out.
      singleInstance: _pathOverride == null,
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Migrations run in order; each guarded by the version it introduces, so a
    // future bump never re-runs (or worse, re-drops) an earlier step.
    if (oldVersion < 2) {
      // v1's schema is incompatible and carried no real user data, so we drop
      // and recreate rather than migrate rows. Scoped to the v1→v2 hop only.
      await db.execute('DROP TABLE IF EXISTS $sessionsTable');
      await _createSchemaV2(db);
    }
    if (oldVersion < 3) {
      await _migrateV2toV3(db);
    }
    if (oldVersion < 4) {
      // A plain ALTER: the column is nullable, so every existing row keeps its
      // meaning — "no tempo recorded" — and nothing has to be rewritten.
      await db.execute(
        'ALTER TABLE $sessionsTable ADD COLUMN tempo_bpm INTEGER',
      );
    }
  }

  /// Final (v3) schema, used for fresh installs.
  Future<void> _createSchema(Database db) {
    return db.execute('''
      CREATE TABLE $sessionsTable(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        exercise_id TEXT NOT NULL CHECK(length(exercise_id) > 0),
        duration_seconds INTEGER NOT NULL CHECK(duration_seconds >= 0),
        started_at INTEGER NOT NULL CHECK(started_at >= 0),
        note TEXT NOT NULL DEFAULT '',
        tempo_bpm INTEGER
      )
    ''');
  }

  /// Historical v2 schema (no CHECK constraints) — kept so the v1→v2 migration
  /// step reproduces exactly what shipped, before v3 layers constraints on top.
  Future<void> _createSchemaV2(Database db) {
    return db.execute('''
      CREATE TABLE $sessionsTable(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        exercise_id TEXT NOT NULL,
        duration_seconds INTEGER NOT NULL,
        started_at INTEGER NOT NULL,
        note TEXT NOT NULL DEFAULT ''
      )
    ''');
  }

  /// Adds CHECK constraints without losing data: SQLite can't ALTER them in, so
  /// rebuild via a constrained table and copy the (valid) existing rows over.
  Future<void> _migrateV2toV3(Database db) async {
    await db.transaction((txn) async {
      await txn.execute('''
        CREATE TABLE ${sessionsTable}_v3(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          exercise_id TEXT NOT NULL CHECK(length(exercise_id) > 0),
          duration_seconds INTEGER NOT NULL CHECK(duration_seconds >= 0),
          started_at INTEGER NOT NULL CHECK(started_at >= 0),
          note TEXT NOT NULL DEFAULT ''
        )
      ''');
      await txn.execute('''
        INSERT INTO ${sessionsTable}_v3 (id, exercise_id, duration_seconds, started_at, note)
        SELECT id, exercise_id, duration_seconds, started_at, note
        FROM $sessionsTable
        WHERE length(exercise_id) > 0 AND duration_seconds >= 0 AND started_at >= 0
      ''');
      await txn.execute('DROP TABLE $sessionsTable');
      await txn.execute(
        'ALTER TABLE ${sessionsTable}_v3 RENAME TO $sessionsTable',
      );
    });
  }

  Future<void> close() async {
    final future = _dbFuture;
    _dbFuture = null;
    if (future != null) {
      final db = await future;
      await db.close();
    }
  }
}
