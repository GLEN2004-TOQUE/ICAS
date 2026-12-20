import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/mqtt/mqtt_config.dart';
import '../../../../core/mqtt/mqtt_service.dart';
import '../../../../core/providers/app_providers.dart';
import '../../../../core/theme/app_colors.dart';

/// One line describing the sensor link, e.g. `Sensors connected (simulated)`.
class MqttStatusLabel extends ConsumerWidget {
  const MqttStatusLabel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final status =
        ref.watch(mqttStatusProvider).value ??
        MqttConnectionStatus.disconnected;
    final firebaseConfigured = ref
        .watch(firebaseSensorDataSourceProvider)
        .isConfigured;

    final (text, icon, color) = () {
      if (status != MqttConnectionStatus.connected &&
          status != MqttConnectionStatus.connecting &&
          firebaseConfigured) {
        return (
          'Sensors connected (Firebase)',
          Icons.sensors,
          AppColors.statusNormal,
        );
      }

      return switch (status) {
        MqttConnectionStatus.connected => (
          MqttConfig.current.enabled
              ? 'Sensors connected'
              : 'Sensors connected (simulated)',
          Icons.sensors,
          AppColors.statusNormal,
        ),
        MqttConnectionStatus.connecting => (
          'Connecting to sensors...',
          Icons.sensors,
          AppColors.statusWarning,
        ),
        MqttConnectionStatus.disconnected => (
          'Sensors disconnected',
          Icons.sensors_off,
          theme.colorScheme.onSurfaceVariant,
        ),
        MqttConnectionStatus.error => (
          'Sensor connection failed',
          Icons.sensors_off,
          AppColors.statusCritical,
        ),
      };
    }();

    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
