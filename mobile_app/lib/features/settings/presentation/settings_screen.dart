import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/mqtt_topics.dart';
import '../../../core/mqtt/mqtt_config.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../domain/entities/sensor_reading.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/tank_selector.dart';
import '../../authentication/presentation/login_screen.dart';

/// Settings, integration status and local-data diagnostics.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendingAsync = ref.watch(pendingSyncCountProvider);
    final isOnline = ref.watch(isOnlineProvider).value ?? false;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: theme.scaffoldBackgroundColor,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSpacing.maxContentWidth,
          ),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenHorizontal,
              AppSpacing.xs,
              AppSpacing.screenHorizontal,
              AppSpacing.xl,
            ),
            children: [
              const SectionHeader(
                title: 'Application',
                subtitle: 'App identity and monitored system',
              ),
              const SizedBox(height: AppSpacing.sm),
              _SettingsGroup(
                children: [
                  const _SettingsTile(
                    icon: Icons.info_outline,
                    title: AppInfo.fullName,
                    subtitle: 'Version ${AppInfo.version} · Prototype',
                  ),
                  _SettingsTile(
                    icon: Icons.water_drop_outlined,
                    title: 'Monitored tank',
                    subtitle:
                        '${ref.watch(currentTankNameProvider)} (${ref.watch(currentTankIdProvider)}). Tank 01 is ESP32 #1 and Tank 02 is ESP32 #2.',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              const TankSelector(),
              const SizedBox(height: AppSpacing.lg),
              const SectionHeader(
                title: 'Data synchronization',
                subtitle: 'Local storage and cloud upload state',
              ),
              const SizedBox(height: AppSpacing.sm),
              _SettingsGroup(
                children: [
                  _SettingsTile(
                    icon: isOnline
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_off_outlined,
                    title: 'Network status',
                    subtitle: isOnline
                        ? 'The device can connect to cloud services.'
                        : 'Readings are currently stored on this device only.',
                    trailing: StatusBadge(
                      label: isOnline ? 'Online' : 'Offline',
                      tone: isOnline ? StatusTone.normal : StatusTone.neutral,
                      compact: true,
                    ),
                  ),
                  _SettingsTile(
                    icon: Icons.pending_actions_outlined,
                    title: 'Pending uploads',
                    subtitle: switch (pendingAsync) {
                      AsyncData(:final value) =>
                        '$value readings stored locally',
                      AsyncError() => 'Could not read the local queue',
                      _ => 'Counting local readings...',
                    },
                    trailing: TextButton(
                      onPressed: () => _syncNow(context, ref),
                      child: const Text('Sync now'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              const SectionHeader(
                title: 'Integrations',
                subtitle: 'Hardware and service connections',
              ),
              const SizedBox(height: AppSpacing.sm),
              _SettingsGroup(
                children: [
                  _IntegrationTile(
                    icon: Icons.sensors_outlined,
                    title: 'ESP32 sensor node',
                    status: MqttConfig.current.enabled
                        ? 'Live MQTT'
                        : 'Simulated',
                    detail: MqttConfig.current.enabled
                        ? 'Readings arrive from the ESP32 over MQTT.'
                        : 'A timer generates readings until hardware is connected.',
                    tone: MqttConfig.current.enabled
                        ? StatusTone.normal
                        : StatusTone.info,
                  ),
                  _IntegrationTile(
                    icon: Icons.hub_outlined,
                    title: 'MQTT broker',
                    status: MqttConfig.current.enabled ? 'Enabled' : 'Disabled',
                    detail: MqttConfig.current.enabled
                        ? '${MqttConfig.current.brokerHost}:${MqttConfig.current.brokerPort} · ${MqttTopics.readings(MqttTopics.tankNumberFromId(ref.watch(currentTankIdProvider)))}'
                        : 'Topic: ${MqttTopics.readings(MqttTopics.tankNumberFromId(ref.watch(currentTankIdProvider)))}',
                    tone: MqttConfig.current.enabled
                        ? StatusTone.normal
                        : StatusTone.neutral,
                  ),
                  _IntegrationTile(
                    icon: Icons.cloud_outlined,
                    title: 'Firebase',
                    status: 'Firestore live',
                    detail:
                        'Live snapshot tanks/${ref.watch(currentTankIdProvider)}. Hourly history is kept in readings, and 8-hour research slots are kept in research_collections. Previous records are not replaced.',
                    tone: StatusTone.normal,
                  ),
                  const _IntegrationTile(
                    icon: Icons.psychology_outlined,
                    title: 'Rule-based assistant',
                    status: 'On device',
                    detail:
                        'The assistant currently responds using local rules.',
                    tone: StatusTone.info,
                  ),
                  _IntegrationTile(
                    icon: Icons.videocam_outlined,
                    title: 'Camera',
                    status: CameraConfig.streamUrl.trim().isEmpty
                        ? 'Set on Crayfish Activity'
                        : 'Live view',
                    detail: CameraConfig.streamUrl.trim().isEmpty
                        ? 'Open Crayfish Activity and enter the Raspberry Pi stream address.'
                        : 'Live YOLO camera at ${CameraConfig.streamUrl}.',
                    tone: CameraConfig.streamUrl.trim().isEmpty
                        ? StatusTone.neutral
                        : StatusTone.normal,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              const SectionHeader(
                title: 'Safe ranges',
                subtitle: 'Thresholds used to classify sensor readings',
              ),
              const SizedBox(height: AppSpacing.sm),
              _SettingsGroup(
                children: [
                  for (final parameter in SensorParameter.values)
                    _SettingsTile(
                      icon: SensorIcons.forParameter(parameter),
                      title: parameter.label,
                      subtitle:
                          'Normal ${_range(parameter, normal: true)} · Warning range ${_range(parameter, normal: false)}',
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              const SectionHeader(
                title: 'Account',
                subtitle: 'Identity and access',
              ),
              const SizedBox(height: AppSpacing.sm),
              _SettingsGroup(
                children: [
                  _SettingsTile(
                    icon: Icons.person_outline,
                    title: 'Sign in',
                    subtitle:
                        'Authentication is prepared for the next release.',
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const LoginScreen(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              const SectionHeader(
                title: 'Local data',
                subtitle: 'Manage information stored on this device',
              ),
              const SizedBox(height: AppSpacing.sm),
              _SettingsGroup(
                children: [
                  _SettingsTile(
                    icon: Icons.delete_outline,
                    iconColor: AppColors.statusCritical,
                    title: 'Clear local data',
                    subtitle: 'Remove all readings, alerts, and chat messages from this device.',
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _confirmClear(context, ref),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _range(SensorParameter parameter, {required bool normal}) {
    final threshold = parameter.threshold;
    final low = normal ? threshold.normalMin : threshold.warningMin;
    final high = normal ? threshold.normalMax : threshold.warningMax;
    final unit = parameter.unit.isEmpty ? '' : ' ${parameter.unit}';
    return '${low.toStringAsFixed(parameter.decimals)}–${high.toStringAsFixed(parameter.decimals)}$unit';
  }

  Future<void> _syncNow(BuildContext context, WidgetRef ref) async {
    final result = await ref.read(syncServiceProvider).syncNow();
    ref.invalidate(pendingSyncCountProvider);

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result == null
              ? 'A sync is already running.'
              : result.skippedBecauseOffline
              ? 'Sync skipped while the device is offline.'
              : 'Uploaded ${result.uploadedCount}; ${result.remainingCount} still pending. Firebase is not configured yet.',
        ),
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear local data?'),
        content: const Text(
          'All readings, alerts, and chat messages stored on this device will be deleted. Pending uploads cannot be recovered.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.statusCritical,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Clear data'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await ref.read(sensorLocalDataSourceProvider).deleteAll();
    await ref.read(alertLocalDataSourceProvider).deleteAll();
    await ref.read(chatLocalDataSourceProvider).deleteAll();
    ref.invalidate(pendingSyncCountProvider);
    ref.invalidate(alertChangesProvider);

    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Local data cleared.')));
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var index = 0; index < children.length; index++) ...[
            children[index],
            if (index != children.length - 1)
              const Divider(indent: 52, endIndent: AppSpacing.md),
          ],
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
    this.iconColor,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = iconColor ?? theme.colorScheme.primary;

    return ListTile(
      minVerticalPadding: AppSpacing.sm,
      leading: Icon(icon, size: 22, color: color),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: trailing,
      onTap: onTap,
    );
  }
}

class _IntegrationTile extends StatelessWidget {
  const _IntegrationTile({
    required this.icon,
    required this.title,
    required this.status,
    required this.detail,
    required this.tone,
  });

  final IconData icon;
  final String title;
  final String status;
  final String detail;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    return _SettingsTile(
      icon: icon,
      title: title,
      subtitle: detail,
      trailing: StatusBadge(label: status, tone: tone, compact: true),
    );
  }
}
