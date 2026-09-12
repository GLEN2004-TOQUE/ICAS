import '../../core/constants/firebase_constants.dart';
import '../../core/errors/exceptions.dart';
import '../models/sensor_reading_model.dart';

/// Uploads readings to Cloud Firestore — once Firebase is configured.
///
/// This class intentionally imports **no** Firebase package. Adding
/// `cloud_firestore` before `google-services.json` and `firebase_options.dart`
/// exist would make the app crash on launch, and the brief requires ICAS to
/// start without Firebase.
///
/// [isConfigured] is the switch the sync service checks. While it is `false`
/// the sync service reports "nothing uploaded" instead of failing, so the
/// offline-first flow can be demonstrated today.
///
/// TO IMPLEMENT LATER
/// 1. `flutterfire configure` to generate `lib/firebase_options.dart`.
/// 2. Add `firebase_core` and `cloud_firestore` to pubspec.yaml.
/// 3. `await Firebase.initializeApp(...)` in `main.dart`, inside a try/catch so
///    a missing config still cannot stop the app.
/// 4. Replace each `throw` below with the real Firestore call shown in the
///    comments and flip [isConfigured] to `true`.
class FirebaseSensorDataSource {
  const FirebaseSensorDataSource();

  /// Flip to `true` only after steps 1-4 above are complete.
  bool get isConfigured => false;

  /// Writes one reading to `tanks/{tankId}/readings/{uuid}`.
  ///
  /// The reading's `uuid` becomes the document id, which makes the upload
  /// idempotent: re-uploading the same reading overwrites its own document
  /// instead of creating a duplicate. That property is what allows the sync
  /// service to retry safely after a dropped connection.
  ///
  /// Planned implementation:
  /// ```dart
  /// await FirebaseFirestore.instance
  ///     .collection(FirestoreCollections.readingsPath(reading.tankId))
  ///     .doc(reading.uuid)
  ///     .set(reading.toFirestore());
  /// ```
  Future<void> upload(SensorReadingModel reading) async {
    throw const ServerException(
      'Firebase is not configured yet, so readings stay on this device.',
    );
  }

  /// Uploads a batch in one Firestore `WriteBatch` (max 500 operations).
  ///
  /// Planned implementation:
  /// ```dart
  /// final batch = FirebaseFirestore.instance.batch();
  /// for (final reading in readings) {
  ///   final ref = FirebaseFirestore.instance
  ///       .collection(FirestoreCollections.readingsPath(reading.tankId))
  ///       .doc(reading.uuid);
  ///   batch.set(ref, reading.toFirestore());
  /// }
  /// await batch.commit();
  /// ```
  Future<void> uploadBatch(List<SensorReadingModel> readings) async {
    throw const ServerException(
      'Firebase is not configured yet, so readings stay on this device.',
    );
  }

  /// Pulls readings recorded by another device, used when a farmer installs
  /// ICAS on a second phone.
  ///
  /// Planned implementation: query
  /// [FirestoreCollections.readingsPath] ordered by `recorded_at` descending.
  Future<List<SensorReadingModel>> fetchRecent(
    String tankId, {
    int limit = 50,
  }) async {
    throw const ServerException('Firebase is not configured yet.');
  }
}
