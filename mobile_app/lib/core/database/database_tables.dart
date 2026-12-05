import '../constants/database_constants.dart';

/// The SQL that defines the ICAS local database.
///
/// Design notes for the thesis:
///
/// * Every syncable table has a `uuid` column. The integer `id` is local to
///   this phone, but the `uuid` is generated on the device and reused as the
///   Firestore document id, so a record uploaded twice cannot be duplicated.
/// * Timestamps are ISO-8601 `TEXT` in UTC because SQLite has no date type.
/// * Booleans are stored as `INTEGER` 0/1 for the same reason.
/// * `sync_status` is a plain `TEXT` holding `pending`, `synced` or `failed`.
class DatabaseTables {
  const DatabaseTables._();

  static const String createSensorReadings =
      '''
    CREATE TABLE ${DbTable.sensorReadings} (
      ${SensorReadingColumn.id}          INTEGER PRIMARY KEY AUTOINCREMENT,
      ${SensorReadingColumn.uuid}        TEXT    NOT NULL UNIQUE,
      ${SensorReadingColumn.tankId}      TEXT    NOT NULL,
      ${SensorReadingColumn.temperature} REAL    NOT NULL,
      ${SensorReadingColumn.ph}          REAL    NOT NULL,
      ${SensorReadingColumn.turbidity}   REAL    NOT NULL,
      ${SensorReadingColumn.waterLevel}  REAL    NOT NULL,
      ${SensorReadingColumn.recordedAt}  TEXT    NOT NULL,
      ${SensorReadingColumn.syncStatus}  TEXT    NOT NULL
                                         DEFAULT '${SyncStatusValue.pending}',
      ${SensorReadingColumn.recordKind}  TEXT    NOT NULL
                                         DEFAULT 'live',
      ${SensorReadingColumn.origin}      TEXT    NOT NULL
                                         DEFAULT '${ReadingOrigin.sensor}'
    )
  ''';

  static const String createAlerts =
      '''
    CREATE TABLE ${DbTable.alerts} (
      ${AlertColumn.id}             INTEGER PRIMARY KEY AUTOINCREMENT,
      ${AlertColumn.uuid}           TEXT    NOT NULL UNIQUE,
      ${AlertColumn.tankId}         TEXT    NOT NULL,
      ${AlertColumn.type}           TEXT    NOT NULL,
      ${AlertColumn.severity}       TEXT    NOT NULL,
      ${AlertColumn.title}          TEXT    NOT NULL,
      ${AlertColumn.message}        TEXT    NOT NULL,
      ${AlertColumn.recommendation} TEXT,
      ${AlertColumn.createdAt}      TEXT    NOT NULL,
      ${AlertColumn.isRead}         INTEGER NOT NULL DEFAULT 0,
      ${AlertColumn.syncStatus}     TEXT    NOT NULL
                                    DEFAULT '${SyncStatusValue.pending}'
    )
  ''';

  static const String createChatMessages =
      '''
    CREATE TABLE ${DbTable.chatMessages} (
      ${ChatMessageColumn.id}        INTEGER PRIMARY KEY AUTOINCREMENT,
      ${ChatMessageColumn.uuid}      TEXT    NOT NULL UNIQUE,
      ${ChatMessageColumn.sender}    TEXT    NOT NULL,
      ${ChatMessageColumn.text}      TEXT    NOT NULL,
      ${ChatMessageColumn.createdAt} TEXT    NOT NULL
    )
  ''';

  static const String createTanks =
      '''
    CREATE TABLE ${DbTable.tanks} (
      ${TankColumn.id}        INTEGER PRIMARY KEY AUTOINCREMENT,
      ${TankColumn.tankId}    TEXT NOT NULL UNIQUE,
      ${TankColumn.name}      TEXT NOT NULL,
      ${TankColumn.deviceId}  TEXT,
      ${TankColumn.createdAt} TEXT NOT NULL
    )
  ''';

  static const String createSyncQueue =
      '''
    CREATE TABLE ${DbTable.syncQueue} (
      ${SyncQueueColumn.id}           INTEGER PRIMARY KEY AUTOINCREMENT,
      ${SyncQueueColumn.targetTable}  TEXT    NOT NULL,
      ${SyncQueueColumn.recordUuid}   TEXT    NOT NULL,
      ${SyncQueueColumn.operation}    TEXT    NOT NULL DEFAULT 'insert',
      ${SyncQueueColumn.attemptCount} INTEGER NOT NULL DEFAULT 0,
      ${SyncQueueColumn.queuedAt}     TEXT    NOT NULL
    )
  ''';

  /// Indexes for the two queries the app runs most often: "newest reading for
  /// this tank" and "everything still waiting to upload".
  static const String indexReadingsRecordedAt =
      '''
    CREATE INDEX idx_readings_tank_time
      ON ${DbTable.sensorReadings}
         (${SensorReadingColumn.tankId}, ${SensorReadingColumn.recordedAt} DESC)
  ''';

  static const String indexReadingsSyncStatus =
      '''
    CREATE INDEX idx_readings_sync
      ON ${DbTable.sensorReadings} (${SensorReadingColumn.syncStatus})
  ''';

  static const String indexAlertsCreatedAt =
      '''
    CREATE INDEX idx_alerts_tank_time
      ON ${DbTable.alerts}
         (${AlertColumn.tankId}, ${AlertColumn.createdAt} DESC)
  ''';

  /// Executed in order when the database file is first created.
  static const List<String> all = [
    createSensorReadings,
    createAlerts,
    createChatMessages,
    createTanks,
    createSyncQueue,
    indexReadingsRecordedAt,
    indexReadingsSyncStatus,
    indexAlertsCreatedAt,
  ];
}
