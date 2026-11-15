import 'dart:async';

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
///   ESP32 -> MQTT or Firestore -> saveReading() -> SQLite -> UI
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
  }) : _local = localDataSource,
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
  Stream<SensorReading> watchReadings(String tankId) {
    return Stream.multi((listener) {
      final topic = MqttTopics.readings(MqttTopics.tankNumberFromId(tankId));
      DateTime? lastEmittedAt;

      Future<void> persistAndAdd(SensorReadingModel reading) async {
        if (lastEmittedAt != null &&
            reading.recordedAt.isAtSameMomentAs(lastEmittedAt!)) {
          return;
        }

        try {
          final saved = await saveReading(reading);
          lastEmittedAt = saved.recordedAt;
          if (!listener.isClosed) listener.add(saved);
        } on CacheFailure {
          return;
        }
      }

      final mqttSub = _mqtt.messages.listen((message) {
        if (message.topic != topic) return;
        try {
          unawaited(
            persistAndAdd(SensorReadingModel.fromMqttPayload(message.payload)),
          );
        } on ParsingException {
          return;
        }
      });

      StreamSubscription<SensorReadingModel>? firestoreSub;
      if (_remote.isConfigured) {
        // Seed SQLite from existing Firestore history so a phone that never
        // saw MQTT still shows the latest tank reading immediately.
        Future<void> seedFromFirestore() async {
          try {
            final recent = await _remote.fetchRecent(tankId, limit: 1);
            if (recent.isNotEmpty) {
              await persistAndAdd(recent.first);
            }
          } on ServerException {
            return;
          } on ParsingException {
            return;
          }
        }

        unawaited(seedFromFirestore());
        firestoreSub = _remote.watchLatest(tankId).listen(
          (reading) => unawaited(persistAndAdd(reading)),
          onError: (_) {},
        );
      }

      listener.onCancel = () async {
        await mqttSub.cancel();
        await firestoreSub?.cancel();
      };
    });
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
