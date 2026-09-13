import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../../../core/providers/app_providers.dart';
import '../../../data/mock/mock_data.dart';
import '../../../domain/entities/molting_event.dart';
import '../../../domain/entities/sensor_reading.dart';

/// State for the dashboard.
///
/// The controller holds no widgets and no `BuildContext`; it only exposes data.
/// That separation is what lets the same providers feed the monitoring screen
/// and the AI assistant without any duplicated logic.

/// The reading currently on screen.
///
/// This single provider is the heart of the offline-first flow, and the order of
/// the two statements matters:
///
/// 1. `yield await getLatestReading(...)` shows whatever is already in SQLite,
///    so the dashboard has real numbers on the very first frame — even with no
///    network, no broker and no sensors.
/// 2. `yield* watchReadings(...)` then streams live readings. Every reading in
///    that stream has already been written to SQLite by the repository, so the
///    screen can never show a value that would vanish on restart.
///
/// Emits null only when the database is genuinely empty.
final latestReadingProvider = StreamProvider<SensorReading?>((ref) async* {
  final repository = ref.watch(sensorRepositoryProvider);
  final tankId = ref.watch(currentTankIdProvider);

  yield await repository.getLatestReading(tankId);
  yield* repository.watchReadings(tankId);
});

/// Overall tank condition, derived from the newest reading.
///
/// Derived rather than stored: a computed value cannot fall out of step with
/// the reading it came from.
final tankStatusProvider = Provider<SensorStatus?>((ref) {
  final reading = ref.watch(latestReadingProvider).value;
  return reading?.overallStatus;
});

/// What the crayfish are doing.
///
/// MOCK DATA. There is no camera and no YOLO model yet, so this always reports
/// normal activity. When the Python vision service exists, this provider will
/// watch the molting MQTT topic instead — the widgets consuming it will not
/// need to change.
final crayfishActivityProvider = Provider<MoltingEvent>((ref) {
  return MockData.currentActivity(tankId: ref.watch(currentTankIdProvider));
});
