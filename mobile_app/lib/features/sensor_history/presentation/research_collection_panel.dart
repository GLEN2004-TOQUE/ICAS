import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../domain/entities/sensor_reading.dart';
import '../../../domain/research/research_schedule.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/section_header.dart';
import 'research_csv_export.dart';
import 'sensor_history_controller.dart';

/// Research window, hourly completeness, and the Excel CSV action.
class ResearchCollectionPanel extends ConsumerWidget {
  const ResearchCollectionPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final researchAsync = ref.watch(researchCollectionProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SectionHeader(
          title: 'Research collection',
          subtitle: '23 Nov 2026 – 6 Dec 2026 · Philippine time',
        ),
        const SizedBox(height: AppSpacing.sm),
        switch (researchAsync) {
          AsyncError(:final error) => Text(
            'Could not build the research schedule: $error',
          ),
          AsyncLoading() => const LinearProgressIndicator(),
          AsyncData(:final value) => _ResearchBody(collection: value),
        },
      ],
    );
  }
}

class _ResearchBody extends ConsumerWidget {
  const _ResearchBody({required this.collection});

  final ResearchCollection collection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final recordedHourly = [
      for (final slot in collection.hourlySlots)
        for (final reading in slot.readings) (slot, reading),
    ];
    final missingResearch = collection.researchSlots
        .where((slot) => !slot.isRecorded)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Each 8-hour block is a Form A-1 table: a date, then one row per '
                  'hour for water level, temperature, pH, and turbidity. Molting '
                  'detection and remarks are blank. Edit the date in Excel if '
                  'you want a different one.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: _Metric(
                        label: 'Hourly readings',
                        value:
                            '${collection.hourlyRecordedCount} / ${collection.hourlySlots.length}',
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: _Metric(
                        label: 'Missing hours',
                        value: '${collection.hourlyMissingCount}',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: _Metric(
                        label: 'Research collections',
                        value:
                            '${collection.researchRecordedCount} / ${collection.researchSlots.length}',
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: _Metric(
                        label: 'Missing collections',
                        value: '${collection.researchMissingCount}',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (collection.reachedLoadLimit) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            'The stored history hit the load limit, so some older readings '
            'in this window may be absent.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        for (final day in collection.days)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Day ${day.researchDay} · ${_formatDate(day.date)}',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                Text(
                  '${day.recordedHours}/24 · ${day.recordedCollections}/3',
                  style: theme.textTheme.labelLarge,
                ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        PrimaryButton(
          label: 'Download CSV',
          icon: Icons.download_outlined,
          onPressed: () => _download(context, ref),
        ),
        if (missingResearch.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(
            title: 'Missing research collections',
            subtitle: '${missingResearch.length} of 42 slots have no measurement',
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final slot in missingResearch)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
              child: Text(
                '${_formatDate(slot.scheduledAt)} · ${_two(slot.scheduledAt.hour)}:00 · MISSING',
                style: theme.textTheme.bodyMedium,
              ),
            ),
        ],
        if (recordedHourly.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(
            title: 'Hourly readings',
            subtitle: '${recordedHourly.length} stored hours in the study window',
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final entry in recordedHourly.reversed)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: _HourlyRow(slot: entry.$1, reading: entry.$2),
            ),
        ],
      ],
    );
  }

  Future<void> _download(BuildContext context, WidgetRef ref) async {
    try {
      final repository = ref.read(sensorRepositoryProvider);
      final history = ref.read(getSensorHistoryProvider);
      final collections = <ResearchCollection>[];
      for (final tank in TankDefaults.tanks) {
        try {
          await repository.importFirestoreHistory(tank.id);
        } on Object {
          // Export whatever is already stored for this tank.
        }
        final readings = await history.call(
          tank.id,
          limit: AppLimits.researchHistoryLimit,
          sensorOriginOnly: true,
          recordKinds: const [
            ReadingRecordKind.hourly,
            ReadingRecordKind.research,
          ],
        );
        collections.add(
          ResearchSchedule.organize(
            readings,
            tankId: tank.id,
            loadedRowCount: readings.length,
            loadLimit: AppLimits.researchHistoryLimit,
          ),
        );
      }
      await ResearchCsvExport.shareCollections(collections);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not export the CSV: $error')),
      );
    }
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium,
        ),
      ],
    );
  }
}

class _HourlyRow extends StatelessWidget {
  const _HourlyRow({required this.slot, required this.reading});

  final ResearchHourSlot slot;
  final SensorReading reading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recorded = ResearchSchedule.philippinesTime(reading.recordedAt);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_formatDate(slot.scheduledHour)} · ${_two(slot.hour)}:00',
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 2),
            Text(
              'Hourly · interval ${slot.intervalNumber} · ${slot.intervalLabel}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${reading.temperature.toStringAsFixed(1)} °C'
              '   pH ${reading.ph.toStringAsFixed(1)}'
              '   ${reading.turbidity.toStringAsFixed(1)} NTU'
              '   ${reading.waterLevel.toStringAsFixed(0)} cm',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 2),
            Text(
              'Recorded ${_formatDate(recorded)} ${_two(recorded.hour)}:${_two(recorded.minute)} PHT',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _two(int value) => value.toString().padLeft(2, '0');

String _formatDate(DateTime wallClock) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${wallClock.day} ${months[wallClock.month - 1]} ${wallClock.year}';
}
