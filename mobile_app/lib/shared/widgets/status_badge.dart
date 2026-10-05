import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../domain/entities/sensor_reading.dart';

enum StatusTone { normal, warning, critical, info, neutral }

/// Compact semantic status used consistently across every ICAS feature.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.tone = StatusTone.neutral,
    this.showDot = true,
    this.compact = false,
  });

  factory StatusBadge.sensor(
    SensorStatus? status, {
    Key? key,
    String? fallbackLabel,
    bool compact = false,
  }) {
    return StatusBadge(
      key: key,
      label: status?.sentenceLabel ?? fallbackLabel ?? 'Waiting',
      tone: switch (status) {
        SensorStatus.normal => StatusTone.normal,
        SensorStatus.warning => StatusTone.warning,
        SensorStatus.critical => StatusTone.critical,
        null => StatusTone.neutral,
      },
      compact: compact,
    );
  }

  final String label;
  final StatusTone tone;
  final bool showDot;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (foreground, background) = switch (tone) {
      StatusTone.normal => (AppColors.statusNormal, AppColors.normalSurface),
      StatusTone.warning => (AppColors.statusWarning, AppColors.warningSurface),
      StatusTone.critical => (
        AppColors.statusCritical,
        AppColors.criticalSurface,
      ),
      StatusTone.info => (AppColors.seed, AppColors.blueSurface),
      StatusTone.neutral => (
        theme.colorScheme.onSurfaceVariant,
        theme.colorScheme.surfaceContainerHighest,
      ),
    };

    return Semantics(
      label: 'Status: $label',
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 10,
          vertical: compact ? 4 : 6,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showDot) ...[
              Container(
                width: compact ? 5 : 6,
                height: compact ? 5 : 6,
                decoration: BoxDecoration(
                  color: foreground,
                  shape: BoxShape.circle,
                ),
              ),
              SizedBox(width: compact ? 5 : 6),
            ],
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: foreground,
                fontSize: compact ? 10 : 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
