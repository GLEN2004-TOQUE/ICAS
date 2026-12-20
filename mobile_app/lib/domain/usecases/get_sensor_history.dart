import '../../core/constants/app_constants.dart';
import '../entities/sensor_reading.dart';
import '../repositories/sensor_repository.dart';

/// Loads past readings for the history screen, newest first.
class GetSensorHistory {
  const GetSensorHistory(this._repository);

  final SensorRepository _repository;

  Future<List<SensorReading>> call(
    String tankId, {
    int limit = AppLimits.historyPageSize,
    int offset = 0,
    DateTime? recordedFrom,
    DateTime? recordedUntil,
    bool sensorOriginOnly = false,
    List<String>? recordKinds,
  }) {
    return _repository.getHistory(
      tankId: tankId,
      limit: limit,
      offset: offset,
      recordedFrom: recordedFrom,
      recordedUntil: recordedUntil,
      sensorOriginOnly: sensorOriginOnly,
      recordKinds: recordKinds,
    );
  }
}
