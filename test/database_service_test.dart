import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Covers the one rule that is invisible until the day it bites: a database
/// that would not open *this time* must be allowed to open the next time.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Future<Database> openInMemory(String _) =>
      databaseFactory.openDatabase(inMemoryDatabasePath);

  test('a failed open is not remembered, so Retry can actually work', () async {
    // Opening fails for reasons that pass: no space left, the file still locked
    // by a restore. Caching the rejected attempt would replay that one bad
    // moment for the rest of the session — the app would stay broken until it
    // was killed, and the Retry button in the UI would be a decoration.
    var attempts = 0;
    final service = DatabaseService(
      opener: (path) async {
        attempts++;
        if (attempts == 1) throw StateError('database is locked');
        return openInMemory(path);
      },
    );

    await expectLater(service.database, throwsA(isA<StateError>()));
    final db = await service.database;

    expect(attempts, 2);
    expect(db.isOpen, isTrue);
    await service.close();
  });

  test('a successful open is shared, not repeated', () async {
    // The opposite half of the same rule: two calls racing on startup must get
    // one connection, not two. The future is cached, not the resolved database,
    // precisely so a concurrent second caller joins the first attempt.
    var attempts = 0;
    final service = DatabaseService(
      opener: (path) async {
        attempts++;
        return openInMemory(path);
      },
    );

    final both = await Future.wait([service.database, service.database]);

    expect(attempts, 1);
    expect(identical(both[0], both[1]), isTrue);
    await service.close();
  });

  test('close lets the next call open again', () async {
    var attempts = 0;
    final service = DatabaseService(
      opener: (path) async {
        attempts++;
        return openInMemory(path);
      },
    );

    await service.database;
    await service.close();
    await service.database;

    expect(attempts, 2);
    await service.close();
  });
}
