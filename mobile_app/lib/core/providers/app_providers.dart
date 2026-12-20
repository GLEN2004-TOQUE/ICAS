import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../data/local/alert_local_data_source.dart';
import '../../data/local/chat_local_data_source.dart';
import '../../data/local/sensor_local_data_source.dart';
import '../../data/remote/firebase_alert_data_source.dart';
import '../../data/remote/firebase_auth_data_source.dart';
import '../../data/remote/firebase_sensor_data_source.dart';
import '../../data/repositories/alert_repository_impl.dart';
import '../../data/repositories/chatbot_repository_impl.dart';
import '../../data/repositories/sensor_repository_impl.dart';
import '../../domain/repositories/alert_repository.dart';
import '../../domain/repositories/chatbot_repository.dart';
import '../../domain/repositories/sensor_repository.dart';
import '../../domain/usecases/get_alerts.dart';
import '../../domain/usecases/get_latest_sensor_reading.dart';
import '../../domain/usecases/get_sensor_history.dart';
import '../../domain/usecases/save_sensor_reading.dart';
import '../../domain/usecases/sync_sensor_data.dart';
import '../../services/background_service.dart';
import '../../services/notification_service.dart';
import '../../services/sync_service.dart';
import '../constants/app_constants.dart';
import '../mqtt/mqtt_config.dart';
import '../mqtt/mqtt_service.dart';
import '../mqtt/real_mqtt_service.dart';
import '../network/connectivity_service.dart';
import '../network/network_info.dart';

/// Dependency injection for ICAS.
///
/// This file is an addition to the requested folder structure: Riverpod needs
/// providers declared somewhere, and putting them all here means a widget can
/// be handed a different repository (a fake one in a test, a Firebase-backed
/// one later) by editing a single line, with no widget changes at all.
///
/// Read it top to bottom — it is deliberately ordered from the lowest-level
/// infrastructure up to the services that depend on it.

// ---------------------------------------------------------------------------
// Which tank is on screen
// ---------------------------------------------------------------------------

/// The tank selected in History or Settings.
///
/// Tank 01 is ESP32 #1 (`tank_001`). Tank 02 is ESP32 #2 (`tank_002`).
/// Each unit keeps its own Firebase history.
final selectedTankIdProvider = StateProvider<String>(
  (ref) => TankDefaults.defaultTankId,
);

/// The tank the whole UI currently refers to.
final currentTankIdProvider = Provider<String>(
  (ref) => ref.watch(selectedTankIdProvider),
);

final currentTankNameProvider = Provider<String>(
  (ref) => TankDefaults.nameFor(ref.watch(currentTankIdProvider)),
);

// ---------------------------------------------------------------------------
// Connectivity
// ---------------------------------------------------------------------------

final connectivityServiceProvider = Provider<ConnectivityService>((ref) {
  final service = ConnectivityService()..start();
  ref.onDispose(service.dispose);
  return service;
});

final networkInfoProvider = Provider<NetworkInfo>(
  (ref) => ref.watch(connectivityServiceProvider),
);

/// True when the device can reach the internet.
///
/// The last known value is emitted immediately so the dashboard shows
/// ONLINE/OFFLINE straight away instead of a spinner.
final isOnlineProvider = StreamProvider<bool>((ref) async* {
  final service = ref.watch(connectivityServiceProvider);
  yield service.lastKnownStatus;
  yield* service.onStatusChange;
});

// ---------------------------------------------------------------------------
// MQTT
// ---------------------------------------------------------------------------

/// The MQTT transport.
///
/// Live ESP32 readings are used when [MqttConfig.enabled] is true. Otherwise
/// [SimulatedMqttService] keeps the screens populated without hardware.
final mqttServiceProvider = Provider<MqttService>((ref) {
  final tankId = ref.watch(currentTankIdProvider);

  if (MqttConfig.current.enabled) {
    final service = RealMqttService(
      config: MqttConfig.current,
      tankId: tankId,
    );
    service.connect();
    ref.onDispose(service.dispose);
    return service;
  }

  final service = SimulatedMqttService(tankId: tankId);
  service.connect();
  ref.onDispose(service.dispose);
  return service;
});

/// Broker connection state, for the dashboard indicator.
final mqttStatusProvider = StreamProvider<MqttConnectionStatus>((ref) async* {
  final service = ref.watch(mqttServiceProvider);
  yield service.status;
  yield* service.statusChanges;
});

// ---------------------------------------------------------------------------
// Local data sources (SQLite)
// ---------------------------------------------------------------------------

final sensorLocalDataSourceProvider = Provider<SensorLocalDataSource>(
  (ref) => SensorLocalDataSource(tankId: ref.watch(currentTankIdProvider)),
);

final alertLocalDataSourceProvider = Provider<AlertLocalDataSource>(
  (ref) => AlertLocalDataSource(tankId: ref.watch(currentTankIdProvider)),
);

