/// What the camera currently believes the crayfish are doing.
///
/// Nothing detects these yet. The values are fixed now so the dashboard,
/// the molting screen and the future YOLO model share one vocabulary.
enum CrayfishActivity {
  normalActivity,
  lowMovement,
  possibleMolting,
  moltingDetected;

  String get label => switch (this) {
        CrayfishActivity.normalActivity => 'Normal Activity',
        CrayfishActivity.lowMovement => 'Low Movement',
        CrayfishActivity.possibleMolting => 'Possible Molting',
        CrayfishActivity.moltingDetected => 'Molting Detected',
      };

  /// Plain-language explanation for a non-technical reader.
  String get description => switch (this) {
        CrayfishActivity.normalActivity =>
          'The crayfish are moving and feeding normally.',
        CrayfishActivity.lowMovement =>
          'Movement is below the usual level. Keep observing the tank.',
        CrayfishActivity.possibleMolting =>
          'Behaviour suggests a moult may be starting. Avoid disturbing the tank.',
        CrayfishActivity.moltingDetected =>
          'A moult was detected. Do not handle the crayfish and keep water '
              'conditions stable until the new shell hardens.',
      };

  /// Molting animals are soft-shelled and vulnerable, so these two states
  /// deserve extra attention in the UI.
  bool get needsAttention =>
      this == CrayfishActivity.possibleMolting ||
      this == CrayfishActivity.moltingDetected;

  static CrayfishActivity fromStorage(String? value) {
    return CrayfishActivity.values.firstWhere(
      (activity) => activity.name == value,
      orElse: () => CrayfishActivity.normalActivity,
    );
  }
}

/// One observation produced by the future camera / YOLO pipeline.
class MoltingEvent {
  const MoltingEvent({
    this.id,
    required this.uuid,
    required this.tankId,
    required this.activity,
    required this.detectedAt,
    this.confidence,
    this.imagePath,
    this.notes,
  });

  final int? id;
  final String uuid;
  final String tankId;
  final CrayfishActivity activity;
  final DateTime detectedAt;

  /// Model confidence between 0 and 1. Null for manual observations.
  final double? confidence;

  /// Local path to the captured frame. Null until the camera is implemented.
  final String? imagePath;

  /// Free-text note, either from the farmer or from the Python AI.
  final String? notes;

  /// Confidence rendered as a percentage, or null when unknown.
  String? get confidenceLabel => confidence == null
      ? null
      : '${(confidence! * 100).toStringAsFixed(0)}% confidence';

  @override
  bool operator ==(Object other) => other is MoltingEvent && other.uuid == uuid;

  @override
  int get hashCode => uuid.hashCode;
}
