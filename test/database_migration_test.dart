import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:practice_tracker/data/database_service.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late String path;

  setUp(() async {
    // A file unique to this suite (not the app's shared `practice_tracker.db`)
    // so migration runs can't collide with the repository suite's connection.
    path = join(await sqflite.getDatabasesPath(), 'migration_test.db');
    await sqflite.deleteDatabase(path);
  });

  test(
    'upgrading a v3 database to v4 keeps every row and adds the tempo',
    () async {
      // The step someone on the store will actually take: a phone with real
      // practice on it, opened after an update.
      final legacy = await sqflite.openDatabase(
        path,
        version: 3,
        onCreate: (db, _) => db.execute('''
        CREATE TABLE sessions(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          exercise_id TEXT NOT NULL CHECK(length(exercise_id) > 0),
          duration_seconds INTEGER NOT NULL CHECK(duration_seconds >= 0),
          started_at INTEGER NOT NULL CHECK(started_at >= 0),
          note TEXT NOT NULL DEFAULT ''
        )
      '''),
      );
      await legacy.insert('sessions', {
        'exercise_id': 'bass_groove',
        'duration_seconds': 900,
        'started_at': DateTime(2026, 8, 1).millisecondsSinceEpoch,
        'note': 'a year of practice',
      });
      await legacy.close();

      final service = DatabaseService(path: path);
      addTearDown(service.close);
      final db = await service.database;

      expect(await db.getVersion(), 4);
      final rows = await db.query('sessions');
      expect(rows, hasLength(1));
      expect(rows.single['duration_seconds'], 900);
      expect(rows.single['note'], 'a year of practice');
      // Nullable, so every existing row keeps its meaning: no tempo recorded.
      expect(rows.single['tempo_bpm'], isNull);

      // And the new column actually works afterwards.
      await db.insert('sessions', {
        'exercise_id': 'bass_groove',
        'duration_seconds': 600,
        'started_at': DateTime(2026, 8, 16).millisecondsSinceEpoch,
        'note': '',
        'tempo_bpm': 104,
      });
      final withTempo = await db.query(
        'sessions',
        where: 'tempo_bpm IS NOT NULL',
      );
      expect(withTempo.single['tempo_bpm'], 104);
    },
  );

  test(
    'upgrading a v2 database all the way to v4 preserves existing rows',
    () async {
      // Stand up the historical v2 schema (no CHECK constraints) and seed a row.
      final legacy = await sqflite.openDatabase(
        path,
        version: 2,
        onCreate: (db, _) => db.execute('''
        CREATE TABLE sessions(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          exercise_id TEXT NOT NULL,
          duration_seconds INTEGER NOT NULL,
          started_at INTEGER NOT NULL,
          note TEXT NOT NULL DEFAULT ''
        )
      '''),
      );
      await legacy.insert('sessions', {
        'exercise_id': 'bass_groove',
        'duration_seconds': 420,
        'started_at': DateTime(2026, 7, 10).millisecondsSinceEpoch,
        'note': 'kept across migration',
      });
      await legacy.close();

      // Open through the service → triggers the v2→v3 upgrade.
      final service = DatabaseService(path: path);
      addTearDown(service.close);
      final db = await service.database;

      expect(await db.getVersion(), 4);
      final rows = await db.query('sessions');
      expect(rows, hasLength(1));
      expect(rows.single['duration_seconds'], 420);
      expect(rows.single['note'], 'kept across migration');
      expect(rows.single['tempo_bpm'], isNull);
    },
  );

  test('the schema still rejects invalid rows via CHECK constraints', () async {
    final service = DatabaseService(path: path);
    addTearDown(service.close);
    final db = await service.database; // fresh install → v3 with constraints

    // Negative duration violates CHECK(duration_seconds >= 0).
    await expectLater(
      db.insert('sessions', {
        'exercise_id': 'bass_groove',
        'duration_seconds': -5,
        'started_at': 0,
        'note': '',
      }),
      throwsA(isA<sqflite.DatabaseException>()),
    );

    // Empty exercise_id violates CHECK(length(exercise_id) > 0).
    await expectLater(
      db.insert('sessions', {
        'exercise_id': '',
        'duration_seconds': 10,
        'started_at': 0,
        'note': '',
      }),
      throwsA(isA<sqflite.DatabaseException>()),
    );
  });
}
