import '../core/constants/firebase_constants.dart';
import '../domain/entities/alert.dart';

/// Delivers alerts to the phone's notification tray.
///
/// Nothing is shown yet. Two packages are needed and neither is installed,
/// because both would require Android configuration that cannot be completed
/// until Firebase exists:
///
/// * `flutter_local_notifications` for alerts ICAS raises on the device
/// * `firebase_messaging` for alerts pushed by the Python AI through FCM
///
/// The service is wired into the provider graph now so that, once those
/// packages are added, only the bodies of these methods change. Every method is
/// a safe no-op rather than a `throw`: failing to show a notification must never
/// break the alert being saved to SQLite.
class NotificationService {
  NotificationService();

  bool _initialised = false;

  /// True once the notification plugins are ready. Always false for now.
  bool get isReady => false;

  /// The most recent alert that would have been shown, useful for the settings
  /// screen to prove the pipeline is wired up.
  Alert? lastAlertReceived;

  /// Called once from `main()`.
  ///
  /// TO IMPLEMENT LATER
  /// 1. `FlutterLocalNotificationsPlugin().initialize(...)` with an Android
  ///    channel for each severity, so critical alerts can bypass Do Not Disturb.
  /// 2. `FirebaseMessaging.instance.requestPermission()` (required on Android 13+).
  /// 3. Subscribe to [FcmTopics.criticalAlerts] and [FcmTopics.moltingEvents].
  /// 4. Register `FirebaseMessaging.onBackgroundMessage` with a top-level
  ///    handler function.
  Future<void> initialise() async {
    _initialised = true;
  }

  /// Shows a local notification for [alert].
  ///
  /// Planned implementation: map [AlertSeverity] to an Android notification
  /// channel, then call `plugin.show(...)` with the alert title and message.
  Future<void> showAlert(Alert alert) async {
    lastAlertReceived = alert;
    // Deliberately silent until the notification plugin is added.
  }

  /// Asks the user for notification permission.
  ///
  /// Returns false today because there is no plugin to ask with.
  Future<bool> requestPermission() async => false;

  /// The FCM registration token, needed by the Python service to target this
  /// phone directly. Null until `firebase_messaging` is installed.
  Future<String?> deviceToken() async => null;

  /// Removes every notification ICAS has posted.
  Future<void> cancelAll() async {}

  bool get isInitialised => _initialised;
}
