import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_time_helper.dart';
import '../../../domain/entities/sensor_reading.dart';
import '../../../shared/widgets/error_widget.dart';
import '../../molting/presentation/molting_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import 'dashboard_controller.dart';
import 'widgets/connection_status.dart';
import 'widgets/sensor_card.dart';
import 'widgets/tank_status_card.dart';

/// The default screen: current readings, tank condition and crayfish activity.
///
/// It watches [latestReadingProvider], which serves the newest row from SQLite
/// immediately and then streams live updates. Because the first value comes from
/// the database, the dashboard shows real numbers even with no sensors, no
/// broker and no internet.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final readingAsync = ref.watch(latestReadingProvider);
    final tankName = ref.watch(currentTankNameProvider);

    return Scaffold(
      body: SafeArea(
        child: switch (readingAsync) {
          // A failure here means SQLite itself is unreadable, which is the only
          // situation the dashboard genuinely cannot recover from on its own.
          AsyncError(:final error) => AppErrorWidget.fromError(
              error,
              onRetry: () => ref.invalidate(latestReadingProvider),
            ),
          _ => RefreshIndicator(
              onRefresh: () async => ref.invalidate(latestReadingProvider),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  const _DashboardHeader(),
                  const SizedBox(height: 20),
                  _TankBar(tankName: tankName),
                  const SizedBox(height: 16),
                  _SensorGrid(reading: readingAsync.value),
                  const SizedBox(height: 16),
                  TankStatusCard(reading: readingAsync.value),
                  const SizedBox(height: 16),
                  const _CrayfishActivityCard(),
                ],
              ),
            ),
        },
      ),
    );
  }
}

/// `ICAS` over its full name, plus the settings button.
class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppInfo.shortName,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                AppInfo.fullName,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Settings',
          icon: const Icon(Icons.settings_outlined),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
          ),
        ),
      ],
    );
  }
}

/// Tank name on the left, ONLINE/OFFLINE on the right, sensor link underneath.
class _TankBar extends StatelessWidget {
  const _TankBar({required this.tankName});

  final String tankName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.water_drop_outlined, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                tankName,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const ConnectionStatusBadge(),
          ],
        ),
        const Padding(
          padding: EdgeInsets.only(left: 32, top: 4),
          child: MqttStatusLabel(),
        ),
      ],
    );
  }
}

/// The four sensor cards, two per row.
class _SensorGrid extends StatelessWidget {
  const _SensorGrid({required this.reading});

  final SensorReading? reading;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      // The parent ListView already scrolls; a nested scroll view would fight
      // it for gestures.
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.12,
      children: [
        for (final parameter in SensorParameter.values)
          SensorCard(parameter: parameter, reading: reading),
      ],
    );
  }
}

/// Crayfish activity, from mock data until the camera exists.
class _CrayfishActivityCard extends ConsumerWidget {
  const _CrayfishActivityCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final event = ref.watch(crayfishActivityProvider);
    final color = event.activity.needsAttention
        ? AppColors.statusWarning
        : AppColors.statusNormal;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const MoltingScreen()),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Crayfish Activity',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.pest_control_outlined,
                        color: color, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          event.activity.label,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: color,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          event.activity.description,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Checked ${DateTimeHelper.relative(event.detectedAt)} '
                '\u00B7 camera detection not installed yet',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
