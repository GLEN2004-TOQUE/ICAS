import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../core/providers/app_providers.dart';
import '../../../domain/entities/sensor_reading.dart';
import '../../dashboard/presentation/dashboard_controller.dart';

/// Past readings for the current tank, newest first.
///
/// Both the history and monitoring tabs use this provider so their charts stay
/// in sync with the live reading stream.
final sensorHistoryProvider = FutureProvider<List<SensorReading>>((ref) async {
  ref.watch(latestReadingProvider);

  return ref
      .watch(getSensorHistoryProvider)
      .call(ref.watch(currentTankIdProvider));
});

/// The parameter currently selected on the history tab.
final selectedHistoryParameterProvider = StateProvider<SensorParameter>(
  (ref) => SensorParameter.temperature,
);

/// The parameter currently selected on the monitoring tab.
final selectedMonitoringParameterProvider = StateProvider<SensorParameter>(
  (ref) => SensorParameter.temperature,
);
