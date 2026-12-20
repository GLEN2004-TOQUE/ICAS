// Named dependency arguments are part of this public API, so they cannot use
// the private field names required by initializing formals.
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import '../core/constants/app_constants.dart';
import '../core/errors/failures.dart';
import '../core/network/network_info.dart';
import '../domain/usecases/sync_sensor_data.dart';

/// Drives the "when online" half of the offline-first design.
///
///   SQLite pending rows -> SyncService -> Firebase -> rows marked synced
///
/// Two things trigger a run: a timer, and the moment connectivity is regained.
/// The second matters more in practice — a farmer walking back into Wi-Fi range
/// should not wait five minutes for the upload to begin.
///
/// Because `FirebaseSensorDataSource.isConfigured` is still `false`, a run
/// currently completes immediately having uploaded nothing. The scheduling,
/// error handling and reporting are all real, so enabling Firebase later
/// requires no changes here.
class SyncService {
  SyncService({
    required SyncSensorData syncSensorData,
    required NetworkInfo networkInfo,
  }) : _syncSensorData = syncSensorData,
       _networkInfo = networkInfo;

  final SyncSensorData _syncSensorData;
  final NetworkInfo _networkInfo;

  Timer? _timer;
  StreamSubscription<bool>? _connectivitySubscription;
  bool _isRunning = false;

  final StreamController<SyncResult> _results =
      StreamController<SyncResult>.broadcast();

  /// Emits the outcome of every completed run.
  Stream<SyncResult> get results => _results.stream;

  SyncResult? lastResult;

  /// True while an upload is in progress.
  bool get isRunning => _isRunning;

  void start() {
    if (_timer != null) return;

    _timer = Timer.periodic(AppDurations.syncInterval, (_) => syncNow());

    // Sync as soon as the connection comes back, not just on the next tick.
    _connectivitySubscription = _networkInfo.onStatusChange.listen((connected) {
      if (connected) syncNow();
    });
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
    _connectivitySubscription?.cancel();
    _results.close();
  }

  /// Runs one synchronisation attempt.
  ///
  /// Returns null when a run is already in progress; overlapping runs could
  /// upload the same rows twice.
  Future<SyncResult?> syncNow() async {
    if (_isRunning) return null;
    _isRunning = true;

    try {
      final result = await _syncSensorData();
      lastResult = result;
      if (!_results.isClosed) _results.add(result);
      return result;
    } on Failure {
      // Rows stay pending, so the next run retries them. Nothing is lost and
      // the user does not need to be told about a background retry.
      return null;
    } finally {
      _isRunning = false;
    }
  }
}
