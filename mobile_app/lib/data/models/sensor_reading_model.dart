import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/database_constants.dart';
import '../../core/errors/exceptions.dart';
import '../../core/utils/date_time_helper.dart';
import '../../domain/entities/sensor_reading.dart';

/// Serialisation layer for [SensorReading].
///
/// The model extends the entity instead of duplicating its fields, so business
/// logic such as `overallStatus` is written once in the domain layer and is
/// automatically available here. This class only knows how to convert to and
/// from the three outside formats ICAS deals with: SQLite rows, MQTT payloads
/// and Firestore documents.
class SensorReadingModel extends SensorReading {
  const SensorReadingModel({
    super.id,
    required super.uuid,
    required super.tankId,
    required super.temperature,
    required super.ph,
    required super.turbidity,
    required super.waterLevel,
    required super.recordedAt,
    super.syncStatus,
    super.recordKind,
    this.origin = ReadingOrigin.sensor,
  });

  /// [ReadingOrigin.sensor] for a measured row, [ReadingOrigin.demo] for the
  /// prototype seed. Research export reads this and drops demo rows.
  final String origin;

  /// `final` rather than `const`: whether `Uuid()` is a const constructor has
  /// changed between major versions of the package.
  static final Uuid _uuidGenerator = const Uuid();

  /// Wraps a domain entity so it can be persisted.
  factory SensorReadingModel.fromEntity(SensorReading reading) {
    return SensorReadingModel(
      id: reading.id,
      uuid: reading.uuid,
      tankId: reading.tankId,
      temperature: reading.temperature,
      ph: reading.ph,
      turbidity: reading.turbidity,
      waterLevel: reading.waterLevel,
      recordedAt: reading.recordedAt,
      syncStatus: reading.syncStatus,
      recordKind: reading.recordKind,
      origin: reading is SensorReadingModel
          ? reading.origin
          : ReadingOrigin.sensor,
    );
  }

  /// Builds a reading from a SQLite row.
  factory SensorReadingModel.fromMap(Map<String, Object?> map) {
    return SensorReadingModel(
      id: map[SensorReadingColumn.id] as int?,
      uuid: map[SensorReadingColumn.uuid] as String? ?? '',
      tankId: map[SensorReadingColumn.tankId] as String? ?? '',
      temperature: _toDouble(map[SensorReadingColumn.temperature]),
      ph: _toDouble(map[SensorReadingColumn.ph]),
      turbidity: _toDouble(map[SensorReadingColumn.turbidity]),
      waterLevel: _toDouble(map[SensorReadingColumn.waterLevel]),
      recordedAt: DateTimeHelper.fromStorage(
        map[SensorReadingColumn.recordedAt] as String?,
      ),
      syncStatus: _syncStatusFromStorage(
        map[SensorReadingColumn.syncStatus] as String?,
      ),
      recordKind:
          map[SensorReadingColumn.recordKind] as String? ??
          ReadingRecordKind.live,
      origin: map[SensorReadingColumn.origin] as String? ?? ReadingOrigin.sensor,
    );
  }

  /// Builds a reading from the JSON the ESP32 publishes over MQTT.
  ///
  /// Expected payload:
  /// ```json
  /// {
  ///   "device_id": "esp32_001",
  ///   "tank_id": "tank_001",
  ///   "temperature": 25.4,
  ///   "ph": 7.2,
  ///   "turbidity": 18.5,
  ///   "water_level": 42.3,
  ///   "timestamp": "2026-09-12T07:24:00Z"
  /// }
  /// ```
  ///
  /// A brand-new uuid is generated here because the ESP32 does not send one;
  /// the phone is the first place this reading is ever given an identity.
  factory SensorReadingModel.fromMqttPayload(Map<String, dynamic> payload) {
    final tankId = payload['tank_id'] as String?;
    if (tankId == null || tankId.isEmpty) {
      throw const ParsingException('MQTT payload is missing "tank_id".');
    }

    return SensorReadingModel(
      uuid: _uuidGenerator.v4(),
      tankId: tankId,
      temperature: _toDouble(payload['temperature']),
      ph: _toDouble(payload['ph']),
      turbidity: _toDouble(payload['turbidity']),
      waterLevel: _toDouble(payload['water_level']),
      recordedAt:
          DateTime.tryParse(payload['timestamp'] as String? ?? '') ??
          DateTime.now(),
      syncStatus: SyncStatus.pending,
      recordKind: ReadingRecordKind.live,
    );
  }

