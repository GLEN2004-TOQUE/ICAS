import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/utils/date_time_helper.dart';
import '../../../domain/entities/sensor_reading.dart';
import '../../../shared/widgets/app_segmented_control.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../../../shared/widgets/error_widget.dart';
import '../../../shared/widgets/loading_widget.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/sensor_trend_chart.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/tank_page_header.dart';
import '../../../shared/widgets/tank_selector.dart';
import 'research_collection_panel.dart';
import 'sensor_history_controller.dart';

/// Historical readings with simple filtering, summary statistics and records.
class SensorHistoryScreen extends ConsumerWidget {
  const SensorHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(archiveHistoryProvider);
    final selected = ref.watch(selectedHistoryParameterProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const TankPageHeader(
              title: 'History',
              subtitle: 'Hourly readings and 8-hour research collections',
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
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenHorizontal,
                0,
                AppSpacing.screenHorizontal,
                AppSpacing.md,
              ),
              child: AppSegmentedControl<SensorParameter>(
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
                    ref.read(selectedHistoryParameterProvider.notifier).state =
                        parameter,
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSpacing.maxContentWidth,
                  ),
                  child: switch (historyAsync) {
                    AsyncError(:final error) => AppErrorWidget.fromError(
                      error,
                      onRetry: () => ref.invalidate(archiveHistoryProvider),
                    ),
                    AsyncLoading() => const LoadingWidget(
                      message: 'Loading Firebase history...',
                    ),
                    AsyncData(:final value) => RefreshIndicator(
                      onRefresh: () async {
                        ref.invalidate(archiveHistoryProvider);
                        ref.invalidate(researchCollectionProvider);
                      },
                      child: value.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.screenHorizontal,
                                0,
                                AppSpacing.screenHorizontal,
                                AppSpacing.lg,
                              ),
                              children: const [
                                ResearchCollectionPanel(),
                                SizedBox(height: AppSpacing.lg),
                                EmptyState(
                                  title: 'No hourly records yet',
                                  message:
                                      'Each hour the ESP32 saves a new Firebase record. Hours without a stored measurement stay blank in the CSV.',
                                  icon: Icons.history_outlined,
                                ),
                              ],
                            )
                          : _HistoryList(
                              readings: value,
                              parameter: selected,
                            ),
                    ),
                  },
                ),
              ),
            ),
          ],
        ),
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

class _HistoryList extends StatelessWidget {
  const _HistoryList({required this.readings, required this.parameter});

  final List<SensorReading> readings;
  final SensorParameter parameter;

  @override
  Widget build(BuildContext context) {
    final hourly = readings
        .where((reading) => reading.recordKind == ReadingRecordKind.hourly)
        .toList();
    final summaryReadings = hourly.isEmpty ? readings : hourly;
    final values = summaryReadings
        .map((reading) => reading.valueOf(parameter))
        .toList();
    final lowest = values.reduce((a, b) => a < b ? a : b);
    final highest = values.reduce((a, b) => a > b ? a : b);
    final average = values.reduce((a, b) => a + b) / values.length;
    final inRangeCount = summaryReadings
        .where((reading) => reading.statusOf(parameter) == SensorStatus.normal)
        .length;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        0,
        AppSpacing.screenHorizontal,
        AppSpacing.lg,
      ),
      children: [
        _CurrentReadingCard(reading: readings.first, parameter: parameter),
        const SizedBox(height: AppSpacing.lg),
        const ResearchCollectionPanel(),
        const SizedBox(height: AppSpacing.lg),
        const SectionHeader(
          title: 'Recorded trend',
          subtitle: 'Values across the available history',
        ),
        const SizedBox(height: AppSpacing.sm),
        MonitoringChartCard(
          readings: summaryReadings,
          parameter: parameter,
          periodLabel: '${summaryReadings.length} records',
          useLast24Hours: false,
          showDateLabels: true,
          chartHeight: 190,
        ),
        const SizedBox(height: AppSpacing.lg),
        const SectionHeader(
          title: 'Summary',
          subtitle: 'Statistics for the selected sensor',
        ),
        const SizedBox(height: AppSpacing.sm),
        _SummaryGrid(
          parameter: parameter,
          lowest: lowest,
          highest: highest,
          average: average,
          inRangeCount: inRangeCount,
          readingCount: summaryReadings.length,
        ),
        const SizedBox(height: AppSpacing.lg),
        SectionHeader(
          title: 'Recent readings',
          subtitle: '${readings.length} Firebase records on this tank',
          trailing: Text(
            'NEWEST FIRST',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              letterSpacing: 0.5,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (var index = 0; index < readings.length; index++) ...[
          _HistoryRow(reading: readings[index], parameter: parameter),
          if (index != readings.length - 1)
            const SizedBox(height: AppSpacing.xs),
        ],
      ],
    );
  }
}

class _CurrentReadingCard extends StatelessWidget {
  const _CurrentReadingCard({required this.reading, required this.parameter});

  final SensorReading reading;
  final SensorParameter parameter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = reading.statusOf(parameter);
    final threshold = parameter.threshold;
    final value = reading
        .valueOf(parameter)
        .toStringAsFixed(parameter.decimals);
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
                        'Latest saved reading',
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
                _InfoLabel(
                  icon: Icons.schedule_outlined,
                  text: DateTimeHelper.formatDateTime(reading.recordedAt),
                ),
                _InfoLabel(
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

class _InfoLabel extends StatelessWidget {
  const _InfoLabel({required this.icon, required this.text});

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

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({
    required this.parameter,
    required this.lowest,
    required this.highest,
    required this.average,
    required this.inRangeCount,
    required this.readingCount,
  });

  final SensorParameter parameter;
  final double lowest;
  final double highest;
  final double average;
  final int inRangeCount;
  final int readingCount;

  @override
  Widget build(BuildContext context) {
    final unit = parameter.unit.isEmpty ? '' : ' ${parameter.unit}';
    final inRangePercent = (inRangeCount / readingCount * 100).round();

    return LayoutBuilder(
      builder: (context, constraints) => GridView.count(
        crossAxisCount: constraints.maxWidth >= 300 ? 2 : 1,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: AppSpacing.xs,
        crossAxisSpacing: AppSpacing.xs,
        childAspectRatio: 2.4,
        children: [
          _MetricTile(
            label: 'Average',
            value: '${average.toStringAsFixed(parameter.decimals)}$unit',
          ),
          _MetricTile(
            label: 'Lowest',
            value: '${lowest.toStringAsFixed(parameter.decimals)}$unit',
          ),
          _MetricTile(
            label: 'Highest',
            value: '${highest.toStringAsFixed(parameter.decimals)}$unit',
          ),
          _MetricTile(label: 'Within safe range', value: '$inRangePercent%'),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.reading, required this.parameter});

  final SensorReading reading;
  final SensorParameter parameter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = reading.statusOf(parameter);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(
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
                  Text(
                    reading.formattedValue(parameter),
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_recordKindLabel(reading.recordKind)} · ${DateTimeHelper.formatDate(reading.recordedAt)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                StatusBadge.sensor(status, compact: true),
                const SizedBox(height: 5),
                Text(
                  DateTimeHelper.formatTime(reading.recordedAt),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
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

String _recordKindLabel(String recordKind) => switch (recordKind) {
  ReadingRecordKind.hourly => 'Hourly',
  ReadingRecordKind.research => 'Research 8h',
  ReadingRecordKind.live => 'Live',
  _ => recordKind,
};
