import 'package:uuid/uuid.dart';

import '../../core/constants/database_constants.dart';
import '../../core/utils/date_time_helper.dart';
import '../../domain/entities/alert.dart';

/// Serialisation layer for [Alert].
class AlertModel extends Alert {
  const AlertModel({
    super.id,
    required super.uuid,
    required super.tankId,
    required super.type,
    required super.severity,
    required super.title,
    required super.message,
    super.recommendation,
    required super.createdAt,
    super.isRead,
  });

  static final Uuid _uuidGenerator = const Uuid();

  factory AlertModel.fromEntity(Alert alert) {
    return AlertModel(
      id: alert.id,
      uuid: alert.uuid,
      tankId: alert.tankId,
      type: alert.type,
      severity: alert.severity,
      title: alert.title,
      message: alert.message,
      recommendation: alert.recommendation,
      createdAt: alert.createdAt,
      isRead: alert.isRead,
    );
  }

  factory AlertModel.fromMap(Map<String, Object?> map) {
    return AlertModel(
      id: map[AlertColumn.id] as int?,
      uuid: map[AlertColumn.uuid] as String? ?? '',
      tankId: map[AlertColumn.tankId] as String? ?? '',
      type: AlertType.fromStorage(map[AlertColumn.type] as String?),
      severity: severityFromStorage(map[AlertColumn.severity] as String?),
      title: map[AlertColumn.title] as String? ?? '',
      message: map[AlertColumn.message] as String? ?? '',
      recommendation: map[AlertColumn.recommendation] as String?,
      createdAt: DateTimeHelper.fromStorage(
        map[AlertColumn.createdAt] as String?,
      ),
      // SQLite has no boolean type, so 1 means true.
      isRead: (map[AlertColumn.isRead] as int? ?? 0) == 1,
    );
  }

  /// Builds an alert delivered by the Python rule-based AI over MQTT.
  ///
  /// Expected payload on `icas/tank/001/alerts`:
  /// ```json
  /// {
  ///   "tank_id": "tank_001",
  ///   "type": "ph",
  ///   "severity": "warning",
  ///   "title": "pH Drifting Low",
  ///   "message": "pH has fallen to 6.3.",
  ///   "recommendation": "Check the buffer dosing and retest in one hour.",
  ///   "timestamp": "2026-09-12T07:24:00Z"
  /// }
  /// ```
  factory AlertModel.fromMqttPayload(Map<String, dynamic> payload) {
    return AlertModel(
      uuid: payload['uuid'] as String? ?? _uuidGenerator.v4(),
      tankId: payload['tank_id'] as String? ?? '',
      type: AlertType.fromStorage(payload['type'] as String?),
      severity: severityFromStorage(payload['severity'] as String?),
      title: payload['title'] as String? ?? 'Alert',
      message: payload['message'] as String? ?? '',
      recommendation: payload['recommendation'] as String?,
      createdAt:
          DateTime.tryParse(payload['timestamp'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  /// Creates a new alert on this device.
  factory AlertModel.create({
    required String tankId,
    required AlertType type,
    required AlertSeverity severity,
    required String title,
    required String message,
    String? recommendation,
    DateTime? createdAt,
    bool isRead = false,
  }) {
    return AlertModel(
      uuid: _uuidGenerator.v4(),
      tankId: tankId,
      type: type,
      severity: severity,
      title: title,
      message: message,
      recommendation: recommendation,
      createdAt: createdAt ?? DateTime.now(),
      isRead: isRead,
    );
  }

  Map<String, Object?> toMap() {
    return {
      AlertColumn.uuid: uuid,
      AlertColumn.tankId: tankId,
      AlertColumn.type: type.storageValue,
      AlertColumn.severity: severity.name,
      AlertColumn.title: title,
      AlertColumn.message: message,
      AlertColumn.recommendation: recommendation,
      AlertColumn.createdAt: DateTimeHelper.toStorage(createdAt),
      AlertColumn.isRead: isRead ? 1 : 0,
      AlertColumn.syncStatus: SyncStatusValue.pending,
    };
  }

  /// Document for `tanks/{tankId}/alerts/{uuid}`.
  Map<String, dynamic> toFirestore() {
    return {
      'uuid': uuid,
      'tank_id': tankId,
      'type': type.storageValue,
      'severity': severity.name,
      'title': title,
      'message': message,
      'recommendation': recommendation,
      'created_at': createdAt.toUtc().toIso8601String(),
      'is_read': isRead,
    };
  }

  static AlertSeverity severityFromStorage(String? value) {
    return AlertSeverity.values.firstWhere(
      (severity) => severity.name == value,
      orElse: () => AlertSeverity.info,
    );
  }
}
