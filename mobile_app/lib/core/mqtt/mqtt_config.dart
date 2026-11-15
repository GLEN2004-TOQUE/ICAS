/// Connection settings for the MQTT broker that the ESP32 publishes to.
///
/// [enabled] is `true` so the phone shows live tank readings. Set it back to
/// `false` to use [SimulatedMqttService] without hardware.
///
/// [brokerHost] must match `MQTT_BROKER` in
/// `firmware/icas_water_monitor/icas_water_monitor.ino`.
class MqttConfig {
  const MqttConfig({
    this.enabled = true,
    this.brokerHost = 'broker.hivemq.com',
    this.brokerPort = 1883,
    this.clientIdPrefix = 'icas_mobile',
    this.username,
    this.password,
    this.keepAliveSeconds = 30,
    this.autoReconnect = true,
  });

  /// Master switch. `false` keeps the app in simulated mode.
  final bool enabled;

  /// Hostname or IP of the MQTT broker. Must match the ESP32 firmware.
  final String brokerHost;

  /// 1883 for plain MQTT, 8883 once TLS is configured.
  final int brokerPort;

  /// Brokers reject duplicate client ids, so a random suffix is appended.
  final String clientIdPrefix;

  final String? username;
  final String? password;

  final int keepAliveSeconds;
  final bool autoReconnect;

  /// The configuration the app currently runs with.
  static const MqttConfig current = MqttConfig();

  MqttConfig copyWith({
    bool? enabled,
    String? brokerHost,
    int? brokerPort,
    String? username,
    String? password,
  }) {
    return MqttConfig(
      enabled: enabled ?? this.enabled,
      brokerHost: brokerHost ?? this.brokerHost,
      brokerPort: brokerPort ?? this.brokerPort,
      clientIdPrefix: clientIdPrefix,
      username: username ?? this.username,
      password: password ?? this.password,
      keepAliveSeconds: keepAliveSeconds,
      autoReconnect: autoReconnect,
    );
  }
}
