/// How urgent an alert is.
enum AlertSeverity {
  info,
  warning,
  critical;

  String get label => switch (this) {
        AlertSeverity.info => 'INFO',
        AlertSeverity.warning => 'WARNING',
        AlertSeverity.critical => 'CRITICAL',
      };

  int get severityRank => switch (this) {
        AlertSeverity.info => 0,
        AlertSeverity.warning => 1,
        AlertSeverity.critical => 2,
      };
}

/// What the alert is about.
///
/// Stored as a string in SQLite so the Python rule-based AI can introduce new
/// types later without requiring a database migration; [AlertType.fromStorage]
/// maps anything unrecognised to [AlertType.system].
enum AlertType {
  temperature,
  ph,
  turbidity,
  waterLevel,
  molting,
  device,
  system;

  String get storageValue => name;

  String get label => switch (this) {
        AlertType.temperature => 'Temperature',
        AlertType.ph => 'pH Level',
        AlertType.turbidity => 'Turbidity',
        AlertType.waterLevel => 'Water Level',
        AlertType.molting => 'Molting',
        AlertType.device => 'Device',
        AlertType.system => 'System',
      };

  static AlertType fromStorage(String? value) {
    return AlertType.values.firstWhere(
      (type) => type.name == value,
      orElse: () => AlertType.system,
    );
  }
}

/// A notification raised either locally by ICAS or remotely by the Python AI.
class Alert {
  const Alert({
    this.id,
    required this.uuid,
    required this.tankId,
    required this.type,
    required this.severity,
    required this.title,
    required this.message,
    this.recommendation,
    required this.createdAt,
    this.isRead = false,
  });

  final int? id;
  final String uuid;
  final String tankId;
  final AlertType type;
  final AlertSeverity severity;

  /// Short headline, e.g. `Water Quality Normal`.
  final String title;

  /// Explanation of what was detected.
  final String message;

  /// Suggested action. Filled in by the Python rule-based AI; may be null for
  /// purely informational alerts.
  final String? recommendation;

  final DateTime createdAt;
  final bool isRead;

  bool get hasRecommendation =>
      recommendation != null && recommendation!.trim().isNotEmpty;

  Alert copyWith({
    int? id,
    String? uuid,
    String? tankId,
    AlertType? type,
    AlertSeverity? severity,
    String? title,
    String? message,
    String? recommendation,
    DateTime? createdAt,
    bool? isRead,
  }) {
    return Alert(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      tankId: tankId ?? this.tankId,
      type: type ?? this.type,
      severity: severity ?? this.severity,
      title: title ?? this.title,
      message: message ?? this.message,
      recommendation: recommendation ?? this.recommendation,
      createdAt: createdAt ?? this.createdAt,
      isRead: isRead ?? this.isRead,
    );
  }

  @override
  bool operator ==(Object other) => other is Alert && other.uuid == uuid;

  @override
  int get hashCode => uuid.hashCode;
}