  /// Creates a reading measured right now, used by the mock seed data.
  factory SensorReadingModel.create({
    required String tankId,
    required double temperature,
    required double ph,
    required double turbidity,
    required double waterLevel,
    DateTime? recordedAt,
    SyncStatus syncStatus = SyncStatus.pending,
  }) {
    return SensorReadingModel(
      uuid: _uuidGenerator.v4(),
      tankId: tankId,
      temperature: temperature,
      ph: ph,
      turbidity: turbidity,
      waterLevel: waterLevel,
      recordedAt: recordedAt ?? DateTime.now(),
      syncStatus: syncStatus,
      recordKind: ReadingRecordKind.live,
      origin: ReadingOrigin.demo,
    );
  }

  /// Converts to a SQLite row.
  ///
  /// `id` is deliberately omitted so SQLite assigns it via AUTOINCREMENT.
  Map<String, Object?> toMap() {
    return {
      SensorReadingColumn.uuid: uuid,
      SensorReadingColumn.tankId: tankId,
      SensorReadingColumn.temperature: temperature,
      SensorReadingColumn.ph: ph,
      SensorReadingColumn.turbidity: turbidity,
      SensorReadingColumn.waterLevel: waterLevel,
      SensorReadingColumn.recordedAt: DateTimeHelper.toStorage(recordedAt),
      SensorReadingColumn.syncStatus: syncStatusToStorage(syncStatus),
      SensorReadingColumn.recordKind: recordKind,
      SensorReadingColumn.origin: origin,
    };
  }

  /// Builds a reading from a Firestore tank or history document.
  ///
  /// The ESP32 writes the live document at `tanks/{tankId}` using `timestamp`.
  /// History rows uploaded by the phone use `recorded_at`.
  factory SensorReadingModel.fromFirestore(
    Map<String, dynamic> data, {
    String? id,
    String recordKind = ReadingRecordKind.hourly,
  }) {
    final tankId = data['tank_id'] as String? ?? '';
    if (tankId.isEmpty) {
      throw const ParsingException('Firestore document is missing "tank_id".');
    }

    final storedKind = data['record_kind'];
    final kind = storedKind is String && storedKind.isNotEmpty
        ? storedKind
        : recordKind;

    return SensorReadingModel(
      uuid: data['uuid'] as String? ?? id ?? _uuidGenerator.v4(),
      tankId: tankId,
      temperature: _toDouble(data['temperature']),
      ph: _toDouble(data['ph']),
      turbidity: _toDouble(data['turbidity']),
      waterLevel: _toDouble(data['water_level']),
      recordedAt: _dateFromFirestore(data),
      syncStatus: SyncStatus.synced,
      recordKind: kind,
    );
  }

  /// Converts to the document written to `tanks/{tankId}/readings/{uuid}`.
  Map<String, dynamic> toFirestore() {
    return {
      'uuid': uuid,
      'tank_id': tankId,
      'temperature': temperature,
      'ph': ph,
      'turbidity': turbidity,
      'water_level': waterLevel,
      'recorded_at': recordedAt.toUtc().toIso8601String(),
      'record_kind': recordKind,
    };
  }

  static String syncStatusToStorage(SyncStatus status) => switch (status) {
    SyncStatus.pending => SyncStatusValue.pending,
    SyncStatus.synced => SyncStatusValue.synced,
    SyncStatus.failed => SyncStatusValue.failed,
  };

  static SyncStatus _syncStatusFromStorage(String? value) => switch (value) {
    SyncStatusValue.synced => SyncStatus.synced,
    SyncStatusValue.failed => SyncStatus.failed,
    _ => SyncStatus.pending,
  };

  /// SQLite returns `REAL` as double, but JSON may deliver an int, so both are
  /// accepted and anything unusable becomes 0 rather than crashing the app.
  static double _toDouble(Object? value) {
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }

  static DateTime _dateFromFirestore(Map<String, dynamic> data) {
    final raw = data['recorded_at'] ?? data['timestamp'];
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) {
      final parsed = DateTime.tryParse(raw);
      if (parsed != null) return parsed;
    }
    throw const ParsingException(
      'Firestore document is missing a valid timestamp.',
    );
  }
}
