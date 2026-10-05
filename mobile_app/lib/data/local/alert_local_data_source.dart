import 'package:sqflite/sqflite.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/database_constants.dart';
import '../../core/database/sqlite_database.dart';
import '../../core/errors/exceptions.dart';
import '../mock/mock_data.dart';
import '../models/alert_model.dart';

/// Reads and writes alerts in the local SQLite database.
///
/// Follows the same seed-then-fallback pattern as [SensorLocalDataSource]:
/// demo alerts are inserted into an empty table, and if SQLite cannot be
/// opened the alerts are held in memory so the screen still works.
class AlertLocalDataSource {
  AlertLocalDataSource({String? tankId})
    : _tankId = tankId ?? TankDefaults.defaultTankId;

  final String _tankId;

  Database? _database;
  Future<void>? _ready;
  final List<AlertModel> _fallbackRows = [];

  bool get isUsingFallback => _database == null;

  Future<void> _ensureReady() => _ready ??= _initialise();

  Future<void> _initialise() async {
    try {
      final db = await SqliteDatabase.instance.database;
      _database = db;
      await _seedIfEmpty(db);
    } on Object {
      _database = null;
      if (_fallbackRows.isEmpty) {
        _fallbackRows.addAll(MockData.seedAlerts(tankId: _tankId));
      }
    }
  }

  Future<void> _seedIfEmpty(Database db) async {
    final existing = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM ${DbTable.alerts}'),
    );
    if (existing != null && existing > 0) return;

    final batch = db.batch();
    for (final alert in MockData.seedAlerts(tankId: _tankId)) {
      batch.insert(DbTable.alerts, alert.toMap());
    }
    await batch.commit(noResult: true);
  }

  /// Alerts for a tank, newest first.
  Future<List<AlertModel>> getAlerts({
    required String tankId,
    bool onlyUnread = false,
  }) async {
    await _ensureReady();
    final db = _database;

    if (db == null) {
      final rows =
          _fallbackRows
              .where(
                (row) => row.tankId == tankId && (!onlyUnread || !row.isRead),
              )
              .toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return rows;
    }

    try {
      final rows = await db.query(
        DbTable.alerts,
        where: onlyUnread
            ? '${AlertColumn.tankId} = ? AND ${AlertColumn.isRead} = 0'
            : '${AlertColumn.tankId} = ?',
        whereArgs: [tankId],
        orderBy: '${AlertColumn.createdAt} DESC',
      );
      return rows.map(AlertModel.fromMap).toList();
    } on DatabaseException catch (error) {
      throw CacheException('Could not read alerts: $error');
    }
  }

  Future<AlertModel> insert(AlertModel alert) async {
    await _ensureReady();
    final db = _database;

    if (db == null) {
      _fallbackRows.add(alert);
      return alert;
    }

    try {
      final id = await db.insert(
        DbTable.alerts,
        alert.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      return AlertModel.fromEntity(alert.copyWith(id: id));
    } on DatabaseException catch (error) {
      throw CacheException('Could not save the alert: $error');
    }
  }

  Future<void> markAsRead(String uuid) async {
    await _ensureReady();
    final db = _database;

    if (db == null) {
      final index = _fallbackRows.indexWhere((row) => row.uuid == uuid);
      if (index != -1) {
        _fallbackRows[index] = AlertModel.fromEntity(
          _fallbackRows[index].copyWith(isRead: true),
        );
      }
      return;
    }

    await db.update(
      DbTable.alerts,
      {AlertColumn.isRead: 1},
      where: '${AlertColumn.uuid} = ?',
      whereArgs: [uuid],
    );
  }

  Future<void> markAllAsRead(String tankId) async {
    await _ensureReady();
    final db = _database;

    if (db == null) {
      for (var i = 0; i < _fallbackRows.length; i++) {
        if (_fallbackRows[i].tankId == tankId) {
          _fallbackRows[i] = AlertModel.fromEntity(
            _fallbackRows[i].copyWith(isRead: true),
          );
        }
      }
      return;
    }

    await db.update(
      DbTable.alerts,
      {AlertColumn.isRead: 1},
      where: '${AlertColumn.tankId} = ?',
      whereArgs: [tankId],
    );
  }

  Future<int> unreadCount(String tankId) async {
    await _ensureReady();
    final db = _database;

    if (db == null) {
      return _fallbackRows
          .where((row) => row.tankId == tankId && !row.isRead)
          .length;
    }

    final count = Sqflite.firstIntValue(
      await db.rawQuery(
        'SELECT COUNT(*) FROM ${DbTable.alerts} '
        'WHERE ${AlertColumn.tankId} = ? AND ${AlertColumn.isRead} = 0',
        [tankId],
      ),
    );
    return count ?? 0;
  }

  Future<void> deleteAll() async {
    await _ensureReady();
    final db = _database;

    if (db == null) {
      _fallbackRows.clear();
      return;
    }
    await db.delete(DbTable.alerts);
  }
}
