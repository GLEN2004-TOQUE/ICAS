import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/utils/date_time_helper.dart';
import '../../../domain/entities/sensor_reading.dart';
import '../../../shared/widgets/app_segmented_control.dart';
import '../../../shared/widgets/error_widget.dart';
import '../../../shared/widgets/loading_widget.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/sensor_trend_chart.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/tank_page_header.dart';
import '../../../shared/widgets/tank_selector.dart';
import '../../dashboard/presentation/dashboard_controller.dart';
import '../../sensor_history/presentation/sensor_history_controller.dart';

/// Live parameter trends with an at-a-glance current value and summary.
class TankMonitoringScreen extends ConsumerWidget {
  const TankMonitoringScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final readingAsync = ref.watch(latestReadingProvider);
    final historyAsync = ref.watch(sensorHistoryProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const TankPageHeader(
              title: 'Monitoring',
              subtitle: 'Live water-quality trends',
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.screenHorizontal,
                0,
                AppSpacing.screenHorizontal,
                AppSpacing.sm,
              ),
              child: TankSelector(),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSpacing.maxContentWidth,
                  ),
                  child: switch (readingAsync) {
                    AsyncError(:final error) => AppErrorWidget.fromError(
                      error,
                      onRetry: () => ref.invalidate(latestReadingProvider),
                    ),
                    AsyncLoading() => const LoadingWidget(
                      message: 'Loading readings...',
                    ),
                    AsyncData(value: null) => const LoadingWidget(
                      message: 'Waiting for the first sensor reading...',
                    ),
                    AsyncData(:final value) => switch (historyAsync) {
                      AsyncError(:final error) => AppErrorWidget.fromError(
                        error,
                        onRetry: () => ref.invalidate(sensorHistoryProvider),
                      ),
                      _ => _MonitoringBody(
                        currentReading: value!,
                        readings: historyAsync.value ?? [value],
                      ),
                    },
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonitoringBody extends ConsumerWidget {
  const _MonitoringBody({required this.currentReading, required this.readings});

  final SensorReading currentReading;
  final List<SensorReading> readings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedMonitoringParameterProvider);
    final trendReadings = MonitoringChartCard.last24Hours(readings);
    final values = trendReadings.map((item) => item.valueOf(selected)).toList();
    final lowest = values.isEmpty
        ? currentReading.valueOf(selected)
        : values.reduce((a, b) => a < b ? a : b);
    final highest = values.isEmpty
        ? currentReading.valueOf(selected)
        : values.reduce((a, b) => a > b ? a : b);
    final average = values.isEmpty
        ? currentReading.valueOf(selected)
        : values.reduce((a, b) => a + b) / values.length;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(latestReadingProvider);
        ref.invalidate(sensorHistoryProvider);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenHorizontal,
          0,
          AppSpacing.screenHorizontal,
          AppSpacing.lg,
        ),
        children: [
          const SectionHeader(
            title: 'Sensor',
            subtitle: 'Choose a parameter to inspect',
          ),
          const SizedBox(height: AppSpacing.sm),
          AppSegmentedControl<SensorParameter>(
            options: SensorParameter.values
                .map(
                  (parameter) => AppSegmentOption(
                    value: parameter,
                    label: _shortFilterLabel(parameter),
                  ),
                )
                .toList(growable: false),
            selected: selected,
            onSelected: (parameter) =>
                ref.read(selectedMonitoringParameterProvider.notifier).state =
                    parameter,
          ),
          const SizedBox(height: AppSpacing.md),
          _CurrentReadingCard(reading: currentReading, parameter: selected),
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader(
            title: 'Trend',
            subtitle: 'Readings plotted against time',
          ),
          const SizedBox(height: AppSpacing.sm),
          MonitoringChartCard(readings: readings, parameter: selected),
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader(
            title: '24-hour summary',
            subtitle: 'Lowest, average, and highest recorded values',
          ),
          const SizedBox(height: AppSpacing.sm),
          _SummaryStrip(
            parameter: selected,
            lowest: lowest,
            average: average,
            highest: highest,
          ),
        ],
      ),
    );
  }

  static String _shortFilterLabel(SensorParameter parameter) =>
      switch (parameter) {
        SensorParameter.temperature => 'Temp',
        SensorParameter.ph => 'pH',
        SensorParameter.turbidity => 'Turbidity',
        SensorParameter.waterLevel => 'Level',
      };
}

class _CurrentReadingCard extends StatelessWidget {
  const _CurrentReadingCard({required this.reading, required this.parameter});

  final SensorReading reading;
  final SensorParameter parameter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = reading.statusOf(parameter);
    final value = reading
        .valueOf(parameter)
        .toStringAsFixed(parameter.decimals);
    final threshold = parameter.threshold;
    final unit = parameter.unit;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  SensorIcons.forParameter(parameter),
                  size: 22,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(parameter.label, style: theme.textTheme.titleSmall),
                      Text(
                        'Current reading',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusBadge.sensor(status),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(value, style: theme.textTheme.displaySmall),
                if (unit.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Text(
                    unit,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              children: [
                _MetadataLabel(
                  icon: Icons.schedule_outlined,
                  text:
                      'Updated ${DateTimeHelper.relative(reading.recordedAt)}',
                ),
                _MetadataLabel(
                  icon: Icons.check_circle_outline,
                  text:
                      'Safe ${threshold.normalMin.toStringAsFixed(parameter.decimals)}–${threshold.normalMax.toStringAsFixed(parameter.decimals)}${unit.isEmpty ? '' : ' $unit'}',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MetadataLabel extends StatelessWidget {
  const _MetadataLabel({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 5),
        Text(
          text,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({
    required this.parameter,
    required this.lowest,
    required this.average,
    required this.highest,
  });

  final SensorParameter parameter;
  final double lowest;
  final double average;
  final double highest;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Row(
          children: [
            _SummaryValue(
              label: 'Lowest',
              value: lowest.toStringAsFixed(parameter.decimals),
              unit: parameter.unit,
            ),
            const _SummaryDivider(),
            _SummaryValue(
              label: 'Average',
              value: average.toStringAsFixed(parameter.decimals),
              unit: parameter.unit,
            ),
            const _SummaryDivider(),
            _SummaryValue(
              label: 'Highest',
              value: highest.toStringAsFixed(parameter.decimals),
              unit: parameter.unit,
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryValue extends StatelessWidget {
  const _SummaryValue({
    required this.label,
    required this.value,
    required this.unit,
  });

  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text.rich(
              TextSpan(
                text: value,
                style: theme.textTheme.titleLarge,
                children: [
                  if (unit.isNotEmpty)
                    TextSpan(
                      text: ' $unit',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryDivider extends StatelessWidget {
  const _SummaryDivider();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 42,
    color: Theme.of(context).colorScheme.outlineVariant,
  );
}
