import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../../../../core/mqtt/mqtt_service.dart';
import '../../../../core/providers/app_providers.dart';
import '../../../../core/theme/app_colors.dart';

/// ONLINE / OFFLINE pill for the dashboard header.
///
/// "Online" here means *internet reachable*, which is what decides whether
/// Firebase sync can run. That is deliberately different from the MQTT status
/// shown by [MqttStatusLabel]: the sensors sit on the local network, so ICAS can
/// be receiving live readings while having no internet at all. Collapsing the
/// two into one indicator would hide exactly that case.
class ConnectionStatusBadge extends ConsumerWidget {
  const ConnectionStatusBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Treat "still checking" as offline: claiming to be online before the check
    // finishes would be the more misleading of the two guesses.
    final isOnline = ref.watch(isOnlineProvider).value ?? false;

    final color = isOnline ? AppColors.online : AppColors.offline;
    final label = isOnline ? 'ONLINE' : 'OFFLINE';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isOnline ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
          ),
        ],
      ),
    );
  }
}

/// One line describing the sensor link, e.g. `Sensors connected (simulated)`.
class MqttStatusLabel extends ConsumerWidget {
  const MqttStatusLabel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final status =
        ref.watch(mqttStatusProvider).value ?? MqttConnectionStatus.disconnected;

    final (text, icon, color) = switch (status) {
      MqttConnectionStatus.connected => (
          'Sensors connected (simulated)',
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

    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Text(
          text,
          style: theme.textTheme.bodySmall?.copyWith(color: color),
        ),
      ],
    );
  }
}
