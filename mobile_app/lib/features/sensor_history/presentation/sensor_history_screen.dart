import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_time_helper.dart';
import '../../../domain/entities/sensor_reading.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../../../shared/widgets/error_widget.dart';
import '../../../shared/widgets/loading_widget.dart';
import '../../dashboard/presentation/dashboard_controller.dart';

/// Past readings, grouped by the selected parameter.
///
/// This screen already reads from SQLite through the repository — there is no
/// separate mock path. The rows it lists were seeded into the database on first
/// launch and then extended by the simulated sensor feed, so when real hardware
/// arrives this screen needs no changes at all.
final sensorHistoryProvider = FutureProvider<List<SensorReading>>((ref) async {
  // Re-runs whenever a new reading is saved, so history stays current without a
  // manual refresh.
  ref.watch(latestReadingProvider);

  return ref.watch(getSensorHistoryProvider).call(
        ref.watch(currentTankIdProvider),
      );
});

/// Which parameter the list is showing.
final selectedHistoryParameterProvider = StateProvider<SensorParameter>(
  (ref) => SensorParameter.temperature,
);

class SensorHistoryScreen extends ConsumerWidget {
  const SensorHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(sensorHistoryProvider);
    final selected = ref.watch(selectedHistoryParameterProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(sensorHistoryProvider),
          ),
        ],
      ),
      body: Column(
        children: [
          _ParameterSelector(selected: selected),
          const Divider(height: 1),
          Expanded(
            child: switch (historyAsync) {
              AsyncError(:final error) => AppErrorWidget.fromError(
                  error,
                  onRetry: () => ref.invalidate(sensorHistoryProvider),
                ),
              AsyncLoading() => const LoadingWidget(
                  message: 'Loading history from the local database...',
                ),
              AsyncData(:final value) => value.isEmpty
                  ? const EmptyStateWidget(
                      title: 'No readings yet',
                      message:
                          'Readings will appear here as soon as the sensors '
                          'start reporting.',
                      icon: Icons.history,
                    )
                  : _HistoryList(readings: value, parameter: selected),
              _ => const LoadingWidget(),
            },
          ),
        ],
      ),
    );
  }
}

/// Horizontal chips for choosing the parameter.
class _ParameterSelector extends ConsumerWidget {
  const _ParameterSelector({required this.selected});

  final SensorParameter selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          for (final parameter in SensorParameter.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(parameter.shortLabel),
                avatar: Icon(SensorIcons.forParameter(parameter), size: 17),
                selected: parameter == selected,
                onSelected: (_) => ref
                    .read(selectedHistoryParameterProvider.notifier)
                    .state = parameter,
              ),
            ),
        ],
      ),
    );
  }
}

/// Summary strip plus one row per reading.
class _HistoryList extends StatelessWidget {
  const _HistoryList({required this.readings, required this.parameter});

  final List<SensorReading> readings;
  final SensorParameter parameter;

  @override
  Widget build(BuildContext context) {
    final values = readings.map((r) => r.valueOf(parameter)).toList();
    final lowest = values.reduce((a, b) => a < b ? a : b);
    final highest = values.reduce((a, b) => a > b ? a : b);
    final average = values.reduce((a, b) => a + b) / values.length;

    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: readings.length + 1,
      separatorBuilder: (_, index) =>
          index == 0 ? const SizedBox.shrink() : const Divider(height: 1),
      itemBuilder: (context, index) {
        if (index == 0) {
          return _SummaryStrip(
            parameter: parameter,
            lowest: lowest,
            highest: highest,
            average: average,
            count: readings.length,
          );
        }

        return _HistoryRow(
          reading: readings[index - 1],
          parameter: parameter,
        );
      },
    );
  }
}

/// Lowest / average / highest for the visible window.
class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({
    required this.parameter,
    required this.lowest,
    required this.highest,
    required this.average,
    required this.count,
  });

  final SensorParameter parameter;
  final double lowest;
  final double highest;
  final double average;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            children: [
              Row(
                children: [
                  _SummaryValue(
                    label: 'Lowest',
                    value: lowest.toStringAsFixed(parameter.decimals),
                  ),
                  _SummaryValue(
                    label: 'Average',
                    value: average.toStringAsFixed(parameter.decimals),
                  ),
                  _SummaryValue(
                    label: 'Highest',
                    value: highest.toStringAsFixed(parameter.decimals),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '$count readings stored on this device'
                '${parameter.unit.isEmpty ? '' : ' \u00B7 values in ${parameter.unit}'}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryValue extends StatelessWidget {
  const _SummaryValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// `14 Sep, 2:45 PM       25.4 °C   NORMAL`
class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.reading, required this.parameter});

  final SensorReading reading;
  final SensorParameter parameter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = reading.statusOf(parameter);

    return ListTile(
      dense: true,
      leading: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.forStatus(status),
        ),
      ),
      title: Text(
        reading.formattedValue(parameter),
        style: theme.textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        DateTimeHelper.isToday(reading.recordedAt)
            ? 'Today, ${DateTimeHelper.formatTime(reading.recordedAt)}'
            : DateTimeHelper.formatDateTime(reading.recordedAt),
      ),
      trailing: Text(
        status.label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: AppColors.forStatus(status),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
