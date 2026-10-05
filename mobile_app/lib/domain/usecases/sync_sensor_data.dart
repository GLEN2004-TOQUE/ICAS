// Named dependency arguments are part of this public API, so they cannot use
// the private field names required by initializing formals.
// ignore_for_file: prefer_initializing_formals

import '../../core/errors/failures.dart';
import '../../core/network/network_info.dart';
import '../repositories/sensor_repository.dart';

/// Result of one synchronisation attempt, shown on the settings screen.
class SyncResult {
  const SyncResult({
    required this.uploadedCount,
    required this.remainingCount,
    this.skippedBecauseOffline = false,
  });

  final int uploadedCount;
  final int remainingCount;
  final bool skippedBecauseOffline;

  bool get didUpload => uploadedCount > 0;
}

/// Pushes locally stored readings up to Firebase.
///
/// This is the "when online" half of the offline-first design:
///
///   SQLite pending rows -> sync service -> Firebase -> mark rows synced
///
/// The network is checked before anything else, because attempting an upload
/// while offline would waste battery and produce a confusing error. Firebase
/// itself is not wired up yet, so today this reports what *would* be uploaded.
class SyncSensorData {
  const SyncSensorData({
    required SensorRepository repository,
    required NetworkInfo networkInfo,
  }) : _repository = repository,
       _networkInfo = networkInfo;

  final SensorRepository _repository;
  final NetworkInfo _networkInfo;

  Future<SyncResult> call() async {
    if (!await _networkInfo.isConnected) {
      return SyncResult(
        uploadedCount: 0,
        remainingCount: await _repository.pendingSyncCount(),
        skippedBecauseOffline: true,
      );
    }

    try {
      final uploaded = await _repository.syncPendingReadings();
      return SyncResult(
        uploadedCount: uploaded,
        remainingCount: await _repository.pendingSyncCount(),
      );
    } on Failure {
      // Sync failures are never fatal: the rows stay pending and the next
      // attempt will pick them up again.
      rethrow;
    }
  }
}
