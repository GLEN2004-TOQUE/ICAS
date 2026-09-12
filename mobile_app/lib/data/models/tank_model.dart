import '../../core/constants/database_constants.dart';
import '../../core/utils/date_time_helper.dart';
import '../../domain/entities/tank.dart';

/// Serialisation layer for [Tank].
class TankModel extends Tank {
  const TankModel({
    super.id,
    required super.tankId,
    required super.name,
    super.deviceId,
    required super.createdAt,
  });

  factory TankModel.fromEntity(Tank tank) {
    return TankModel(
      id: tank.id,
      tankId: tank.tankId,
      name: tank.name,
      deviceId: tank.deviceId,
      createdAt: tank.createdAt,
    );
  }

  factory TankModel.fromMap(Map<String, Object?> map) {
    return TankModel(
      id: map[TankColumn.id] as int?,
      tankId: map[TankColumn.tankId] as String? ?? '',
      name: map[TankColumn.name] as String? ?? '',
      deviceId: map[TankColumn.deviceId] as String?,
      createdAt: DateTimeHelper.fromStorage(
        map[TankColumn.createdAt] as String?,
      ),
    );
  }

  Map<String, Object?> toMap() {
    return {
      TankColumn.tankId: tankId,
      TankColumn.name: name,
      TankColumn.deviceId: deviceId,
      TankColumn.createdAt: DateTimeHelper.toStorage(createdAt),
    };
  }

  /// Document for `tanks/{tankId}`.
  Map<String, dynamic> toFirestore() {
    return {
      'tank_id': tankId,
      'name': name,
      'device_id': deviceId,
      'created_at': createdAt.toUtc().toIso8601String(),
    };
  }
}
