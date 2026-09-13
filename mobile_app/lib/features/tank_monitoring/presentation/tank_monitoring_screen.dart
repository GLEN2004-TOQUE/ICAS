import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_time_helper.dart';
import '../../../domain/entities/sensor_reading.dart';
import '../../../shared/widgets/error_widget.dart';
import '../../../shared/widgets/loading_widget.dart';
import '../../dashboard/presentation/dashboard_controller.dart';
import '../../dashboard/presentation/widgets/connection_status.dart';

/// Detailed live view of each parameter.
///
/// Where the dashboard answers "is anything wrong?", this screen answers "how
/// close to the limit is each reading?" by drawing the value's position inside
/// its configured safe range. It reuses [latestReadingProvider], so both screens
/// always show the same numbers.
class TankMonitoringScreen extends ConsumerWidget {
  const TankMonitoringScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final readingAsync = ref.watch(latestReadingProvider);
    final tankName = ref.watch(currentTankNameProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Monitoring'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Center(child: ConnectionStatusBadge()),
          ),
        ],
      ),
      body: switch (readingAsync) {
        AsyncError(:final error) => AppErrorWidget.fromError(
            error,
            onRetry: () => ref.invalidate(latestReadingProvider),
          ),
        AsyncData(value: null) => const LoadingWidget(
            message: 'Waiting for the first sensor reading...',
          ),
        AsyncLoading() => const LoadingWidget(message: 'Loading readings...'),
        AsyncData(:final value) => _MonitoringBody(
            reading: value!,
            tankName: tankName,
          ),
        _ => const LoadingWidget(),
      },
    );
  }
}

class _MonitoringBody extends StatelessWidget {
  const _MonitoringBody({required this.reading, required this.tankName});

  final SensorReading reading;
  final String tankName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Text(
          tankName,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Updated ${DateTimeHelper.relative(reading.recordedAt)}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        for (final parameter in SensorParameter.values) ...[
          _ParameterDetailCard(parameter: parameter, reading: reading),
          const SizedBox(height: 12),
        ],
        const _MonitoringFootnote(),
      ],
    );
  }
}

/// One expanded card: value, status, safe range and a position bar.
class _ParameterDetailCard extends StatelessWidget {
  const _ParameterDetailCard({required this.parameter, required this.reading});

  final SensorParameter parameter;
  final SensorReading reading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = reading.valueOf(parameter);
    final status = reading.statusOf(parameter);
    final threshold = parameter.threshold;
    final color = AppColors.forStatus(status);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  SensorIcons.forParameter(parameter),
                  color: theme.colorScheme.primary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    parameter.label,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  reading.formattedValue(parameter),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _RangeBar(parameter: parameter, value: value, color: color),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Safe range: ${_format(threshold.normalMin)} to '
                    '${_format(threshold.normalMax)}'
                    '${parameter.unit.isEmpty ? '' : ' ${parameter.unit}'}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Text(
                  status.label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _format(double value) =>
      value.toStringAsFixed(parameter.decimals == 0 ? 0 : 1);
}

/// Horizontal bar showing where the value sits between the warning limits.
///
/// A bar is used rather than a chart because it answers the farmer's real
/// question — "am I close to trouble?" — at a glance, and needs no extra
/// charting package.
class _RangeBar extends StatelessWidget {
  const _RangeBar({
    required this.parameter,
    required this.value,
    required this.color,
  });

  final SensorParameter parameter;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final threshold = parameter.threshold;

    // The bar spans the warning band, so the normal band appears as a green
    // window inside it. A small margin keeps a critical value visible at the
    // very edge instead of clipped away.
    final span = threshold.warningMax - threshold.warningMin;
    final safeSpan = span <= 0 ? 1.0 : span;
    final position = ((value - threshold.warningMin) / safeSpan).clamp(0.0, 1.0);

    final normalStart =
        ((threshold.normalMin - threshold.warningMin) / safeSpan).clamp(0.0, 1.0);
    final normalEnd =
        ((threshold.normalMax - threshold.warningMin) / safeSpan).clamp(0.0, 1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        return SizedBox(
          height: 26,
          child: Stack(
            children: [
              // Full warning-to-warning track.
              Align(
                alignment: Alignment.topCenter,
                child: Container(
                  height: 10,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
              // The normal window.
              Positioned(
                left: normalStart * width,
                width: (normalEnd - normalStart) * width,
                child: Container(
                  height: 10,
                  decoration: BoxDecoration(
                    color: AppColors.statusNormal.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
              // Current value marker, nudged left by half its width so it is
              // centred on the true position.
              Positioned(
                left: (position * width - 7).clamp(0.0, width - 14),
                top: -2,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(color: theme.colorScheme.surface, width: 2),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MonitoringFootnote extends StatelessWidget {
  const _MonitoringFootnote();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              Icons.info_outline,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Readings update every '
                '${AppDurations.mockReadingInterval.inSeconds} seconds from a '
                'simulated sensor node. Connect the ESP32 to replace them with '
                'real measurements.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
