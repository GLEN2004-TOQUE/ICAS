// The named dependency argument is public API and cannot use the private field
// name required by an initializing formal.
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import '../core/constants/app_constants.dart';
import 'sync_service.dart';

/// Keeps ICAS working while the app is not in the foreground.
///
/// **Current scope.** This is an in-process scheduler only: a `Timer` that
/// nudges the [SyncService] while the app is alive. That is honest about what
/// Flutter can do without extra plugins — Android suspends timers once the
/// process is backgrounded.
///
/// **Why it is not a real background service yet.** True background work needs
/// `workmanager` or `android_alarm_manager_plus`, a foreground-service
/// declaration in `AndroidManifest.xml`, and a battery-optimisation exemption
/// prompt. Those belong with the MQTT and Firebase work rather than in this
/// first prototype, because there is nothing to sync or subscribe to yet.
///
/// **What it will do later:** hold the MQTT subscription open so a critical
/// temperature alert reaches the farmer at 3 a.m. with the app closed.
class BackgroundService {
  BackgroundService({required SyncService syncService})
    : _syncService = syncService;

  final SyncService _syncService;

  Timer? _timer;

  bool get isRunning => _timer != null;

  /// Starts the in-process schedule.
  void start() {
    if (_timer != null) return;
    _timer = Timer.periodic(
      AppDurations.syncInterval,
      (_) => _syncService.syncNow(),
    );
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() => stop();

  /// TO IMPLEMENT LATER — registering real background work.
  ///
  /// ```dart
  /// await Workmanager().initialize(callbackDispatcher);
  /// await Workmanager().registerPeriodicTask(
  ///   'icas-sync',
  ///   'syncPendingReadings',
  ///   frequency: const Duration(minutes: 15), // Android's minimum
  ///   constraints: Constraints(networkType: NetworkType.connected),
  /// );
  /// ```
  ///
  /// The callback must be a top-level function annotated with
  /// `@pragma('vm:entry-point')`, and it runs in a separate isolate — so it
  /// has to open its own SQLite connection rather than reuse the app's.
  Future<void> registerPeriodicSync() async {
    // Intentionally empty until `workmanager` is added.
  }
}
