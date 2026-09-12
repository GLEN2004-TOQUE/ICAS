import '../../core/constants/app_constants.dart';
import '../../core/constants/mqtt_topics.dart';
import '../../core/errors/exceptions.dart';
import '../../core/errors/failures.dart';
import '../../core/mqtt/mqtt_service.dart';
import '../../domain/entities/sensor_reading.dart';
import '../../domain/repositories/sensor_repository.dart';
import '../local/sensor_local_data_source.dart';
import '../models/sensor_reading_model.dart';
import '../remote/firebase_sensor_data_source.dart';

/// Offline-first implementation of [SensorRepository].
///
/// The rule this class enforces is simple and never bent: **SQLite is the
/// single source of truth for the UI.** Concretely,
///
///   ESP32 -> MQTT -> saveReading() -> SQLite -> UI
///
/// A reading coming off MQTT is written to the database *before* it is handed
/// to the widgets. The screen therefore cannot display a value that would be
/// lost on restart, and no screen ever reads from the network directly.
///
/// Uploading to Firebase is a separate, later step handled by
/// [syncPendingReadings], which is why losing internet changes nothing about
/// how the app behaves.
class SensorRepositoryImpl implements SensorRepository {
  SensorRepositoryImpl({
    required SensorLocalDataSource localDataSource,
    required FirebaseSensorDataSource remoteDataSource,
    required MqttService mqttService,
  })  : _local = localDataSource,
        _remote = remoteDataSource,
        _mqtt = mqttService;

  final SensorLocalDataSource _local;
  final FirebaseSensorDataSource _remote;
  final MqttService _mqtt;

  @override
  Future<SensorReading?> getLatestReading(String tankId) async {
    try {
      return await _local.getLatest(tankId);
    } on CacheException catch (error) {
      throw CacheFailure(error.message);
    }
  }

  @override
  Future<List<SensorReading>> getHistory({
    required String tankId,
    int limit = AppLimits.historyPageSize,
    int offset = 0,
  }) async {
    try {
      return await _local.getHistory(
        tankId: tankId,
        limit: limit,
        offset: offset,
      );
    } on CacheException catch (error) {
      throw CacheFailure(error.message);
    }
  }

  @override
  Future<SensorReading> saveReading(SensorReading reading) async {
    try {
      return await _local.insert(SensorReadingModel.fromEntity(reading));
    } on CacheException catch (error) {
      throw CacheFailure(error.message);
    }
  }

  @override
  Stream<SensorReading> watchReadings(String tankId) async* {
    final topic = MqttTopics.readings(MqttTopics.tankNumberFromId(tankId));

    await for (final message in _mqtt.messages) {
      if (message.topic != topic) continue;

      try {
        final reading = SensorReadingModel.fromMqttPayload(message.payload);
        // Persist first, then emit, so SQLite and the UI cannot disagree.
        yield await saveReading(reading);
      } on ParsingException {
        // One malformed payload must not terminate the live feed.
        continue;
      } on CacheFailure {
        // The database rejected the row; keep listening for the next reading.
        continue;
      }
    }
  }

  @override
  Future<int> pendingSyncCount() async {
    try {
      return await _local.pendingCount();
    } on CacheException catch (error) {
      throw CacheFailure(error.message);
    }
  }

  @override
  Future<int> syncPendingReadings() async {
    // Firebase has not been configured, so there is nowhere to upload to yet.
    // Returning 0 rather than throwing keeps the rows pending and lets the
    // settings screen show an honest "0 uploaded" instead of an error.
    if (!_remote.isConfigured) return 0;

    final pending = await _local.getPending();
    if (pending.isEmpty) return 0;

    try {
      await _remote.uploadBatch(pending);
      await _local.markSynced(pending.map((reading) => reading.uuid).toList());
      return pending.length;
    } on ServerException catch (error) {
      throw ServerFailure(error.message);
    } on CacheException catch (error) {
      throw CacheFailure(error.message);
    }
  }
}
