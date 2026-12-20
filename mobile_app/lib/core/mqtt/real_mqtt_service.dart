import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:mqtt_client/mqtt_client.dart' as broker;
import 'package:mqtt_client/mqtt_server_client.dart';

import '../constants/mqtt_topics.dart';
import 'mqtt_config.dart';
import 'mqtt_service.dart';

/// Live MQTT client that receives ESP32 readings from the broker.
class RealMqttService implements MqttService {
  RealMqttService({required this.config, required this.tankId});

  final MqttConfig config;
  final String tankId;

  final StreamController<MqttMessage> _messages =
      StreamController<MqttMessage>.broadcast();
  final StreamController<MqttConnectionStatus> _statuses =
      StreamController<MqttConnectionStatus>.broadcast();

  MqttServerClient? _client;
  StreamSubscription<List<broker.MqttReceivedMessage<broker.MqttMessage>>>?
      _updates;
  MqttConnectionStatus _status = MqttConnectionStatus.disconnected;
  bool _intentionallyDisconnected = false;

  @override
  Stream<MqttMessage> get messages => _messages.stream;

  @override
  Stream<MqttConnectionStatus> get statusChanges => _statuses.stream;

  @override
  MqttConnectionStatus get status => _status;

  @override
  Future<void> connect() async {
    if (_client != null) return;

    _intentionallyDisconnected = false;
    _setStatus(MqttConnectionStatus.connecting);

    final clientId =
        '${config.clientIdPrefix}_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(9999)}';

    final client = MqttServerClient.withPort(
      config.brokerHost,
      clientId,
      config.brokerPort,
    );
    client.logging(on: false);
    client.keepAlivePeriod = config.keepAliveSeconds;
    client.autoReconnect = config.autoReconnect;
    client.resubscribeOnAutoReconnect = true;
    client.setProtocolV311();
    client.connectionMessage = broker.MqttConnectMessage()
        .withClientIdentifier(clientId)
        .startClean()
        .withWillQos(broker.MqttQos.atLeastOnce);

    client.onDisconnected = () {
      if (_intentionallyDisconnected) {
        _setStatus(MqttConnectionStatus.disconnected);
      } else {
        _setStatus(MqttConnectionStatus.error);
      }
    };
    client.onConnected = () => _setStatus(MqttConnectionStatus.connected);
    client.onAutoReconnect = () => _setStatus(MqttConnectionStatus.connecting);
    client.onAutoReconnected = () {
      _subscribe(client);
      _setStatus(MqttConnectionStatus.connected);
    };

    _client = client;

    try {
      if (config.username != null) {
        await client.connect(config.username, config.password);
      } else {
        await client.connect();
      }
    } catch (_) {
      _setStatus(MqttConnectionStatus.error);
      client.disconnect();
      _client = null;
      return;
    }

    if (client.connectionStatus?.state != broker.MqttConnectionState.connected) {
      _setStatus(MqttConnectionStatus.error);
      client.disconnect();
      _client = null;
      return;
    }

    _subscribe(client);
    _listen(client);
    _setStatus(MqttConnectionStatus.connected);
  }

  @override
  Future<void> disconnect() async {
    _intentionallyDisconnected = true;
    await _updates?.cancel();
    _updates = null;
    _client?.autoReconnect = false;
    _client?.disconnect();
    _client = null;
    _setStatus(MqttConnectionStatus.disconnected);
  }

  @override
  Future<void> publish(String topic, Map<String, dynamic> payload) async {
    final client = _client;
    if (client == null ||
        client.connectionStatus?.state != broker.MqttConnectionState.connected) {
      return;
    }

    final builder = broker.MqttClientPayloadBuilder()
      ..addString(jsonEncode(payload));
    final bytes = builder.payload;
    if (bytes == null) return;
    client.publishMessage(topic, broker.MqttQos.atLeastOnce, bytes);
  }

  void dispose() {
    unawaited(disconnect());
    _messages.close();
    _statuses.close();
  }

  void _subscribe(MqttServerClient client) {
    final tankNumber = MqttTopics.tankNumberFromId(tankId);
    for (final topic in MqttTopics.subscriptionsFor(tankNumber)) {
      client.subscribe(topic, broker.MqttQos.atLeastOnce);
    }
  }

  void _listen(MqttServerClient client) {
    _updates?.cancel();
    final updates = client.updates;
    if (updates == null) return;

    _updates = updates.listen((messages) {
      for (final received in messages) {
        final publish = received.payload;
        if (publish is! broker.MqttPublishMessage) continue;

        final raw = broker.MqttPublishPayload.bytesToStringAsString(
          publish.payload.message,
        );

        try {
          final decoded = jsonDecode(raw);
          if (decoded is! Map) continue;

          if (!_messages.isClosed) {
            _messages.add(
              MqttMessage(
                topic: received.topic,
                payload: Map<String, dynamic>.from(decoded),
              ),
            );
          }
        } on FormatException {
          continue;
        }
      }
    });
  }

  void _setStatus(MqttConnectionStatus next) {
    _status = next;
    if (!_statuses.isClosed) _statuses.add(next);
  }
}
