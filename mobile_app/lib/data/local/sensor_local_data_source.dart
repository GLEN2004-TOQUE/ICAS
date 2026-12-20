import 'package:sqflite/sqflite.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/database_constants.dart';
import '../../core/database/sqlite_database.dart';
import '../../core/errors/exceptions.dart';
import '../../core/utils/date_time_helper.dart';
import '../../domain/entities/sensor_reading.dart';
import '../mock/mock_data.dart';
import '../models/sensor_reading_model.dart';

/// Reads and writes sensor readings in the local SQLite database.
///
/// Two behaviours are worth explaining:
///
/// 1. **Seeding.** The first time the database is opened it is empty, so the
///    history and dashboard would be blank. [_initialise] fills it with the
///    mock readings from [MockData]. Once real MQTT data flows in, deleting
///    that one call is all it takes to stop seeding.
///
/// 2. **In-memory fallback.** If SQLite is unavailable — Flutter web, or a
///    desktop build without `sqflite_common_ffi` — the data source keeps the
///    readings in a plain list instead. The prototype therefore still runs
///    everywhere, which is what the brief requires, and the failure is visible
///    through [isUsingFallback] rather than hidden.
class SensorLocalDataSource {
  SensorLocalDataSource({String? tankId})
    : _tankId = tankId ?? TankDefaults.defaultTankId;

  final String _tankId;

  Database? _database;
  Future<void>? _ready;

  /// Used only when SQLite could not be opened. Newest last.
  final List<SensorReadingModel> _fallbackRows = [];

  /// True when readings are being held in memory instead of SQLite.
  bool get isUsingFallback => _database == null;

  /// Runs [_initialise] exactly once, even if several widgets ask at the same
  /// time during start-up.
  Future<void> _ensureReady() => _ready ??= _initialise();

  Future<void> _initialise() async {
    try {
      final db = await SqliteDatabase.instance.database;
      _database = db;
      await _seedIfEmpty(db);
    } on Object {
      // Never rethrow: losing SQLite must degrade the app, not break it.
      _database = null;
      if (_fallbackRows.isEmpty) {
        _fallbackRows.addAll(MockData.seedReadings(tankId: _tankId));
      }
    }
  }

  /// Inserts the demo history, but only into a genuinely empty table so a
  /// farmer's real data is never mixed with mock rows.
  Future<void> _seedIfEmpty(Database db) async {
    final existing = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM ${DbTable.sensorReadings}'),
    );
    if (existing != null && existing > 0) return;

