/// A single crayfish tank being monitored.
///
/// The prototype shows one tank, but the entity exists so multi-tank support
/// is a UI change later rather than a data-model rewrite.
class Tank {
  const Tank({
    this.id,
    required this.tankId,
    required this.name,
    this.deviceId,
    required this.createdAt,
  });

  final int? id;

  /// Logical identifier such as `tank_001`, also used in MQTT topics.
  final String tankId;

  /// Display name such as `Tank 01`.
  final String name;

  /// Identifier of the ESP32 attached to this tank, e.g. `esp32_001`.
  final String? deviceId;

  final DateTime createdAt;

  Tank copyWith({
    int? id,
    String? tankId,
    String? name,
    String? deviceId,
    DateTime? createdAt,
  }) {
    return Tank(
      id: id ?? this.id,
      tankId: tankId ?? this.tankId,
      name: name ?? this.name,
      deviceId: deviceId ?? this.deviceId,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) => other is Tank && other.tankId == tankId;

  @override
  int get hashCode => tankId.hashCode;
}
