/// Global, hard-coded values for the ICAS application.
///
/// Keeping these in one place means a threshold is only ever defined once,
/// so the dashboard, the tank status card and the AI assistant can never
/// disagree about whether a reading is healthy.
library;

/// Raspberry Pi camera that the Crayfish Activity screen displays.
///
/// [streamUrl] is the YOLO page from `python detection/yolo_web.py`
/// (`http://<pi-ip>:5001/`), the same address that works in Chrome.
/// The app reads `/video_feed` on that server. Leave it empty to type
/// the address on the Crayfish Activity screen. The phone and the Pi
/// must be on the same Wi-Fi, and that server has to stay running.
class CameraConfig {
  const CameraConfig._();

  static const String streamUrl = 'http://192.168.18.170:5001/';
}

/// Application identity, shown in the splash screen and dashboard header.
class AppInfo {
  const AppInfo._();

  static const String shortName = 'ICAS';
  static const String fullName = 'Intelligent Crayfish Assistant System';
  static const String version = '0.1.0';
}

/// One ESP32 and the tank it measures.
class TankOption {
  const TankOption({
    required this.id,
    required this.name,
    required this.deviceId,
  });

  final String id;
  final String name;
  final String deviceId;
}

/// The tanks this build monitors.
///
/// ESP32 #1 writes `tank_001` and ESP32 #2 writes `tank_002`. The selected
/// tank follows [TankDefaults.tanks] so both units keep separate histories.
class TankDefaults {
  const TankDefaults._();

  static const String defaultTankId = 'tank_001';
  static const String defaultTankName = 'Tank 01';
  static const String defaultDeviceId = 'esp32_001';

  static const List<TankOption> tanks = [
    TankOption(id: 'tank_001', name: 'Tank 01', deviceId: 'esp32_001'),
    TankOption(id: 'tank_002', name: 'Tank 02', deviceId: 'esp32_002'),
  ];

  static String nameFor(String tankId) {
    for (final tank in tanks) {
      if (tank.id == tankId) return tank.name;
    }
    return tankId;
  }
}

/// Describes when a single sensor value is considered healthy.
///
/// A value inside [normalMin] .. [normalMax] is NORMAL.
/// A value outside that band but still inside [warningMin] .. [warningMax]
/// is a WARNING. Anything further out is CRITICAL.
class SensorThreshold {
  const SensorThreshold({
    required this.normalMin,
    required this.normalMax,
    required this.warningMin,
    required this.warningMax,
  });

  final double normalMin;
  final double normalMax;
  final double warningMin;
  final double warningMax;
}

/// Water-quality ranges suitable for freshwater crayfish aquaculture.
///
/// These are the values the future Python rule-based AI will also use, so
/// they are documented here as the single source of truth for the thesis.
class SensorThresholds {
  const SensorThresholds._();

  /// Crayfish grow best in warm but not hot water.
  static const SensorThreshold temperature = SensorThreshold(
    normalMin: 24.0,
    normalMax: 28.0,
    warningMin: 22.0,
    warningMax: 30.0,
  );

  /// Slightly alkaline water supports shell development.
  static const SensorThreshold ph = SensorThreshold(
    normalMin: 6.5,
    normalMax: 8.5,
    warningMin: 6.0,
    warningMax: 9.0,
  );

  /// Turbidity has no meaningful lower bound: clear water is good water.
  static const SensorThreshold turbidity = SensorThreshold(
    normalMin: 0.0,
    normalMax: 25.0,
    warningMin: 0.0,
    warningMax: 50.0,
  );

  /// Depth in centimetres measured from the bottom of the tank.
  static const SensorThreshold waterLevel = SensorThreshold(
    normalMin: 30.0,
    normalMax: 60.0,
    warningMin: 20.0,
    warningMax: 70.0,
  );
}

/// The demo sensor values used while no ESP32 exists.
///
/// These are the figures quoted in the thesis, and every one of them evaluates
/// to NORMAL against [SensorThresholds]. Both the simulated MQTT feed and the
/// seeded database history start from these numbers, so there is only one place
/// to change when real hardware arrives.
class MockSensorBaseline {
  const MockSensorBaseline._();

  static const double temperature = 25.4;
  static const double ph = 7.2;
  static const double turbidity = 18.5;
  static const double waterLevel = 42.0;
}

/// Timings used by the mock data feed and the sync service.
class AppDurations {
  const AppDurations._();

  /// How long the splash screen stays visible.
  static const Duration splashDelay = Duration(seconds: 2);

  /// How often the simulated ESP32 publishes a new reading.
  static const Duration mockReadingInterval = Duration(seconds: 10);

  /// How often the sync service looks for pending rows to upload.
  static const Duration syncInterval = Duration(minutes: 5);

  /// How often connectivity is re-checked.
  static const Duration connectivityCheckInterval = Duration(seconds: 15);
}

/// How many rows the history screen loads at once.
class AppLimits {
  const AppLimits._();

  static const int historyPageSize = 50;

  /// Upper bound for the research-window query. The export still emits every
  /// hourly slot in the study period; this only caps how many stored rows are
  /// loaded while choosing the reading for each hour.
  static const int researchHistoryLimit = 100000;

  /// Hourly documents loaded from one tank. Fourteen days need 336 rows;
  /// the extra room keeps readings from outside the study window.
  static const int firestoreHistoryLimit = 2000;

  static const int maxChatMessages = 200;
}
