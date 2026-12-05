/// Names and version of the local SQLite database.
///
/// Column names are declared as constants so that data sources never rely on
/// magic strings, which is the most common source of silent SQLite bugs.
class DatabaseConfig {
  const DatabaseConfig._();

  static const String fileName = 'icas_local.db';

  /// Bump this whenever a table definition changes, then handle the change
  /// inside `SqliteDatabase._onUpgrade`.
  static const int version = 3;
}

/// Table names.
class DbTable {
  const DbTable._();

  static const String sensorReadings = 'sensor_readings';
  static const String alerts = 'alerts';
  static const String chatMessages = 'chat_messages';
  static const String tanks = 'tanks';
  static const String syncQueue = 'sync_queue';
}

/// Columns of [DbTable.sensorReadings].
class SensorReadingColumn {
  const SensorReadingColumn._();

  static const String id = 'id';
  static const String uuid = 'uuid';
  static const String tankId = 'tank_id';
  static const String temperature = 'temperature';
  static const String ph = 'ph';
  static const String turbidity = 'turbidity';
  static const String waterLevel = 'water_level';
  static const String recordedAt = 'recorded_at';
  static const String syncStatus = 'sync_status';
  static const String recordKind = 'record_kind';
  static const String origin = 'origin';
}

/// Columns of [DbTable.alerts].
class AlertColumn {
  const AlertColumn._();

  static const String id = 'id';
  static const String uuid = 'uuid';
  static const String tankId = 'tank_id';
  static const String type = 'type';
  static const String severity = 'severity';
  static const String title = 'title';
  static const String message = 'message';
  static const String recommendation = 'recommendation';
  static const String createdAt = 'created_at';
  static const String isRead = 'is_read';
  static const String syncStatus = 'sync_status';
}

/// Columns of [DbTable.chatMessages].
class ChatMessageColumn {
  const ChatMessageColumn._();

  static const String id = 'id';
  static const String uuid = 'uuid';
  static const String sender = 'sender';
  static const String text = 'text';
  static const String createdAt = 'created_at';
}

/// Columns of [DbTable.tanks].
class TankColumn {
  const TankColumn._();

  static const String id = 'id';
  static const String tankId = 'tank_id';
  static const String name = 'name';
  static const String deviceId = 'device_id';
  static const String createdAt = 'created_at';
}

/// Columns of [DbTable.syncQueue].
///
/// The queue records *what* needs uploading rather than duplicating the data,
/// so a row is simply a table name plus the uuid of the affected record.
class SyncQueueColumn {
  const SyncQueueColumn._();

  static const String id = 'id';
  static const String targetTable = 'target_table';
  static const String recordUuid = 'record_uuid';
  static const String operation = 'operation';
  static const String attemptCount = 'attempt_count';
  static const String queuedAt = 'queued_at';
}

/// Values stored in the `sync_status` columns.
class SyncStatusValue {
  const SyncStatusValue._();

  static const String pending = 'pending';
  static const String synced = 'synced';
  static const String failed = 'failed';
}

/// Where a stored reading came from.
///
/// Research export keeps [sensor] rows and leaves [demo] rows out, so prototype
/// history cannot be presented as measured water-quality data.
class ReadingOrigin {
  const ReadingOrigin._();

  static const String sensor = 'sensor';
  static const String demo = 'demo';
}
