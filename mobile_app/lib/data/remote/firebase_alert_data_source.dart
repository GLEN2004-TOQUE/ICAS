import '../../core/constants/firebase_constants.dart';
import '../../core/errors/exceptions.dart';
import '../models/alert_model.dart';

/// Mirrors alerts to Cloud Firestore and receives push alerts from FCM.
///
/// As with [FirebaseSensorDataSource], no Firebase package is imported yet.
/// See that file for the four steps needed to activate Firebase.
class FirebaseAlertDataSource {
  const FirebaseAlertDataSource();

  bool get isConfigured => false;

  /// Writes to `tanks/{tankId}/alerts/{uuid}`.
  ///
  /// Planned implementation:
  /// ```dart
  /// await FirebaseFirestore.instance
  ///     .collection(FirestoreCollections.alertsPath(alert.tankId))
  ///     .doc(alert.uuid)
  ///     .set(alert.toFirestore());
  /// ```
  Future<void> upload(AlertModel alert) async {
    throw const ServerException('Firebase is not configured yet.');
  }

  /// Live alerts raised by the Python AI while this phone is online.
  ///
  /// Firestore is the fallback path for alerts: MQTT delivers them instantly on
  /// the local network, and this stream catches the ones raised while the phone
  /// was away from the farm.
  ///
  /// Planned implementation: `snapshots()` on
  /// [FirestoreCollections.alertsPath], mapped through
  /// `AlertModel.fromFirestore`.
  Stream<List<AlertModel>> watchAlerts(String tankId) {
    return Stream<List<AlertModel>>.error(
      const ServerException('Firebase is not configured yet.'),
    );
  }

  /// Marks an alert read so the state follows the farmer between devices.
  Future<void> markAsRead(String tankId, String uuid) async {
    throw const ServerException('Firebase is not configured yet.');
  }
}
