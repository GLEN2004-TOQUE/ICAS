import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/mqtt/mqtt_config.dart';
import '../../../core/mqtt/mqtt_service.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../domain/entities/sensor_reading.dart';
import '../../../shared/widgets/error_widget.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/sensor_trend_chart.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../molting/presentation/molting_screen.dart';
import '../../sensor_history/presentation/sensor_history_controller.dart';
import '../../settings/presentation/settings_screen.dart';
import 'dashboard_controller.dart';
import 'widgets/sensor_card.dart';
import 'widgets/tank_status_card.dart';

/// Current system health, live water readings and the most useful trend.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final readingAsync = ref.watch(latestReadingProvider);
    final historyAsync = ref.watch(sensorHistoryProvider);
    final tankName = ref.watch(currentTankNameProvider);
    final mqttStatus =
        ref.watch(mqttStatusProvider).value ??
        MqttConnectionStatus.disconnected;
    final firebaseConfigured = ref
        .watch(firebaseSensorDataSourceProvider)
        .isConfigured;
    final connection = _connectionPresentation(
      mqttStatus,
      firebaseConfigured: firebaseConfigured,
    );

    return Scaffold(
      body: SafeArea(
        child: switch (readingAsync) {
          AsyncError(:final error) => AppErrorWidget.fromError(
            error,
            onRetry: () => ref.invalidate(latestReadingProvider),
          ),
          _ => RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(latestReadingProvider);
              ref.invalidate(sensorHistoryProvider);
            },
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.maxContentWidth,
                ),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    MediaQuery.sizeOf(context).width >= 600
                        ? AppSpacing.wideScreenHorizontal
                        : AppSpacing.screenHorizontal,
                    AppSpacing.sm,
                    MediaQuery.sizeOf(context).width >= 600
                        ? AppSpacing.wideScreenHorizontal
                        : AppSpacing.screenHorizontal,
                    AppSpacing.lg,
                  ),
                  children: [
                    _DashboardHeader(status: readingAsync.value?.overallStatus),
                    const SizedBox(height: AppSpacing.md),
                    TankStatusCard(
                      reading: readingAsync.value,
                      tankName: tankName,
                      connectionLabel: connection.label,
                      connectionDescription: connection.description,
                      connectionTone: connection.tone,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const SectionHeader(
                      title: 'Live readings',
                      subtitle: 'Current water-quality measurements',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _SensorGrid(reading: readingAsync.value),
                    const SizedBox(height: AppSpacing.lg),
                    const SectionHeader(
                      title: 'Monitoring',
                      subtitle: 'Temperature trend over the last 24 hours',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    MonitoringChartCard(
                      readings:
                          historyAsync.value ??
                          [if (readingAsync.value != null) readingAsync.value!],
                      parameter: SensorParameter.temperature,
                      chartHeight: 164,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const SectionHeader(
                      title: 'Crayfish activity',
                      subtitle: 'Latest camera observation',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    const _CrayfishActivityCard(),
                  ],
                ),
              ),
            ),
          ),
        },
      ),
    );
  }

  _ConnectionPresentation _connectionPresentation(
    MqttConnectionStatus status, {
    required bool firebaseConfigured,
  }) {
    // MQTT is preferred when it works, but remote phones often rely on
    // Firestore alone. Do not surface an MQTT failure as a sensor-network
    // error when Firebase is already feeding live readings.
    if (status != MqttConnectionStatus.connected &&
        status != MqttConnectionStatus.connecting &&
        firebaseConfigured) {
      return const _ConnectionPresentation(
        label: 'Online',
        description: 'Live sensor feed via Firebase',
        tone: StatusTone.normal,
      );
    }

    return switch (status) {
      MqttConnectionStatus.connected => _ConnectionPresentation(
        label: 'Online',
        description: MqttConfig.current.enabled
            ? 'Live ESP32 sensor feed active'
            : 'Live sensor feed active (simulated)',
        tone: StatusTone.normal,
      ),
      MqttConnectionStatus.connecting => const _ConnectionPresentation(
        label: 'Connecting',
        description: 'Establishing sensor connection',
        tone: StatusTone.warning,
      ),
      MqttConnectionStatus.disconnected => const _ConnectionPresentation(
        label: 'Offline',
        description: 'Showing readings stored on this device',
        tone: StatusTone.neutral,
      ),
      MqttConnectionStatus.error => const _ConnectionPresentation(
        label: 'Error',
        description: 'Sensor connection needs attention',
        tone: StatusTone.critical,
      ),
    };
  }
}

class _ConnectionPresentation {
  const _ConnectionPresentation({
    required this.label,
    required this.description,
    required this.tone,
  });

  final String label;
  final String description;
  final StatusTone tone;
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({required this.status});

  final SensorStatus? status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tone = switch (status) {
      SensorStatus.normal => StatusTone.normal,
      SensorStatus.warning => StatusTone.warning,
      SensorStatus.critical => StatusTone.critical,
      null => StatusTone.neutral,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppInfo.shortName,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontSize: 27,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppInfo.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            IconButton.outlined(
              tooltip: 'Settings',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
              ),
              icon: const Icon(Icons.settings_outlined, size: 20),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Flexible(
              child: StatusBadge(
                label: status == null
                    ? 'System waiting'
                    : 'System ${status!.sentenceLabel.toLowerCase()}',
                tone: tone,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                '4 parameters monitored',
                textAlign: TextAlign.end,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SensorGrid extends StatelessWidget {
  const _SensorGrid({required this.reading});

  final SensorReading? reading;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = (MediaQuery.textScalerOf(context).scale(16) / 16)
            .clamp(1.0, 1.2)
            .toDouble();
        final columns = constraints.maxWidth >= 280 ? 2 : 1;

        return GridView.builder(
          itemCount: SensorParameter.values.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisExtent: 126 * scale,
            mainAxisSpacing: AppSpacing.sm,
            crossAxisSpacing: AppSpacing.sm,
          ),
          itemBuilder: (context, index) => SensorCard(
            parameter: SensorParameter.values[index],
            reading: reading,
          ),
        );
      },
    );
  }
}

class _CrayfishActivityCard extends ConsumerWidget {
  const _CrayfishActivityCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final event = ref.watch(crayfishActivityProvider);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const MoltingScreen())),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.blueSurface,
                  borderRadius: BorderRadius.circular(AppRadius.medium),
                ),
                child: Icon(
                  Icons.pest_control_outlined,
                  color: theme.colorScheme.primary,
                  size: 21,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.activity.label,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      event.activity.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              StatusBadge(
                label: event.activity.needsAttention ? 'Review' : 'Normal',
                tone: event.activity.needsAttention
                    ? StatusTone.warning
                    : StatusTone.normal,
                compact: true,
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurfaceVariant,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
