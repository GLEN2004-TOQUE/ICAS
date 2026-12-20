import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/failures.dart';
import '../../../core/providers/app_providers.dart';
import '../../../domain/entities/sensor_reading.dart';
import '../../../domain/research/research_schedule.dart';
import '../../dashboard/presentation/dashboard_controller.dart';

const _archiveKinds = [
  ReadingRecordKind.hourly,
  ReadingRecordKind.research,
];

/// Hourly and 8-hour documents copied from Firebase for the selected tank.
///
/// Demo seed rows and the live snapshot are excluded. Hours with no stored
/// document are simply absent from this list.
final archiveHistoryProvider = FutureProvider<List<SensorReading>>((ref) async {
  final tankId = ref.watch(currentTankIdProvider);
  final repository = ref.watch(sensorRepositoryProvider);
  final subscription = repository.historySaved
      .where((savedTankId) => savedTankId == tankId)
      .listen((_) => ref.invalidateSelf());
  ref.onDispose(subscription.cancel);

  try {
    await repository.importFirestoreHistory(tankId);
  } on Failure {
    // Previously imported rows remain usable while Firebase is unreachable.
  }

  return ref.watch(getSensorHistoryProvider).call(
    tankId,
    limit: AppLimits.researchHistoryLimit,
    sensorOriginOnly: true,
    recordKinds: _archiveKinds,
  );
});

/// Past readings for charts on the dashboard and monitoring tab.
///
/// Real hourly and research records replace the local demo history as soon
/// as Firebase has any of them.
final sensorHistoryProvider = FutureProvider<List<SensorReading>>((ref) async {
  final archive = await ref.watch(archiveHistoryProvider.future);
  if (archive.isNotEmpty) return archive;

  ref.watch(latestReadingProvider);
  return ref.watch(getSensorHistoryProvider).call(
    ref.watch(currentTankIdProvider),
  );
});

/// Hourly grid and 42 research slots for 23 Nov 2026 through 6 Dec 2026.
final researchCollectionProvider = FutureProvider<ResearchCollection>((
  ref,
) async {
  final readings = await ref.watch(archiveHistoryProvider.future);
  return ResearchSchedule.organize(
    readings,
    tankId: ref.watch(currentTankIdProvider),
    loadedRowCount: readings.length,
    loadLimit: AppLimits.researchHistoryLimit,
  );
});

/// The parameter currently selected on the history tab.
final selectedHistoryParameterProvider = StateProvider<SensorParameter>(
  (ref) => SensorParameter.temperature,
);

/// The parameter currently selected on the monitoring tab.
final selectedMonitoringParameterProvider = StateProvider<SensorParameter>(
  (ref) => SensorParameter.temperature,
);
