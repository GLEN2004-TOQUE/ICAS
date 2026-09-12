import 'dart:async';
import 'dart:math';

import '../constants/app_constants.dart';
import '../constants/mqtt_topics.dart';
import 'mqtt_config.dart';

/// A message as it arrives from (or is sent to) the broker.
///
/// The payload is already decoded into a map so callers never touch raw JSON.
class MqttMessage {
  const MqttMessage({required this.topic, required this.payload});

  final String topic;
  final Map<String, dynamic> payload;
}

/// Lifecycle of the broker connection, surfaced in the dashboard.
enum MqttConnectionStatus { disconnected, connecting, connected, error }

/// The contract every MQTT implementation must satisfy.
///
/// The rest of the app depends only on this interface. That is the whole point
/// of the abstraction: replacing [SimulatedMqttService] with a real
/// `mqtt_client` implementation requires no changes in the repositories,
/// providers or widgets.
abstract interface class MqttService {
  /// Every message received on a subscribed topic.
  Stream<MqttMessage> get messages;

  /// Connection state changes.
  Stream<MqttConnectionStatus> get statusChanges;

  MqttConnectionStatus get status;

  Future<void> connect();

  Future<void> disconnect();

  /// Sends a command towards the ESP32, e.g. on `icas/tank/001/commands`.
  Future<void> publish(String topic, Map<String, dynamic> payload);
}

/// Stand-in for the real broker, used while no hardware exists.
///
/// It behaves like the finished system on purpose: a timer plays the part of
/// the ESP32 and publishes payloads in exactly the JSON shape agreed for
/// `icas/tank/001/readings`. Because the app consumes those payloads through
/// [MqttService], the data path Sensors -> MQTT -> Flutter -> SQLite is already
/// exercised end to end today, and only the transport is fake.
class SimulatedMqttService implements MqttService {
  SimulatedMqttService({
    this.tankId = TankDefaults.defaultTankId,
    this.deviceId = TankDefaults.defaultDeviceId,
    Random? random,
  }) : _random = random ?? Random();

  final String tankId;
  final String deviceId;
  final Random _random;

  final StreamController<MqttMessage> _messages =
      StreamController<MqttMessage>.broadcast();
  final StreamController<MqttConnectionStatus> _statuses =
      StreamController<MqttConnectionStatus>.broadcast();

  Timer? _timer;
  MqttConnectionStatus _status = MqttConnectionStatus.disconnected;

  bool _hasEmittedFirstReading = false;

  @override
  Stream<MqttMessage> get messages => _messages.stream;

  @override
  Stream<MqttConnectionStatus> get statusChanges => _statuses.stream;

  @override
  MqttConnectionStatus get status => _status;

  @override
  Future<void> connect() async {
    if (_timer != null) return;

    _setStatus(MqttConnectionStatus.connecting);
    // A short pause makes the dashboard's "connecting" state visible, the same
    // way a real TCP handshake would.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    _setStatus(MqttConnectionStatus.connected);

    _emitReading();
    _timer = Timer.periodic(
      AppDurations.mockReadingInterval,
      (_) => _emitReading(),
    );
  }

  @override
  Future<void> disconnect() async {
    _timer?.cancel();
    _timer = null;
    _setStatus(MqttConnectionStatus.disconnected);
  }

  @override
  Future<void> publish(String topic, Map<String, dynamic> payload) async {
    // Nothing to send to while the broker is simulated. The real
    // implementation will forward this to the ESP32 command topic.
  }

  void dispose() {
    _timer?.cancel();
    _messages.close();
    _statuses.close();
  }

  void _setStatus(MqttConnectionStatus next) {
    _status = next;
    if (!_statuses.isClosed) _statuses.add(next);
  }

  void _emitReading() {
    if (_messages.isClosed) return;

    final topic = MqttTopics.readings(MqttTopics.tankNumberFromId(tankId));
    _messages.add(MqttMessage(topic: topic, payload: _buildPayload()));
  }

  /// Produces the agreed ESP32 payload.
  ///
  /// The first payload uses the exact demo values so the dashboard always
  /// opens on the numbers documented in the thesis; later ones drift slightly
  /// to show that the UI updates live.
  Map<String, dynamic> _buildPayload() {
    final firstReading = !_hasEmittedFirstReading;
    _hasEmittedFirstReading = true;

    return {
      'device_id': deviceId,
      'tank_id': tankId,
      'temperature': firstReading
          ? MockSensorBaseline.temperature
          : _drift(MockSensorBaseline.temperature, 0.4),
      'ph': firstReading
          ? MockSensorBaseline.ph
          : _drift(MockSensorBaseline.ph, 0.15),
      'turbidity': firstReading
          ? MockSensorBaseline.turbidity
          : _drift(MockSensorBaseline.turbidity, 2.0),
      'water_level': firstReading
          ? MockSensorBaseline.waterLevel
          : _drift(MockSensorBaseline.waterLevel, 1.5),
      'timestamp': DateTime.now().toUtc().toIso8601String(),
    };
  }

  /// Returns [base] nudged by up to +/- [spread], rounded like a real sensor.
  double _drift(double base, double spread) {
    final offset = (_random.nextDouble() * 2 - 1) * spread;
    return double.parse((base + offset).toStringAsFixed(2));
  }
}

/// ---------------------------------------------------------------------------
/// FUTURE WORK: the real broker client.
///
/// When the Mosquitto broker and ESP32 exist, add `mqtt_client` to
/// pubspec.yaml and create `RealMqttService implements MqttService` here:
///
///   1. `MqttServerClient(config.brokerHost, clientId)`
///   2. `client.keepAlivePeriod = config.keepAliveSeconds`
///   3. `await client.connect(config.username, config.password)`
///   4. subscribe to `MqttTopics.subscriptionsFor(tankNumber)`
///   5. map `client.updates` into [MqttMessage] and add them to [messages]
///
/// Then switch on [MqttConfig.enabled] inside `mqttServiceProvider` so the
/// simulated service is only used when the broker is turned off. No other file
/// needs to change.
/// ---------------------------------------------------------------------------
