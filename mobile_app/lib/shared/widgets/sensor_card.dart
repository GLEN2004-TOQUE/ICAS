import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../domain/entities/sensor_reading.dart';
import 'status_badge.dart';

/// Reusable current-value card for a single water-quality parameter.
class SensorCard extends StatelessWidget {
  const SensorCard({
    super.key,
    required this.parameter,
    required this.reading,
    this.onTap,
  });

  final SensorParameter parameter;
  final SensorReading? reading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = reading?.statusOf(parameter);
    final accent = status == null
        ? theme.colorScheme.outlineVariant
        : AppColors.forStatus(status);
    final numericValue = reading == null
        ? '—'
        : reading!.valueOf(parameter).toStringAsFixed(parameter.decimals);

    return Semantics(
      button: onTap != null,
      label:
          '${parameter.label}, ${reading?.formattedValue(parameter) ?? 'no reading'}, '
          '${status?.sentenceLabel ?? 'waiting'}',
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(height: 3, color: accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.sm,
                    AppSpacing.sm,
                    AppSpacing.sm,
                    AppSpacing.sm,
                  ),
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
                          const Spacer(),
                          StatusBadge.sensor(status, compact: true),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        parameter.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Flexible(
                            child: Text(
                              numericValue,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontSize: 27,
                                height: 1,
                                letterSpacing: -0.8,
                              ),
                            ),
                          ),
                          if (reading != null &&
                              parameter.unit.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            Text(
                              parameter.unit,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
