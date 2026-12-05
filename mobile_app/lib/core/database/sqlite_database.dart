import 'dart:async';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../constants/database_constants.dart';
import '../errors/exceptions.dart';
import 'database_tables.dart';

/// Owns the single SQLite connection used by the whole app.
///
/// The database is opened lazily on first use rather than during `main()`, so
/// a platform without a SQLite implementation (Flutter web, or desktop without
/// `sqflite_common_ffi`) cannot stop the app from starting. Callers get a
/// [CacheException] instead, and the local data sources fall back to an
/// in-memory store so the prototype still demonstrates the full UI.
class SqliteDatabase {
  SqliteDatabase._();

  static final SqliteDatabase instance = SqliteDatabase._();

  Database? _database;
  Completer<Database>? _opening;

  /// True once a connection has been successfully established.
  bool get isOpen => _database != null;

  /// Opens the connection on first call and reuses it afterwards.
  ///
  /// The [Completer] guards against two widgets requesting the database at the
  /// same moment during start-up, which would otherwise open it twice.
  Future<Database> get database {
    final existing = _database;
    if (existing != null) return Future.value(existing);

    final inFlight = _opening;
    if (inFlight != null) return inFlight.future;

    final completer = Completer<Database>();
    _opening = completer;

    _open()
        .then((db) {
          _database = db;
          completer.complete(db);
        })
        .catchError((Object error, StackTrace stackTrace) {
          _opening = null;
          completer.completeError(
            CacheException('Could not open the local database: $error'),
            stackTrace,
          );
        });

    return completer.future;
  }

  Future<Database> _open() async {
    final directory = await getDatabasesPath();
    final path = p.join(directory, DatabaseConfig.fileName);

    return openDatabase(
      path,
      version: DatabaseConfig.version,
      onConfigure: (db) async {
        // Off by default in SQLite and required for the sync_queue relations.
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        final batch = db.batch();
        for (final statement in DatabaseTables.all) {
          batch.execute(statement);
        }
        await batch.commit(noResult: true);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE ${DbTable.sensorReadings} '
            'ADD COLUMN ${SensorReadingColumn.origin} TEXT NOT NULL '
            "DEFAULT '${ReadingOrigin.sensor}'",
          );
        }
        if (oldVersion < 3) {
          await db.execute(
            'ALTER TABLE ${DbTable.sensorReadings} '
            'ADD COLUMN ${SensorReadingColumn.recordKind} TEXT NOT NULL '
            "DEFAULT 'live'",
          );
        }
      },
    );
  }

  /// Wipes every table but keeps the schema. Used by the settings screen.
  Future<void> clearAllData() async {
    final db = await database;
    final batch = db.batch();
    for (final table in const [
      DbTable.sensorReadings,
      DbTable.alerts,
      DbTable.chatMessages,
      DbTable.syncQueue,
    ]) {
      batch.delete(table);
    }
    await batch.commit(noResult: true);
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
    _opening = null;
  }
}
