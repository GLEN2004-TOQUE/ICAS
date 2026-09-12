/// Connection settings for the future MQTT broker.
///
/// [enabled] is `false` for this prototype. While it is false the app uses
/// [SimulatedMqttService] and never opens a socket, which is what lets ICAS
/// run with no broker, no ESP32 and no network at all.
///
/// To go live later: add the `mqtt_client` package, set [enabled] to `true`,
/// fill in [brokerHost], and implement the real client described in
/// `mqtt_service.dart`.
class MqttConfig {
  const MqttConfig({
    this.enabled = false,
    this.brokerHost = 'localhost',
    this.brokerPort = 1883,
    this.clientIdPrefix = 'icas_mobile',
    this.username,
    this.password,
    this.keepAliveSeconds = 30,
    this.autoReconnect = true,
  });

  /// Master switch. `false` keeps the app in simulated mode.
  final bool enabled;

  /// Hostname or IP of the Mosquitto broker on the local network.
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
