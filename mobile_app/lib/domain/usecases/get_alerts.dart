import '../entities/alert.dart';
import '../repositories/alert_repository.dart';

/// Loads the alert list, newest first.
class GetAlerts {
  const GetAlerts(this._repository);

  final AlertRepository _repository;

  Future<List<Alert>> call(String tankId, {bool onlyUnread = false}) =>
      _repository.getAlerts(tankId: tankId, onlyUnread: onlyUnread);
}
