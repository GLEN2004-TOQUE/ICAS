import '../../core/constants/app_constants.dart';
import '../entities/sensor_reading.dart';

/// What the app can do with sensor data, described without saying how.
///
/// The implementation in `data/repositories/sensor_repository_impl.dart` is
/// offline-first: reads always come from SQLite, writes always go to SQLite
/// first, and uploading to Firebase is a separate step that only happens when
/// the network allows it.
///
/// Methods throw a `Failure` from `core/errors/failures.dart` when they cannot
/// complete.
abstract interface class SensorRepository {
  /// The newest reading stored for [tankId], or null if none exists yet.
  Future<SensorReading?> getLatestReading(String tankId);

  /// Past readings, newest first.
  Future<List<SensorReading>> getHistory({
    required String tankId,
    int limit = AppLimits.historyPageSize,
    int offset = 0,
    DateTime? recordedFrom,
    DateTime? recordedUntil,
    bool sensorOriginOnly = false,
    List<String>? recordKinds,
  });

  /// Copies hourly and research documents from Firestore into local storage.
  ///
  /// Existing uuids are left unchanged. Nothing is invented for hours that
  /// have no document.
  Future<void> importFirestoreHistory(String tankId);

  /// Emits a tank id when a new hourly or research document has been stored.
  Stream<String> get historySaved;

  /// Persists a reading locally and queues it for upload.
  Future<SensorReading> saveReading(SensorReading reading);

  /// Live readings as they arrive from MQTT.
  ///
  /// Each emitted reading has already been written to SQLite, so the UI and the
  /// database can never disagree.
  Stream<SensorReading> watchReadings(String tankId);

  /// How many rows are still waiting to reach Firebase.
  Future<int> pendingSyncCount();

  /// Uploads pending rows and marks them synced. Returns the number uploaded.
  Future<int> syncPendingReadings();
}
