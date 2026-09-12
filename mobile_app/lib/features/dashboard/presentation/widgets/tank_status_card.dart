import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_time_helper.dart';
import '../../../../domain/entities/sensor_reading.dart';

/// Summary card: overall tank condition, a per-parameter breakdown and the time
/// of the last update.
///
/// The overall status is read from [SensorReading.overallStatus], which returns
/// the worst of the four parameters. A tank is only "normal" when everything is.
class TankStatusCard extends StatelessWidget {
  const TankStatusCard({super.key, required this.reading});

  final SensorReading? reading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = reading;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Tank Status',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (current != null)
                  Text(
                    current.overallStatus.label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: AppColors.forStatus(current.overallStatus),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              current == null
                  ? 'Overall Status: waiting for the first reading'
                  : 'Overall Status: ${current.overallStatus.label}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(),
            ),

            // One row per parameter, generated from the enum so a new sensor
            // only has to be added in one place.
            for (final parameter in SensorParameter.values)
              _ParameterRow(parameter: parameter, reading: current),

            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  Icons.schedule,
                  size: 15,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    current == null
                        ? 'Last Updated: never'
                        : 'Last Updated: '
                            '${DateTimeHelper.formatDateTime(current.recordedAt)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// `Temperature .......... Normal`
class _ParameterRow extends StatelessWidget {
  const _ParameterRow({required this.parameter, required this.reading});

  final SensorParameter parameter;
  final SensorReading? reading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = reading?.statusOf(parameter);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: status == null
                  ? theme.colorScheme.outline
                  : AppColors.forStatus(status),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              parameter.shortLabel,
              style: theme.textTheme.bodyMedium,
            ),
          ),
          Text(
            status?.sentenceLabel ?? 'No data',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: status == null
                  ? theme.colorScheme.onSurfaceVariant
                  : AppColors.forStatus(status),
            ),
          ),
        ],
      ),
    );
  }
}
