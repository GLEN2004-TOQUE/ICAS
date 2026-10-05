import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_dimensions.dart';
import '../../../../core/utils/date_time_helper.dart';
import '../../../../domain/entities/sensor_reading.dart';
import '../../../../shared/widgets/status_badge.dart';

/// A compact operational overview for the monitored tank and sensor network.
class TankStatusCard extends StatelessWidget {
  const TankStatusCard({
    super.key,
    required this.reading,
    required this.tankName,
    required this.connectionLabel,
    required this.connectionDescription,
    required this.connectionTone,
  });

  final SensorReading? reading;
  final String tankName;
  final String connectionLabel;
  final String connectionDescription;
  final StatusTone connectionTone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.blueSurface,
                    borderRadius: BorderRadius.circular(AppRadius.medium),
                  ),
                  child: Icon(
                    Icons.water_drop_outlined,
                    color: theme.colorScheme.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tankName, style: theme.textTheme.titleSmall),
                      const SizedBox(height: 2),
                      Text(
                        reading == null
                            ? 'Waiting for the first reading'
                            : 'Updated ${DateTimeHelper.relative(reading!.recordedAt)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                StatusBadge.sensor(reading?.overallStatus),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Divider(),
            ),
            Row(
              children: [
                Icon(
                  Icons.sensors_outlined,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sensor network',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        connectionDescription,
                        maxLines: 1,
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
                  label: connectionLabel,
                  tone: connectionTone,
                  compact: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
