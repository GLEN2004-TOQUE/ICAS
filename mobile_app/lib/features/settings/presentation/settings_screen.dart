import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/mqtt_topics.dart';
import '../../../core/mqtt/mqtt_config.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/entities/sensor_reading.dart';
import '../../authentication/presentation/login_screen.dart';

/// Settings, integration status and diagnostics.
///
/// This screen doubles as the honest status board for the thesis: it lists every
/// planned integration and whether it is actually connected, so a demo never
/// has to claim more than the app really does.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendingAsync = ref.watch(pendingSyncCountProvider);
    final isOnline = ref.watch(isOnlineProvider).value ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const _SectionHeader('Application'),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text(AppInfo.fullName),
            subtitle: const Text('Version ${AppInfo.version} \u00B7 prototype'),
          ),
          ListTile(
            leading: const Icon(Icons.water_drop_outlined),
            title: const Text('Monitored tank'),
            subtitle: Text(
              '${ref.watch(currentTankNameProvider)} '
              '(${ref.watch(currentTankIdProvider)})',
            ),
          ),

          const _SectionHeader('Data synchronisation'),
          ListTile(
            leading: Icon(
              isOnline ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
              color: isOnline ? AppColors.online : AppColors.offline,
            ),
            title: Text(isOnline ? 'Online' : 'Offline'),
            subtitle: Text(
              isOnline
                  ? 'Readings can be uploaded once Firebase is configured.'
                  : 'Readings are being saved on this device only.',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.pending_actions),
            title: const Text('Readings waiting to upload'),
            subtitle: Text(
              switch (pendingAsync) {
                AsyncData(:final value) => '$value stored locally as pending',
                AsyncError() => 'Could not read the local queue',
                _ => 'Counting...',
              },
            ),
            trailing: TextButton(
              onPressed: () async {
                final result = await ref.read(syncServiceProvider).syncNow();
                ref.invalidate(pendingSyncCountProvider);

                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      result == null
                          ? 'A sync is already running.'
                          : result.skippedBecauseOffline
                              ? 'Skipped: this device is offline.'
                              : 'Uploaded ${result.uploadedCount}, '
                                  '${result.remainingCount} still pending. '
                                  'Firebase is not configured yet.',
                    ),
                  ),
                );
              },
              child: const Text('Sync now'),
            ),
          ),

          const _SectionHeader('Integrations'),
          const _IntegrationTile(
            icon: Icons.sensors,
            title: 'ESP32 sensor node',
            status: 'Simulated',
            detail: 'A timer generates readings in place of real hardware.',
            isActive: false,
          ),
          _IntegrationTile(
            icon: Icons.hub_outlined,
            title: 'MQTT broker',
            status: MqttConfig.current.enabled ? 'Enabled' : 'Disabled',
            detail: 'Topic: '
                '${MqttTopics.readings(MqttTopics.tankNumberFromId(ref.watch(currentTankIdProvider)))}',
            isActive: MqttConfig.current.enabled,
          ),
          const _IntegrationTile(
            icon: Icons.cloud_outlined,
            title: 'Firebase',
            status: 'Not configured',
            detail: 'Authentication, Firestore and Cloud Messaging are pending.',
            isActive: false,
          ),
          const _IntegrationTile(
            icon: Icons.psychology_outlined,
            title: 'Python rule-based AI',
            status: 'Not connected',
            detail: 'The assistant currently answers using on-device rules.',
            isActive: false,
          ),
          const _IntegrationTile(
            icon: Icons.videocam_outlined,
            title: 'Camera / molting detection',
            status: 'Not installed',
            detail: 'Crayfish activity is simulated until YOLO is added.',
            isActive: false,
          ),

          const _SectionHeader('Safe ranges'),
          for (final parameter in SensorParameter.values)
            ListTile(
              leading: Icon(SensorIcons.forParameter(parameter)),
              title: Text(parameter.label),
              subtitle: Text(
                'Normal ${_range(parameter, normal: true)} \u00B7 '
                'Warning outside ${_range(parameter, normal: false)}',
              ),
            ),

          const _SectionHeader('Account'),
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: const Text('Sign in'),
            subtitle: const Text(
              'Firebase Authentication is not configured. The screens exist '
              'for the next development stage.',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
            ),
          ),

          const _SectionHeader('Local data'),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: Colors.red),
            title: const Text('Clear local data'),
            subtitle: const Text(
              'Removes all readings, alerts and chat messages from this device.',
            ),
            onTap: () => _confirmClear(context, ref),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  String _range(SensorParameter parameter, {required bool normal}) {
    final threshold = parameter.threshold;
    final low = normal ? threshold.normalMin : threshold.warningMin;
    final high = normal ? threshold.normalMax : threshold.warningMax;
    final unit = parameter.unit.isEmpty ? '' : ' ${parameter.unit}';
    return '${low.toStringAsFixed(1)}\u2013${high.toStringAsFixed(1)}$unit';
  }

  /// Destructive, so it asks first.
  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear local data?'),
        content: const Text(
          'All readings, alerts and chat messages stored on this device will be '
          'deleted. Anything not yet uploaded cannot be recovered.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await ref.read(sensorLocalDataSourceProvider).deleteAll();
    await ref.read(alertLocalDataSourceProvider).deleteAll();
    await ref.read(chatLocalDataSourceProvider).deleteAll();

    // Force every screen to re-read from the now-empty database.
    ref.invalidate(pendingSyncCountProvider);
    ref.invalidate(alertChangesProvider);

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Local data cleared.')),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
      child: Text(
        title.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

/// One row in the integrations list, with a coloured status pill.
class _IntegrationTile extends StatelessWidget {
  const _IntegrationTile({
    required this.icon,
    required this.title,
    required this.status,
    required this.detail,
    required this.isActive,
  });

  final IconData icon;
  final String title;
  final String status;
  final String detail;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = isActive ? AppColors.statusNormal : AppColors.offline;

    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(title),
      subtitle: Text(detail),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          status,
          style: theme.textTheme.labelSmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
