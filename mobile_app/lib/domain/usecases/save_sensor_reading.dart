import '../entities/sensor_reading.dart';
import '../repositories/sensor_repository.dart';

/// Writes a reading to the local database.
///
/// This is the single entry point for new sensor data, no matter where it came
/// from: the simulated feed today, the real MQTT broker later, or a manual
/// entry by the farmer. Because everything funnels through here, the
/// offline-first guarantee only has to be implemented once.
class SaveSensorReading {
  const SaveSensorReading(this._repository);

  final SensorRepository _repository;

  Future<SensorReading> call(SensorReading reading) =>
      _repository.saveReading(reading);
}
