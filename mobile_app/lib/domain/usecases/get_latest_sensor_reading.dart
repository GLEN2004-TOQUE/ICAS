import '../entities/sensor_reading.dart';
import '../repositories/sensor_repository.dart';

/// Fetches the most recent reading for a tank.
///
/// Use cases are single-purpose objects with one `call` method. They look thin
/// here on purpose: they name the app's capabilities, keep the widgets away
/// from the repository interface, and give the future Python-AI rules an
/// obvious place to hook in without touching the UI.
class GetLatestSensorReading {
  const GetLatestSensorReading(this._repository);

  final SensorRepository _repository;

  Future<SensorReading?> call(String tankId) =>
      _repository.getLatestReading(tankId);
}
