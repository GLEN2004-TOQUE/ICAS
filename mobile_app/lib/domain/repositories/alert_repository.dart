import '../entities/alert.dart';

/// Alert storage and retrieval.
///
/// Alerts have two sources: ICAS itself, when a reading breaches a threshold,
/// and the Python rule-based AI, which will publish richer alerts with
/// recommendations on `icas/tank/001/alerts`. Both are stored in the same table.
abstract interface class AlertRepository {
  /// Alerts for a tank, newest first.
  Future<List<Alert>> getAlerts({
    required String tankId,
    bool onlyUnread = false,
  });

  /// Stores a new alert locally.
  Future<Alert> saveAlert(Alert alert);

  Future<void> markAsRead(String uuid);

  Future<void> markAllAsRead(String tankId);

  Future<int> unreadCount(String tankId);

  /// Emits whenever the alert list changes, so the badge and the list stay
  /// in step without manual refreshing.
  Stream<void> get onAlertsChanged;
}
