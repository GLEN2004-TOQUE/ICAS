import 'package:uuid/uuid.dart';

import '../../domain/entities/molting_event.dart';

/// Serialisation layer for [MoltingEvent].
///
/// There is no `molting_events` SQLite table yet: nothing produces these
/// events until the camera and YOLO model exist, so creating the table now
/// would mean shipping an empty schema and a migration later. The conversion
/// methods are written in advance because the payload contract with the Python
/// side can be agreed today.
class MoltingEventModel extends MoltingEvent {
  const MoltingEventModel({
    super.id,
    required super.uuid,
    required super.tankId,
    required super.activity,
    required super.detectedAt,
    super.confidence,
    super.imagePath,
    super.notes,
  });

  static final Uuid _uuidGenerator = const Uuid();

  factory MoltingEventModel.fromEntity(MoltingEvent event) {
    return MoltingEventModel(
      id: event.id,
      uuid: event.uuid,
      tankId: event.tankId,
      activity: event.activity,
      detectedAt: event.detectedAt,
      confidence: event.confidence,
      imagePath: event.imagePath,
      notes: event.notes,
    );
  }

  /// Builds an event from the payload the Python YOLO service will publish.
  ///
  /// ```json
  /// {
  ///   "tank_id": "tank_001",
  ///   "activity": "moltingDetected",
  ///   "confidence": 0.87,
  ///   "image_path": "/captures/2026-09-12T07-24-00.jpg",
  ///   "notes": "Shed exoskeleton visible near the shelter.",
  ///   "timestamp": "2026-09-12T07:24:00Z"
  /// }
  /// ```
  factory MoltingEventModel.fromMqttPayload(Map<String, dynamic> payload) {
    final rawConfidence = payload['confidence'];
    return MoltingEventModel(
      uuid: payload['uuid'] as String? ?? _uuidGenerator.v4(),
      tankId: payload['tank_id'] as String? ?? '',
      activity: CrayfishActivity.fromStorage(payload['activity'] as String?),
      detectedAt:
          DateTime.tryParse(payload['timestamp'] as String? ?? '') ??
          DateTime.now(),
      confidence: rawConfidence is num ? rawConfidence.toDouble() : null,
      imagePath: payload['image_path'] as String?,
      notes: payload['notes'] as String?,
    );
  }

  /// Creates an observation on this device.
  factory MoltingEventModel.create({
    required String tankId,
    required CrayfishActivity activity,
    DateTime? detectedAt,
    double? confidence,
    String? imagePath,
    String? notes,
  }) {
    return MoltingEventModel(
      uuid: _uuidGenerator.v4(),
      tankId: tankId,
      activity: activity,
      detectedAt: detectedAt ?? DateTime.now(),
      confidence: confidence,
      imagePath: imagePath,
      notes: notes,
    );
  }

  /// Document for `tanks/{tankId}/molting_events/{uuid}`.
  Map<String, dynamic> toFirestore() {
    return {
      'uuid': uuid,
      'tank_id': tankId,
      'activity': activity.name,
      'confidence': confidence,
      'image_path': imagePath,
      'notes': notes,
      'detected_at': detectedAt.toUtc().toIso8601String(),
    };
  }
}
