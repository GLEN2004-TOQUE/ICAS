import 'dart:math';

import '../../core/constants/app_constants.dart';
import '../../domain/entities/alert.dart';
import '../../domain/entities/molting_event.dart';
import '../../domain/entities/sensor_reading.dart';
import '../models/alert_model.dart';
import '../models/chat_message_model.dart';
import '../models/molting_event_model.dart';
import '../models/sensor_reading_model.dart';
import '../models/tank_model.dart';

/// Every piece of fake data in ICAS, gathered in one file.
///
/// This file is not part of the architecture the user asked for: it was added
/// so that all demo values live in a single, obvious place. When the ESP32,
/// MQTT broker and Python AI are connected, deleting this file and the three
/// `seed...` calls in the local data sources removes all mock data at once.
///
/// The values match the figures documented in the thesis and every generated
/// reading evaluates to NORMAL.
class MockData {
  const MockData._();

  /// The single tank shown in the prototype.
  static TankModel defaultTank() {
    return TankModel(
      tankId: TankDefaults.defaultTankId,
      name: TankDefaults.defaultTankName,
      deviceId: TankDefaults.defaultDeviceId,
      createdAt: DateTime.now().subtract(const Duration(days: 30)),
    );
  }

  /// Twenty-four hours of history, one reading per hour, oldest first.
  ///
  /// A fixed [Random] seed keeps the demo reproducible, which matters when the
  /// same screenshots have to appear in the thesis document.
  static List<SensorReadingModel> seedReadings({
    required String tankId,
    int count = 24,
  }) {
    final random = Random(20260912);
    final now = DateTime.now();

    return List.generate(count, (index) {
      // index 0 is the oldest, so the newest row lands on `now`.
      final hoursAgo = count - 1 - index;
      final recordedAt = now.subtract(Duration(hours: hoursAgo));

      // The last row uses the exact documented values so the dashboard always
      // opens on 25.4 / 7.2 / 18.5 / 42.
      final isNewest = hoursAgo == 0;

      return SensorReadingModel.create(
        tankId: tankId,
        temperature: isNewest
            ? MockSensorBaseline.temperature
            : _drift(random, MockSensorBaseline.temperature, 0.8, 1),
        ph: isNewest
            ? MockSensorBaseline.ph
            : _drift(random, MockSensorBaseline.ph, 0.3, 1),
        turbidity: isNewest
            ? MockSensorBaseline.turbidity
            : _drift(random, MockSensorBaseline.turbidity, 4.0, 1),
        waterLevel: isNewest
            ? MockSensorBaseline.waterLevel
            : _drift(random, MockSensorBaseline.waterLevel, 3.0, 0),
        recordedAt: recordedAt,
        // Seed rows pretend to have been uploaded already, so the sync badge
        // reflects only genuinely new readings.
        syncStatus: isNewest ? SyncStatus.pending : SyncStatus.synced,
      );
    });
  }

  /// Example alerts covering all three severities so the UI styling is
  /// visible without waiting for a real threshold breach.
  static List<AlertModel> seedAlerts({required String tankId}) {
    final now = DateTime.now();

    return [
      AlertModel.create(
        tankId: tankId,
        type: AlertType.system,
        severity: AlertSeverity.info,
        title: 'Water Quality Normal',
        message: 'All monitored parameters are within their configured ranges.',
        recommendation:
            'No action needed. Continue the usual feeding and observation '
            'routine.',
        createdAt: now.subtract(const Duration(minutes: 12)),
      ),
      AlertModel.create(
        tankId: tankId,
        type: AlertType.device,
        severity: AlertSeverity.info,
        title: 'Running in Demo Mode',
        message:
            'ICAS is showing simulated readings because no ESP32 sensor node '
            'has been paired yet.',
        recommendation:
            'Connect the ESP32 to the MQTT broker, then enable MQTT in the '
            'app settings.',
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      AlertModel.create(
        tankId: tankId,
        type: AlertType.turbidity,
        severity: AlertSeverity.warning,
        title: 'Turbidity Rose After Feeding',
        message:
            'Turbidity reached 34.2 NTU, above the normal limit of 25 NTU, '
            'about an hour after the evening feed.',
        recommendation:
            'Remove uneaten feed and reduce the portion size slightly at the '
            'next feeding.',
        createdAt: now.subtract(const Duration(days: 1, hours: 3)),
      ),
      AlertModel.create(
        tankId: tankId,
        type: AlertType.temperature,
        severity: AlertSeverity.critical,
        title: 'Water Temperature Too High',
        message:
            'Temperature reached 31.6 \u00B0C, which is above the safe limit '
            'of 30 \u00B0C for crayfish.',
        recommendation:
            'Shade the tank, increase aeration, and add cool water gradually. '
            'Do not change more than 20% of the volume at once.',
        createdAt: now.subtract(const Duration(days: 2, hours: 6)),
        isRead: true,
      ),
    ];
  }

  /// The message the assistant opens the conversation with.
  static ChatMessageModel chatGreeting() {
    return ChatMessageModel.fromAssistant(
      'Hello! I am the ICAS Assistant. Ask me about your tank, for example '
      '"What is the current pH?" or "How is my tank?".',
    );
  }

  /// Placeholder camera result until the YOLO model exists.
  ///
  /// Fixed to [CrayfishActivity.normalActivity] on purpose: inventing molting
  /// detections would misrepresent what the system can currently do.
  static MoltingEventModel currentActivity({required String tankId}) {
    return MoltingEventModel.create(
      tankId: tankId,
      activity: CrayfishActivity.normalActivity,
      detectedAt: DateTime.now(),
      notes: 'Simulated observation. Camera monitoring is not yet implemented.',
    );
  }

  /// A short history for the molting screen.
  static List<MoltingEventModel> seedMoltingEvents({required String tankId}) {
    final now = DateTime.now();

    return [
      MoltingEventModel.create(
        tankId: tankId,
        activity: CrayfishActivity.normalActivity,
        detectedAt: now.subtract(const Duration(hours: 4)),
        notes: 'Active feeding observed.',
      ),
      MoltingEventModel.create(
        tankId: tankId,
        activity: CrayfishActivity.lowMovement,
        detectedAt: now.subtract(const Duration(days: 3, hours: 5)),
        notes: 'Reduced movement for several hours, recovered on its own.',
      ),
      MoltingEventModel.create(
        tankId: tankId,
        activity: CrayfishActivity.moltingDetected,
        detectedAt: now.subtract(const Duration(days: 9)),
        notes: 'Shed exoskeleton found near the shelter.',
      ),
    ];
  }

  /// Returns [base] nudged randomly by up to +/- [spread].
  static double _drift(
    Random random,
    double base,
    double spread,
    int decimals,
  ) {
    final offset = (random.nextDouble() * 2 - 1) * spread;
    return double.parse((base + offset).toStringAsFixed(decimals));
  }
}