    final batch = db.batch();
    for (final reading in MockData.seedReadings(tankId: _tankId)) {
      batch.insert(DbTable.sensorReadings, reading.toMap());
    }
    await batch.commit(noResult: true);
  }

  /// Saves a reading and queues it for upload in the same transaction, so a
  /// row can never be stored without also being scheduled for sync.
  Future<SensorReadingModel> insert(SensorReadingModel reading) async {
    await _ensureReady();
    final db = _database;

    if (db == null) {
      _fallbackRows.add(reading);
      return reading;
    }

    try {
      final id = await db.transaction((txn) async {
        final insertedId = await txn.insert(
          DbTable.sensorReadings,
          reading.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );

        if (reading.syncStatus == SyncStatus.pending) {
          await txn.insert(DbTable.syncQueue, {
            SyncQueueColumn.targetTable: DbTable.sensorReadings,
            SyncQueueColumn.recordUuid: reading.uuid,
            SyncQueueColumn.operation: 'insert',
            SyncQueueColumn.queuedAt: DateTime.now().toUtc().toIso8601String(),
          });
        }

        return insertedId;
      });

      return SensorReadingModel.fromEntity(reading.copyWith(id: id));
    } on DatabaseException catch (error) {
      throw CacheException('Could not save the reading: ${error.toString()}');
    }
  }

  /// The newest reading for [tankId], or null when there is none.
  Future<SensorReadingModel?> getLatest(String tankId) async {
    await _ensureReady();
    final db = _database;

    if (db == null) {
      final rows = _fallbackRows.where((row) => row.tankId == tankId).toList();
      if (rows.isEmpty) return null;
      rows.sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
      return rows.first;
    }

    try {
      final rows = await db.query(
        DbTable.sensorReadings,
        where: '${SensorReadingColumn.tankId} = ?',
        whereArgs: [tankId],
        orderBy: '${SensorReadingColumn.recordedAt} DESC',
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return SensorReadingModel.fromMap(rows.first);
    } on DatabaseException catch (error) {
      throw CacheException('Could not read the latest reading: $error');
    }
  }

  /// Past readings, newest first.
  Future<List<SensorReadingModel>> getHistory({
    required String tankId,
    int limit = AppLimits.historyPageSize,
    int offset = 0,
    DateTime? recordedFrom,
    DateTime? recordedUntil,
    bool sensorOriginOnly = false,
    List<String>? recordKinds,
  }) async {
    await _ensureReady();
    final db = _database;

    if (db == null) {
      final rows =
          _fallbackRows.where((row) {
            if (row.tankId != tankId) return false;
            if (sensorOriginOnly && row.origin != ReadingOrigin.sensor) {
              return false;
            }
            if (recordKinds != null &&
                recordKinds.isNotEmpty &&
                !recordKinds.contains(row.recordKind)) {
              return false;
            }
            if (recordedFrom != null && row.recordedAt.isBefore(recordedFrom)) {
              return false;
            }
            if (recordedUntil != null &&
                !row.recordedAt.isBefore(recordedUntil)) {
              return false;
            }
            return true;
          }).toList()..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
      return rows.skip(offset).take(limit).toList();
    }

    try {
      final where = <String>['${SensorReadingColumn.tankId} = ?'];
      final whereArgs = <Object>[tankId];
      if (recordedFrom != null) {
        where.add('${SensorReadingColumn.recordedAt} >= ?');
        whereArgs.add(DateTimeHelper.toStorage(recordedFrom));
      }
      if (recordedUntil != null) {
        where.add('${SensorReadingColumn.recordedAt} < ?');
        whereArgs.add(DateTimeHelper.toStorage(recordedUntil));
      }
      if (sensorOriginOnly) {
        where.add('${SensorReadingColumn.origin} = ?');
        whereArgs.add(ReadingOrigin.sensor);
      }
      if (recordKinds != null && recordKinds.isNotEmpty) {
        final placeholders = List.filled(recordKinds.length, '?').join(', ');
        where.add('${SensorReadingColumn.recordKind} IN ($placeholders)');
        whereArgs.addAll(recordKinds);
      }

      final rows = await db.query(
        DbTable.sensorReadings,
        where: where.join(' AND '),
        whereArgs: whereArgs,
        orderBy: '${SensorReadingColumn.recordedAt} DESC',
        limit: limit,
        offset: offset,
      );
      return rows.map(SensorReadingModel.fromMap).toList();
    } on DatabaseException catch (error) {
      throw CacheException('Could not read the reading history: $error');
    }
  }

  /// Rows that have not reached Firebase yet.
  Future<List<SensorReadingModel>> getPending({int limit = 100}) async {
    await _ensureReady();
    final db = _database;

    if (db == null) {
      return _fallbackRows
          .where((row) => row.syncStatus == SyncStatus.pending)
          .take(limit)
          .toList();
    }

    try {
      final rows = await db.query(
        DbTable.sensorReadings,
        where: '${SensorReadingColumn.syncStatus} = ?',
        whereArgs: [SyncStatusValue.pending],
        orderBy: '${SensorReadingColumn.recordedAt} ASC',
        limit: limit,
      );
      return rows.map(SensorReadingModel.fromMap).toList();
    } on DatabaseException catch (error) {
      throw CacheException('Could not read pending readings: $error');
    }
  }

  Future<int> pendingCount() async {
    await _ensureReady();
    final db = _database;

    if (db == null) {
      return _fallbackRows
          .where((row) => row.syncStatus == SyncStatus.pending)
          .length;
    }

    try {
      final count = Sqflite.firstIntValue(
        await db.rawQuery(
          'SELECT COUNT(*) FROM ${DbTable.sensorReadings} '
          'WHERE ${SensorReadingColumn.syncStatus} = ?',
          [SyncStatusValue.pending],
        ),
      );
      return count ?? 0;
    } on DatabaseException catch (error) {
      throw CacheException('Could not count pending readings: $error');
    }
  }

  /// Flags rows as uploaded and clears them from the sync queue.
  Future<void> markSynced(List<String> uuids) async {
    if (uuids.isEmpty) return;
    await _ensureReady();
    final db = _database;

    if (db == null) {
      for (var i = 0; i < _fallbackRows.length; i++) {
        final current = _fallbackRows[i];
        if (!uuids.contains(current.uuid)) continue;
        _fallbackRows[i] = SensorReadingModel(
          id: current.id,
          uuid: current.uuid,
          tankId: current.tankId,
          temperature: current.temperature,
          ph: current.ph,
          turbidity: current.turbidity,
          waterLevel: current.waterLevel,
          recordedAt: current.recordedAt,
          syncStatus: SyncStatus.synced,
          recordKind: current.recordKind,
          origin: current.origin,
        );
      }
      return;
    }

    // `?, ?, ?` placeholders keep the query parameterised rather than building
    // SQL by string concatenation.
    final placeholders = List.filled(uuids.length, '?').join(', ');

    try {
      await db.transaction((txn) async {
        await txn.update(
          DbTable.sensorReadings,
          {SensorReadingColumn.syncStatus: SyncStatusValue.synced},
          where: '${SensorReadingColumn.uuid} IN ($placeholders)',
          whereArgs: uuids,
        );
        await txn.delete(
          DbTable.syncQueue,
          where: '${SyncQueueColumn.recordUuid} IN ($placeholders)',
          whereArgs: uuids,
        );
      });
    } on DatabaseException catch (error) {
      throw CacheException('Could not update sync status: $error');
    }
  }

  /// Inserts an hourly or research document that already lives in Firestore.
  ///
  /// Returns false when [reading.uuid] is already stored, so a retry cannot
  /// create a second row or replace the saved measurement.
  Future<bool> insertArchive(SensorReadingModel reading) async {
    await _ensureReady();
    final db = _database;
    final stored = SensorReadingModel(
      id: reading.id,
      uuid: reading.uuid,
      tankId: reading.tankId,
      temperature: reading.temperature,
      ph: reading.ph,
      turbidity: reading.turbidity,
      waterLevel: reading.waterLevel,
      recordedAt: reading.recordedAt,
      syncStatus: SyncStatus.synced,
      recordKind: reading.recordKind,
      origin: reading.origin,
    );

    if (db == null) {
      if (_fallbackRows.any((row) => row.uuid == stored.uuid)) return false;
      _fallbackRows.add(stored);
      return true;
    }

    try {
      final id = await db.insert(
        DbTable.sensorReadings,
        stored.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      return id != 0;
    } on DatabaseException catch (error) {
      throw CacheException('Could not save the archive reading: $error');
    }
  }

  /// Keeps one current snapshot per tank for the dashboard.
  ///
  /// The uuid is stable (`live_{tankId}`), so each new live value replaces
  /// that single row instead of growing the history.
  Future<SensorReadingModel> upsertLive(SensorReadingModel reading) async {
    await _ensureReady();
    final db = _database;
    final stored = SensorReadingModel(
      uuid: reading.uuid,
      tankId: reading.tankId,
      temperature: reading.temperature,
      ph: reading.ph,
      turbidity: reading.turbidity,
      waterLevel: reading.waterLevel,
      recordedAt: reading.recordedAt,
      syncStatus: SyncStatus.synced,
      recordKind: ReadingRecordKind.live,
      origin: reading.origin,
    );

    if (db == null) {
      final index = _fallbackRows.indexWhere((row) => row.uuid == stored.uuid);
      if (index >= 0) {
        _fallbackRows[index] = stored;
      } else {
        _fallbackRows.add(stored);
      }
      return stored;
    }

    try {
      final id = await db.insert(
        DbTable.sensorReadings,
        stored.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return SensorReadingModel(
        id: id,
        uuid: stored.uuid,
        tankId: stored.tankId,
        temperature: stored.temperature,
        ph: stored.ph,
        turbidity: stored.turbidity,
        waterLevel: stored.waterLevel,
        recordedAt: stored.recordedAt,
        syncStatus: stored.syncStatus,
        recordKind: stored.recordKind,
        origin: stored.origin,
      );
    } on DatabaseException catch (error) {
      throw CacheException('Could not update the live reading: $error');
    }
  }

  /// Removes every reading. Used by the "clear local data" setting.
  Future<void> deleteAll() async {
    await _ensureReady();
    final db = _database;

    if (db == null) {
      _fallbackRows.clear();
      return;
    }

    await db.delete(DbTable.sensorReadings);
    await db.delete(DbTable.syncQueue);
  }
}
