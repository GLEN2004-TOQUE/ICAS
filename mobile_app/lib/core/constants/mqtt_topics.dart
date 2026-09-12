/// MQTT topic names used by the ICAS system.
///
/// Nothing here connects to a broker yet. The topics are defined now so that
/// the ESP32 firmware, the Python rule-based AI and this app all agree on the
/// same contract when they are built later.
///
/// Topic layout:  icas/tank/{tankNumber}/{channel}
class MqttTopics {
  const MqttTopics._();

  static const String rootPrefix = 'icas/tank';

  /// Sensor payloads published by the ESP32.
  static String readings(String tankNumber) => '$rootPrefix/$tankNumber/readings';

  /// Alerts raised by the Python rule-based AI.
  static String alerts(String tankNumber) => '$rootPrefix/$tankNumber/alerts';

  /// Device heartbeat / online status.
  static String status(String tankNumber) => '$rootPrefix/$tankNumber/status';

  /// Advice sent back to this app by the Python rule-based AI.
  static String recommendations(String tankNumber) =>
      '$rootPrefix/$tankNumber/recommendations';

  /// Commands this app publishes towards the ESP32 (for example: feed now).
  static String commands(String tankNumber) => '$rootPrefix/$tankNumber/commands';

  /// Every topic this app will subscribe to for a given tank.
  static List<String> subscriptionsFor(String tankNumber) => [
        readings(tankNumber),
        alerts(tankNumber),
        status(tankNumber),
        recommendations(tankNumber),
      ];

  /// `tank_001` is stored in the database, but topics use only the number.
  static String tankNumberFromId(String tankId) =>
      tankId.replaceAll(RegExp(r'[^0-9]'), '');
}