final chatLocalDataSourceProvider = Provider<ChatLocalDataSource>(
  (ref) => ChatLocalDataSource(),
);

// ---------------------------------------------------------------------------
// Remote data sources (Firebase placeholders, all inactive)
// ---------------------------------------------------------------------------

final firebaseSensorDataSourceProvider = Provider<FirebaseSensorDataSource>(
  (ref) => const FirebaseSensorDataSource(),
);

final firebaseAlertDataSourceProvider = Provider<FirebaseAlertDataSource>(
  (ref) => const FirebaseAlertDataSource(),
);

final firebaseAuthDataSourceProvider = Provider<FirebaseAuthDataSource>(
  (ref) => const FirebaseAuthDataSource(),
);

// ---------------------------------------------------------------------------
// Repositories
// ---------------------------------------------------------------------------

final sensorRepositoryProvider = Provider<SensorRepository>((ref) {
  return SensorRepositoryImpl(
    localDataSource: ref.watch(sensorLocalDataSourceProvider),
    remoteDataSource: ref.watch(firebaseSensorDataSourceProvider),
    mqttService: ref.watch(mqttServiceProvider),
  );
});

final alertRepositoryProvider = Provider<AlertRepository>((ref) {
  final repository = AlertRepositoryImpl(
    localDataSource: ref.watch(alertLocalDataSourceProvider),
    remoteDataSource: ref.watch(firebaseAlertDataSourceProvider),
    mqttService: ref.watch(mqttServiceProvider),
  );

  // Start accepting alerts from the Python AI. Nothing publishes there yet.
  repository.startListening(ref.watch(currentTankIdProvider));
  ref.onDispose(repository.dispose);
  return repository;
});

final chatbotRepositoryProvider = Provider<ChatbotRepository>((ref) {
  return ChatbotRepositoryImpl(
    localDataSource: ref.watch(chatLocalDataSourceProvider),
    sensorRepository: ref.watch(sensorRepositoryProvider),
    tankId: ref.watch(currentTankIdProvider),
    tankName: ref.watch(currentTankNameProvider),
  );
});

// ---------------------------------------------------------------------------
// Use cases
// ---------------------------------------------------------------------------

final getLatestSensorReadingProvider = Provider<GetLatestSensorReading>(
  (ref) => GetLatestSensorReading(ref.watch(sensorRepositoryProvider)),
);

final getSensorHistoryProvider = Provider<GetSensorHistory>(
  (ref) => GetSensorHistory(ref.watch(sensorRepositoryProvider)),
);

final saveSensorReadingProvider = Provider<SaveSensorReading>(
  (ref) => SaveSensorReading(ref.watch(sensorRepositoryProvider)),
);

final getAlertsProvider = Provider<GetAlerts>(
  (ref) => GetAlerts(ref.watch(alertRepositoryProvider)),
);

final syncSensorDataProvider = Provider<SyncSensorData>(
  (ref) => SyncSensorData(
    repository: ref.watch(sensorRepositoryProvider),
    networkInfo: ref.watch(networkInfoProvider),
  ),
);

// ---------------------------------------------------------------------------
// Services
// ---------------------------------------------------------------------------

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService(),
);

final syncServiceProvider = Provider<SyncService>((ref) {
  final service = SyncService(
    syncSensorData: ref.watch(syncSensorDataProvider),
    networkInfo: ref.watch(networkInfoProvider),
  )..start();
  ref.onDispose(service.dispose);
  return service;
});

/// Not started anywhere yet, and deliberately so.
///
/// [SyncService] already runs its own timer, so starting this one too would
/// schedule the same upload twice. The provider exists as the seam for real
/// background work (`workmanager`) once there is something to sync.
final backgroundServiceProvider = Provider<BackgroundService>((ref) {
  final service = BackgroundService(
    syncService: ref.watch(syncServiceProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

/// How many readings are still waiting to reach Firebase.
///
/// Shown on the settings screen as proof that the offline-first queue works.
final pendingSyncCountProvider = FutureProvider<int>((ref) {
  return ref.watch(sensorRepositoryProvider).pendingSyncCount();
});

// ---------------------------------------------------------------------------
// Alerts (app-level because the navigation bar badge needs the unread count)
// ---------------------------------------------------------------------------

/// Fires whenever an alert is added or marked read.
///
/// Providers that display alerts watch this so they reload themselves; without
/// it, marking an alert as read would update the list but not the badge.
final alertChangesProvider = StreamProvider<void>(
  (ref) => ref.watch(alertRepositoryProvider).onAlertsChanged,
);

/// Number of unread alerts, shown as a badge on the Alerts tab.
final unreadAlertCountProvider = FutureProvider<int>((ref) {
  ref.watch(alertChangesProvider);
  return ref
      .watch(alertRepositoryProvider)
      .unreadCount(ref.watch(currentTankIdProvider));
});
