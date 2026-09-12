import 'dart:async';

import '../../core/constants/mqtt_topics.dart';
import '../../core/errors/exceptions.dart';
import '../../core/errors/failures.dart';
import '../../core/mqtt/mqtt_service.dart';
import '../../domain/entities/alert.dart';
import '../../domain/repositories/alert_repository.dart';
import '../local/alert_local_data_source.dart';
import '../models/alert_model.dart';
import '../remote/firebase_alert_data_source.dart';

/// Offline-first implementation of [AlertRepository].
///
/// Alerts reach ICAS from two directions and both are stored in the same local
/// table, so the alerts screen never has to care where one came from:
///
/// * **MQTT** — the Python rule-based AI publishes to
///   `icas/tank/001/alerts`. [startListening] subscribes to that topic and
///   saves whatever arrives. Nothing publishes there yet, so it stays quiet.
/// * **Locally** — [saveAlert] is called directly, which is how the seeded
///   demo alerts and any future on-device threshold checks get in.
class AlertRepositoryImpl implements AlertRepository {
  AlertRepositoryImpl({
    required AlertLocalDataSource localDataSource,
    required FirebaseAlertDataSource remoteDataSource,
    required MqttService mqttService,
  })  : _local = localDataSource,
        _remote = remoteDataSource,
        _mqtt = mqttService;

  final AlertLocalDataSource _local;
  final FirebaseAlertDataSource _remote;
  final MqttService _mqtt;

  /// Broadcasts "the alert list changed" so the screen and the unread badge
  /// both refresh from one signal.
  final StreamController<void> _changes = StreamController<void>.broadcast();

  StreamSubscription<MqttMessage>? _mqttSubscription;

  @override
  Stream<void> get onAlertsChanged => _changes.stream;

  /// Begins accepting alerts published by the Python AI for [tankId].
  void startListening(String tankId) {
    if (_mqttSubscription != null) return;

    final topic = MqttTopics.alerts(MqttTopics.tankNumberFromId(tankId));

    _mqttSubscription = _mqtt.messages.listen((message) async {
      if (message.topic != topic) return;
      try {
        await saveAlert(AlertModel.fromMqttPayload(message.payload));
      } on Object {
        // A malformed alert is dropped rather than crashing the listener.
      }
    });
  }

  void dispose() {
    _mqttSubscription?.cancel();
    _changes.close();
  }

  @override
  Future<List<Alert>> getAlerts({
    required String tankId,
    bool onlyUnread = false,
  }) async {
    try {
      return await _local.getAlerts(tankId: tankId, onlyUnread: onlyUnread);
    } on CacheException catch (error) {
      throw CacheFailure(error.message);
    }
  }

  @override
  Future<Alert> saveAlert(Alert alert) async {
    try {
      final saved = await _local.insert(AlertModel.fromEntity(alert));
      _notifyChanged();

      // Mirroring to Firestore is best-effort: the alert is already safe on
      // this device, so an upload failure is not worth surfacing to the user.
      if (_remote.isConfigured) {
        try {
          await _remote.upload(AlertModel.fromEntity(saved));
        } on ServerException {
          // Left pending for the next sync run.
        }
      }

      return saved;
    } on CacheException catch (error) {
      throw CacheFailure(error.message);
    }
  }

  @override
  Future<void> markAsRead(String uuid) async {
    try {
      await _local.markAsRead(uuid);
      _notifyChanged();
    } on CacheException catch (error) {
      throw CacheFailure(error.message);
    }
  }

  @override
  Future<void> markAllAsRead(String tankId) async {
    try {
      await _local.markAllAsRead(tankId);
      _notifyChanged();
    } on CacheException catch (error) {
      throw CacheFailure(error.message);
    }
  }

  @override
  Future<int> unreadCount(String tankId) async {
    try {
      return await _local.unreadCount(tankId);
    } on CacheException catch (error) {
      throw CacheFailure(error.message);
    }
  }

  void _notifyChanged() {
    if (!_changes.isClosed) _changes.add(null);
  }
}
