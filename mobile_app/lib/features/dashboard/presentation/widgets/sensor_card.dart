import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../domain/entities/sensor_reading.dart';

/// One sensor tile: icon, name, current value, unit and status.
///
/// The widget takes a [SensorParameter] and the whole [SensorReading] rather
/// than four loose strings, so the dashboard can build all four cards from a
/// single loop over `SensorParameter.values` and no card can be given a value
/// belonging to a different parameter.
class SensorCard extends StatelessWidget {
  const SensorCard({
    super.key,
    required this.parameter,
    required this.reading,
    this.onTap,
  });

  final SensorParameter parameter;

  /// Null while no reading exists yet, which shows a dash instead of a number.
  final SensorReading? reading;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = reading?.statusOf(parameter);
    final statusColor =
        status == null ? theme.colorScheme.outline : AppColors.forStatus(status);

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    SensorIcons.forParameter(parameter),
                    size: 20,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      parameter.label,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // `baseline` keeps the unit sitting on the same line as the
              // number even though the two use very different font sizes.
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    reading == null
                        ? '--'
                        : reading!
                            .valueOf(parameter)
                            .toStringAsFixed(parameter.decimals),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (parameter.unit.isNotEmpty) ...[
                    const SizedBox(width: 4),
                    Text(
                      parameter.unit,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              _StatusChip(
                label: status?.label ?? 'NO DATA',
                color: statusColor,
                background: status == null
                    ? theme.colorScheme.surfaceContainerHighest
                    : AppColors.surfaceForStatus(status),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small pill showing NORMAL / WARNING / CRITICAL.
class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.color,
    required this.background,
  });

  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
      ),
    );
  }
}
